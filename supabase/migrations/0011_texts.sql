-- 0011_texts.sql
-- Texts (Phase 3b). Coax is not connected yet (its documentation and integration are not final), so every path that
-- would send a text sits behind ONE switch: app_settings.messaging_enabled, off by default.
--
--   While the switch is off:
--     * public.queue_cadence_sms() writes nothing, so a logged call never leaves a queued text behind.
--     * api.sms_send and api.sms_resend refuse with a plain message. No row is written, not even a failed one,
--       so a refused send never floods the "text failed" tab on Today and nothing waits to be flushed to patients
--       months later the day Coax is connected.
--   Resolving a review item and linking a reply need no Coax and always work.
--
-- Nothing in the app can turn the switch on (settings_update has no key for it). It is changed by a reviewed
-- migration when the Coax integration is finished.
--
-- Merge fields: ONE set is rendered, {patientFirstName} {clinicName} {clinicPhone} {orthoName} {referrerName}
-- {reference}. The old {{first_name}} style is still accepted, as in src/domain/templates.ts (renderSmsBody).

alter table public.app_settings add column if not exists messaging_enabled boolean not null default false;
comment on column public.app_settings.messaging_enabled is
  'Master switch for outbound texts. Off until the Coax integration is finished. Not editable from the app.';

-- ---------------------------------------------------------------------------
-- The switch
-- ---------------------------------------------------------------------------
create or replace function public.messaging_enabled()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$ select coalesce((select a.messaging_enabled from public.app_settings a where a.id = 'default'), false) $$;

create or replace function public.require_messaging()
returns void
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not public.messaging_enabled() then
    raise exception 'Coax is not connected yet, so texts cannot be sent. Nothing was saved.' using errcode = '55000';
  end if;
end;
$$;

-- ---------------------------------------------------------------------------
-- Rendering. Mirrors renderSmsBody() and cadenceMergeValues() in src/domain/templates.ts: a missing first name reads
-- "there", any other missing value leaves no gap in the sentence, and a value that holds braces is never re-read as a
-- merge field (one pass).
-- ---------------------------------------------------------------------------
create or replace function public.sms_merge_values(p_referral uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'patientFirstName', coalesce(nullif(btrim(r.patient_first_name), ''), 'there'),
    'clinicName', coalesce(btrim(c.name), ''),
    'clinicPhone', coalesce(btrim(c.phone), ''),
    'orthoName', coalesce(btrim(o.full_name), ''),
    'referrerName', coalesce(nullif(btrim(rf.first_name || ' ' || rf.last_name), ''), nullif(btrim(r.referrer_text ->> 'name'), ''), ''),
    'reference', coalesce(r.reference_number, ''))
  from public.referrals r
  left join public.clinics c on c.id = r.preferred_clinic_id
  left join public.orthodontists o on o.id = r.preferred_orthodontist_id
  left join public.referrers rf on rf.id = r.referrer_id
  where r.id = p_referral
$$;

create or replace function public.render_sms_body(p_body text, p_values jsonb)
returns text
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_rest text := coalesce(p_body, '');
  v_out text := '';
  m text[];
  v_pos integer;
  v_name text;
  v_token text;
begin
  loop
    m := regexp_match(v_rest, '(\{\{\s*(\w+)\s*\}\}|\{(\w+)\})');
    exit when m is null;
    v_pos := strpos(v_rest, m[1]);
    v_name := coalesce(m[2], m[3]);
    v_token := case v_name
      when 'first_name' then 'patientFirstName'
      when 'clinic' then 'clinicName'
      when 'ortho' then 'orthoName'
      when 'referrer' then 'referrerName'
      when 'patientFirstName' then v_name when 'clinicName' then v_name when 'clinicPhone' then v_name
      when 'orthoName' then v_name when 'referrerName' then v_name when 'reference' then v_name
      else null
    end;
    v_out := v_out || left(v_rest, v_pos - 1) || coalesce(btrim(p_values ->> v_token), '');
    v_rest := substr(v_rest, v_pos + length(m[1]));
  end loop;
  v_out := v_out || v_rest;
  v_out := regexp_replace(v_out, '[ \t]{2,}', ' ', 'g');
  v_out := regexp_replace(v_out, ' ([,.])', '\1', 'g');
  return btrim(v_out);
end;
$$;

-- The template a referral is due for at a step. Step 0 uses the existing family wording for an existing patient.
create or replace function public.cadence_template_key(p_referral uuid, p_step integer)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select case
    when p_step = 0 and r.flag_existing_patient
         and exists (select 1 from public.sms_templates t where t.key = 'coax_1_existing_family') then 'coax_1_existing_family'
    else cs.template_key
  end
  from public.referrals r
  left join public.cadence_steps cs on cs.step = p_step
  where r.id = p_referral
$$;

-- ---------------------------------------------------------------------------
-- The text queue. Replaces the 0008 stub. Callers: the contact log (steps 1 to 3), batch actions, the scheduler.
-- Returns the queued text's id, or null when no text is queued: messaging off, referral closed, do not contact, HCF
-- (not to be contacted), no valid mobile number, or no template for the step.
-- ---------------------------------------------------------------------------
create or replace function public.queue_cadence_sms(p_referral uuid, p_step integer)
returns uuid
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  r public.referrals;
  v_key text;
  v_body text;
  v_id uuid;
begin
  if not public.messaging_enabled() then
    return null;
  end if;
  select * into r from public.referrals where id = p_referral;
  if not found then
    return null;
  end if;
  if r.status = 'do_not_contact' or r.flag_hcf or r.closed_reason is not null or public.status_is_closed(r.status)
     or not public.is_au_phone(r.phone) then
    return null;
  end if;
  v_key := public.cadence_template_key(p_referral, p_step);
  select public.render_sms_body(t.body, public.sms_merge_values(p_referral)) into v_body
  from public.sms_templates t where t.key = v_key;
  if v_body is null or v_body = '' then
    return null;
  end if;
  insert into public.sms_messages (referral_id, direction, template_key, body, to_phone, status)
  values (p_referral, 'outbound', v_key, v_body, public.digits_only(r.phone), 'queued')
  returning id into v_id;
  return v_id;
end;
$$;

-- ---------------------------------------------------------------------------
-- api.sms_send: queue one text. Input: { referralId, toPhone, body, templateKey }.
-- The body is exactly what the person saw and edited in the preview. Merge fields must already be filled in.
-- ---------------------------------------------------------------------------
create or replace function api.sms_send(p_input jsonb)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_ref uuid := public.try_uuid(nullif(p_input ->> 'referralId', ''));
  v_body text := btrim(coalesce(p_input ->> 'body', ''));
  v_phone text := public.digits_only(nullif(p_input ->> 'toPhone', ''));
  v_key text := nullif(p_input ->> 'templateKey', '');
  r public.referrals;
  m public.sms_messages;
begin
  perform public.require_permission('sms.send');
  perform public.require_messaging();

  if nullif(p_input ->> 'referralId', '') is not null then
    select * into r from public.referrals where id = v_ref;
    if not found then
      raise exception 'That referral could not be found.' using errcode = 'P0002';
    end if;
    if r.status = 'do_not_contact' then
      raise exception 'This patient is marked do not contact. No text was sent.' using errcode = '22023';
    end if;
  end if;
  if v_body = '' then
    raise exception 'Enter the message to send.' using errcode = '22023';
  end if;
  if length(v_body) > 1600 then
    raise exception 'The message is too long. Keep it under 1,600 characters.' using errcode = '22023';
  end if;
  if v_body ~ '\{\{?\s*\w+\s*\}?\}' then
    raise exception 'Fill in the merge fields in the message before sending.' using errcode = '22023';
  end if;
  if not public.is_au_phone(v_phone) then
    raise exception 'Enter a valid Australian mobile number, for example 0412 345 678.' using errcode = '22023';
  end if;
  if v_key is not null and not exists (select 1 from public.sms_templates where key = v_key) then
    raise exception 'That text template could not be found.' using errcode = '22023';
  end if;

  insert into public.sms_messages (referral_id, direction, template_key, body, to_phone, status)
  values (v_ref, 'outbound', v_key, v_body, v_phone, 'queued')
  returning * into m;
  return public.sms_json(m);
end;
$$;

-- Retry a failed text, optionally with a corrected number.
create or replace function api.sms_resend(p_message uuid, p_phone text default null)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  m public.sms_messages;
  v_phone text := public.digits_only(nullif(btrim(p_phone), ''));
begin
  perform public.require_permission('sms.send');
  perform public.require_messaging();

  select * into m from public.sms_messages where id = p_message for update;
  if not found then
    raise exception 'That text could not be found.' using errcode = 'P0002';
  end if;
  if m.direction <> 'outbound' or m.status <> 'failed' then
    raise exception 'Only failed texts can be resent.' using errcode = '22023';
  end if;
  if exists (select 1 from public.referrals where id = m.referral_id and status = 'do_not_contact') then
    raise exception 'This patient is marked do not contact. No text was sent.' using errcode = '22023';
  end if;
  if nullif(btrim(p_phone), '') is not null then
    if not public.is_au_phone(v_phone) then
      raise exception 'Enter a valid Australian mobile number, for example 0412 345 678.' using errcode = '22023';
    end if;
  else
    v_phone := m.to_phone;
  end if;
  if not public.is_au_phone(v_phone) then
    raise exception 'Add a valid mobile number before resending.' using errcode = '22023';
  end if;

  update public.sms_messages set status = 'queued', error = null, needs_review = false, to_phone = v_phone
  where id = p_message returning * into m;
  perform public.write_audit('update', 'sms_message', p_message::text, 'Failed text queued to send again');
  return public.sms_json(m);
end;
$$;

-- Mark a review item as dealt with. Needs no Coax.
create or replace function api.sms_resolve_review(p_message uuid)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  m public.sms_messages;
begin
  perform public.require_permission('sms.review');

  update public.sms_messages set needs_review = false where id = p_message returning * into m;
  if not found then
    raise exception 'That text could not be found.' using errcode = 'P0002';
  end if;
  perform public.write_audit('update', 'sms_message', p_message::text, 'Text marked as dealt with');
  return public.sms_json(m);
end;
$$;

-- Link an inbound reply to a referral. Needs no Coax.
create or replace function api.sms_link_inbound(p_message uuid, p_referral uuid)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  m public.sms_messages;
begin
  perform public.require_permission('sms.review');

  select * into m from public.sms_messages where id = p_message for update;
  if not found then
    raise exception 'That text could not be found.' using errcode = 'P0002';
  end if;
  if m.direction <> 'inbound' then
    raise exception 'Only a reply can be linked to a referral.' using errcode = '22023';
  end if;
  if not exists (select 1 from public.referrals where id = p_referral) then
    raise exception 'That referral could not be found.' using errcode = 'P0002';
  end if;
  update public.sms_messages set referral_id = p_referral, needs_review = false where id = p_message returning * into m;
  perform public.write_audit('update', 'sms_message', p_message::text, 'Reply linked to a referral');
  return public.sms_json(m);
end;
$$;

-- ---------------------------------------------------------------------------
-- Grants
-- ---------------------------------------------------------------------------
revoke all on function public.messaging_enabled(), public.require_messaging(), public.sms_merge_values(uuid),
  public.render_sms_body(text, jsonb), public.cadence_template_key(uuid, integer) from public, anon, authenticated;
revoke all on function api.sms_send(jsonb), api.sms_resend(uuid, text), api.sms_resolve_review(uuid), api.sms_link_inbound(uuid, uuid)
  from public, anon;
grant execute on function api.sms_send(jsonb), api.sms_resend(uuid, text), api.sms_resolve_review(uuid), api.sms_link_inbound(uuid, uuid)
  to authenticated;
