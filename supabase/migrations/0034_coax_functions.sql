-- 0034_coax_functions.sql
-- The Coax functions. Internal ones are for the Edge Functions (service role only, schema internal, 0022). The api ones
-- are for the Settings screen and check the caller with require_permission.
--
--   internal.coax_resolve_location(referral)          the confirmed location to send from, or null. Never a guess.
--   internal.sms_claim_row(message)                    shared by the two claim functions below (the caller holds the row lock)
--   internal.sms_take_for_send(message)                claims one text by id (single id mode, as before)
--   internal.sms_claim_queued(limit)                   drain mode: claims up to `limit` queued texts with skip locked
--   internal.sms_record_result(...)                    records the Coax outcome: sent, failed or unknown
--   internal.coax_clinics_for_match()                  active clinics, for the location suggestions
--   internal.coax_locations_upsert(locations)          the daily location sync (never confirms a clinic)
--   internal.coax_poll_targets(limit)                  open enquiries we opened, least recently polled first
--   internal.coax_poll_apply(...)                      the result of one poll, including any new reply (order trail kept)
--   api.coax_locations_list(query)                     paged, for the Settings panel (lookups.view)
--   api.coax_location_confirm(input)                   confirm or clear the clinic of a location (lookups.edit)
--
-- Texts that cannot be sent (no confirmed location, bad mobile) become failed with needs_review, so they leave the queue and
-- show in the Inbox. A send that might have reached the patient becomes unknown and is never queued again.

-- ---------------------------------------------------------------------------
-- The location for a referral: the clinic's confirmed location, else the confirmed UMG location. Null when neither exists.
-- ---------------------------------------------------------------------------
create or replace function internal.coax_resolve_location(p_referral uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_clinic uuid;
  v_location text;
begin
  select r.preferred_clinic_id into v_clinic from public.referrals r where r.id = p_referral;
  if v_clinic is not null then
    select cl.coax_location_id into v_location from public.coax_locations cl where cl.clinic_id = v_clinic and cl.active;
    if v_location is not null then
      return jsonb_build_object('coaxLocationId', v_location, 'source', 'clinic');
    end if;
  end if;
  select cl.coax_location_id into v_location
  from public.coax_locations cl join public.clinics c on c.id = cl.clinic_id
  where c.code = 'UMG' and cl.active;
  if v_location is not null then
    return jsonb_build_object('coaxLocationId', v_location, 'source', 'fallback');
  end if;
  return null;
end;
$$;

-- ---------------------------------------------------------------------------
-- Claiming. The row lock is held by the caller. On success the row is `sending` before any call to Coax is made.
-- ---------------------------------------------------------------------------
create or replace function internal.sms_claim_row(m public.sms_messages)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_to text;
  v_loc jsonb;
begin
  v_to := public.digits_only(m.to_phone);
  if v_to is null or v_to !~ '^04\d{8}$' then
    update public.sms_messages set status = 'failed', error = 'Invalid mobile number', needs_review = true where id = m.id;
    insert into public.sms_message_events (sms_message_id, event, detail) values (m.id, 'send_failed', '{"reason": "invalid_mobile"}');
    insert into public.audit_log (actor_id, actor_name, action, entity_type, entity_id, summary)
    values (null, 'Coax', 'sms_failed', 'sms_message', m.id::text, 'Text failed: invalid mobile number');
    return jsonb_build_object('skipped', true, 'reason', 'invalid_mobile');
  end if;

  v_loc := internal.coax_resolve_location(m.referral_id);
  if v_loc is null then
    update public.sms_messages set status = 'failed', error = 'No confirmed Coax location for this clinic', needs_review = true where id = m.id;
    insert into public.sms_message_events (sms_message_id, event, detail) values (m.id, 'location_resolved', '{"found": false}');
    insert into public.audit_log (actor_id, actor_name, action, entity_type, entity_id, summary)
    values (null, 'Coax', 'sms_failed', 'sms_message', m.id::text, 'Text failed: no confirmed Coax location for the clinic');
    return jsonb_build_object('skipped', true, 'reason', 'no_location');
  end if;

  update public.sms_messages
  set status = 'sending', error = null, needs_review = false,
      coax_location_id = v_loc ->> 'coaxLocationId', location_source = v_loc ->> 'source'
  where id = m.id;
  insert into public.sms_message_events (sms_message_id, event, detail)
  values (m.id, 'location_resolved', jsonb_build_object('found', true, 'source', v_loc ->> 'source'));
  -- Written when the send is claimed, just before the Coax call is made.
  insert into public.sms_message_events (sms_message_id, event) values (m.id, 'claimed');

  return jsonb_build_object('send', true, 'id', m.id, 'to', v_to, 'body', m.body,
                            'coaxLocationId', v_loc ->> 'coaxLocationId');
end;
$$;

create or replace function internal.sms_take_for_send(p_message uuid)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  m public.sms_messages;
begin
  select * into m from public.sms_messages where id = p_message for update;
  if not found then
    return jsonb_build_object('skipped', true, 'reason', 'not_found');
  end if;
  if m.direction <> 'outbound' or m.status not in ('queued', 'failed') then
    return jsonb_build_object('skipped', true, 'reason', 'already_' || m.status::text);
  end if;
  if not public.messaging_enabled() then
    return jsonb_build_object('skipped', true, 'reason', 'texting_off');
  end if;
  return internal.sms_claim_row(m);
end;
$$;

-- Drain mode. Returns a json array of claims ready to send (at most 10 per call, so one run stays inside the Edge Function time
-- limit). A text claimed earlier and still `sending` after 5 minutes means the function died mid send: it becomes unknown.
create or replace function internal.sms_claim_queued(p_limit integer)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  m public.sms_messages;
  v_claim jsonb;
  v_out jsonb := '[]'::jsonb;
begin
  if not public.messaging_enabled() then
    return v_out;
  end if;

  for m in
    update public.sms_messages set status = 'unknown', error = 'The send did not finish. Check Coax before sending again.', needs_review = true
    where direction = 'outbound' and status = 'sending' and updated_at < now() - interval '5 minutes'
    returning *
  loop
    insert into public.sms_message_events (sms_message_id, event, detail) values (m.id, 'send_unknown', '{"reason": "interrupted"}');
  end loop;

  for m in
    select * from public.sms_messages
    where direction = 'outbound' and status = 'queued'
    order by created_at
    limit least(greatest(coalesce(p_limit, 10), 1), 10)
    for update skip locked
  loop
    v_claim := internal.sms_claim_row(m);
    if v_claim ->> 'send' = 'true' then
      v_out := v_out || jsonb_build_array(v_claim);
    end if;
  end loop;
  return v_out;
end;
$$;

-- The Coax outcome for one text that is `sending`. The Edge Function decides the outcome (see coax-send):
--   p_ok true with a message id   -> sent (an enquiry id, when Coax returns one, is kept for polling)
--   p_unknown true, or p_ok true without a message id -> unknown: never sent again automatically
--   otherwise                      -> failed, with a plain reason
-- Replaces the 4 argument version from 0022, which is dropped so no overload is left behind.
drop function if exists internal.sms_record_result(uuid, boolean, text, text);

create or replace function internal.sms_record_result(
  p_message uuid, p_ok boolean, p_coax_id text, p_error text,
  p_enquiry_id text default null, p_unknown boolean default false, p_http_status integer default null)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  m public.sms_messages;
  v_ok boolean := coalesce(p_ok, false) and nullif(p_coax_id, '') is not null;
  v_unknown boolean := not v_ok and (coalesce(p_unknown, false) or coalesce(p_ok, false));
  v_error text := left(coalesce(nullif(btrim(p_error), ''), 'Text could not be sent'), 200);
begin
  select * into m from public.sms_messages where id = p_message and direction = 'outbound' for update;
  if not found or m.status <> 'sending' then
    raise exception 'That text is not waiting for an answer from Coax.' using errcode = '22023';
  end if;

  if v_ok then
    update public.sms_messages
    set status = 'sent', coax_id = p_coax_id, coax_enquiry_id = nullif(p_enquiry_id, ''), error = null, needs_review = false
    where id = p_message;
    if nullif(p_enquiry_id, '') is not null then
      -- Our own message is the last one in the enquiry, so the first poll does not mistake it for a reply.
      insert into public.coax_enquiries (coax_enquiry_id, referral_id, coax_location_id, last_message_id, last_message_hash)
      values (p_enquiry_id, m.referral_id, m.coax_location_id, p_coax_id, md5(p_coax_id || '|'))
      on conflict (coax_enquiry_id) do update
        set referral_id = coalesce(public.coax_enquiries.referral_id, excluded.referral_id),
            coax_location_id = excluded.coax_location_id,
            last_message_id = excluded.last_message_id,
            last_message_hash = excluded.last_message_hash,
            status = null, closed_at = null;
    end if;
    insert into public.sms_message_events (sms_message_id, coax_enquiry_id, event, http_status, coax_message_id)
    values (p_message, nullif(p_enquiry_id, ''), 'response_received', p_http_status, p_coax_id);
    insert into public.audit_log (actor_id, actor_name, action, entity_type, entity_id, summary)
    values (null, 'Coax', 'sms_sent', 'sms_message', p_message::text, 'Text sent');
  elsif v_unknown then
    update public.sms_messages
    set status = 'unknown', coax_id = coalesce(nullif(p_coax_id, ''), coax_id), error = v_error, needs_review = true
    where id = p_message;
    insert into public.sms_message_events (sms_message_id, event, http_status, coax_message_id, detail)
    values (p_message, 'send_unknown', p_http_status, nullif(p_coax_id, ''), jsonb_build_object('reason', v_error));
    insert into public.audit_log (actor_id, actor_name, action, entity_type, entity_id, summary)
    values (null, 'Coax', 'sms_failed', 'sms_message', p_message::text, 'Text status unknown. Check Coax before sending again.');
  else
    update public.sms_messages set status = 'failed', error = v_error, needs_review = true where id = p_message;
    insert into public.sms_message_events (sms_message_id, event, http_status, detail)
    values (p_message, 'send_failed', p_http_status, jsonb_build_object('reason', v_error));
    insert into public.audit_log (actor_id, actor_name, action, entity_type, entity_id, summary)
    values (null, 'Coax', 'sms_failed', 'sms_message', p_message::text, 'Text failed: ' || v_error);
  end if;
end;
$$;

-- Every outbound text gets a `queued` trail row when it is created, whichever function queues it.
create or replace function public.sms_messages_trail()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.direction = 'outbound' then
    insert into public.sms_message_events (sms_message_id, event) values (new.id, 'queued');
  end if;
  return new;
end;
$$;
revoke all on function public.sms_messages_trail() from public, anon, authenticated;

create trigger sms_messages_trail after insert on public.sms_messages
  for each row execute function public.sms_messages_trail();

-- ---------------------------------------------------------------------------
-- Locations
-- ---------------------------------------------------------------------------
create or replace function internal.coax_clinics_for_match()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'code', c.code, 'name', c.name, 'phone', c.phone, 'address', c.address)
                            order by c.code), '[]'::jsonb)
  from public.clinics c
  where c.active;
$$;

-- p_locations: [{ id, name, address, phone, suggestedClinicId, raw }]. An empty list is refused, so a bad response cannot mark
-- every location as gone. Locations not in the list become inactive. Nothing is confirmed here.
create or replace function internal.coax_locations_upsert(p_locations jsonb)
returns integer
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  l jsonb;
  v_ids text[] := '{}';
  v_count integer := 0;
begin
  if jsonb_typeof(p_locations) <> 'array' or jsonb_array_length(p_locations) = 0 then
    raise exception 'No Coax locations were returned.' using errcode = '22023';
  end if;
  for l in select * from jsonb_array_elements(p_locations) loop
    insert into public.coax_locations (coax_location_id, name, address, phone, raw, suggested_clinic_id, last_seen_at, active)
    values (l ->> 'id', left(coalesce(nullif(btrim(l ->> 'name'), ''), 'Unnamed location'), 200), l ->> 'address', l ->> 'phone',
            l, public.try_uuid(l ->> 'suggestedClinicId'), now(), true)
    on conflict (coax_location_id) do update
      set name = excluded.name, address = excluded.address, phone = excluded.phone, raw = excluded.raw,
          suggested_clinic_id = excluded.suggested_clinic_id, last_seen_at = now(), active = true;
    v_ids := v_ids || (l ->> 'id');
    v_count := v_count + 1;
  end loop;
  update public.coax_locations set active = false where active and not (coax_location_id = any (v_ids));
  return v_count;
end;
$$;

create or replace function api.coax_locations_list(p_query jsonb default '{}'::jsonb)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_page integer := greatest(1, coalesce(nullif(p_query ->> 'page', '')::integer, 1));
  v_size integer := least(greatest(coalesce(nullif(p_query ->> 'pageSize', '')::integer, 100), 1), 100);
  v_total integer;
  v_unmatched integer;
  v_rows jsonb;
begin
  perform public.require_permission('lookups.view');

  select count(*), count(*) filter (where cl.active and cl.clinic_id is null)
  into v_total, v_unmatched
  from public.coax_locations cl;

  select coalesce(jsonb_agg(r.j), '[]'::jsonb) into v_rows
  from (
    select jsonb_build_object(
             'coaxLocationId', cl.coax_location_id, 'name', cl.name, 'address', cl.address, 'phone', cl.phone, 'active', cl.active,
             'suggestedClinicId', cl.suggested_clinic_id, 'suggestedClinicName', sc.name,
             'clinicId', cl.clinic_id, 'clinicName', cc.name, 'confirmedAt', cl.confirmed_at, 'lastSeenAt', cl.last_seen_at) as j
    from public.coax_locations cl
    left join public.clinics sc on sc.id = cl.suggested_clinic_id
    left join public.clinics cc on cc.id = cl.clinic_id
    order by lower(cl.name), cl.coax_location_id
    limit v_size offset (v_page - 1) * v_size
  ) r;

  return jsonb_build_object('page', v_page, 'pageSize', v_size, 'total', v_total, 'unmatched', v_unmatched, 'rows', v_rows);
end;
$$;

-- Input: { coaxLocationId, clinicId } where clinicId null clears the link. One clinic can have one location.
create or replace function api.coax_location_confirm(p_input jsonb)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_loc text := nullif(btrim(p_input ->> 'coaxLocationId'), '');
  v_clinic_text text := nullif(btrim(p_input ->> 'clinicId'), '');
  v_clinic uuid := public.try_uuid(v_clinic_text);
  cl public.coax_locations;
  c public.clinics;
begin
  perform public.require_permission('lookups.edit');

  select * into cl from public.coax_locations where coax_location_id = v_loc for update;
  if not found then
    raise exception 'That Coax location could not be found.' using errcode = 'P0002';
  end if;
  if v_clinic_text is not null then
    select * into c from public.clinics where id = v_clinic and active;
    if not found then
      raise exception 'Choose an active clinic.' using errcode = '22023';
    end if;
    if exists (select 1 from public.coax_locations x where x.clinic_id = v_clinic and x.coax_location_id <> v_loc) then
      raise exception 'That clinic already has a Coax location. Clear that one first.' using errcode = '22023';
    end if;
  end if;

  update public.coax_locations
  set clinic_id = v_clinic, confirmed_by = (select auth.uid()), confirmed_at = case when v_clinic is null then null else now() end
  where coax_location_id = v_loc;

  insert into public.audit_log (actor_id, actor_name, action, entity_type, entity_id, summary)
  values ((select auth.uid()), coalesce((select s.name from public.staff s where s.id = public.current_staff_id()), 'Staff'),
          'settings_updated', 'coax_location', v_loc,
          case when v_clinic is null then 'Coax location cleared from its clinic'
               else 'Coax location confirmed for ' || c.name end);

  return jsonb_build_object('coaxLocationId', v_loc, 'clinicId', v_clinic);
end;
$$;

-- ---------------------------------------------------------------------------
-- Polling
-- ---------------------------------------------------------------------------
-- Open enquiries we opened, least recently polled first (never polled first). Closed ones are not polled again.
create or replace function internal.coax_poll_targets(p_limit integer)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object('coaxEnquiryId', e.coax_enquiry_id, 'lastMessageId', e.last_message_id,
                                               'status', e.status) order by e.last_polled_at nulls first), '[]'::jsonb)
  from (select * from public.coax_enquiries
        where closed_at is null
        order by last_polled_at nulls first
        limit least(greatest(coalesce(p_limit, 200), 1), 1000)) e;
$$;

-- One poll result for one enquiry we opened. p_error set means the poll failed (counted, never closes anything).
-- A last message that is not one of our own texts is recorded as a reply needing review, once (coax_id is unique).
-- A status of closed (case ignored) sets closed_at and stops polling. Referral status is never changed.
create or replace function internal.coax_poll_apply(
  p_enquiry text, p_status text, p_last_message_id text, p_body text, p_error text default null)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  e public.coax_enquiries;
  v_hash text;
  v_changed boolean;
  v_closed boolean;
  v_reply uuid;
begin
  select * into e from public.coax_enquiries where coax_enquiry_id = p_enquiry for update;
  if not found then
    return jsonb_build_object('known', false);
  end if;

  if nullif(p_error, '') is not null then
    update public.coax_enquiries set poll_failures = poll_failures + 1, last_polled_at = now() where coax_enquiry_id = p_enquiry;
    insert into public.sms_message_events (coax_enquiry_id, event, detail)
    values (p_enquiry, 'poll_snapshot', jsonb_build_object('error', left(p_error, 200)));
    return jsonb_build_object('known', true, 'error', true);
  end if;

  v_hash := md5(coalesce(p_last_message_id, '') || '|' || coalesce(p_status, ''));
  v_changed := e.last_message_hash is distinct from v_hash;
  v_closed := lower(btrim(coalesce(p_status, ''))) = 'closed';

  if p_last_message_id is not null and p_last_message_id is distinct from e.last_message_id
     and not exists (select 1 from public.sms_messages m where m.coax_id = p_last_message_id) then
    insert into public.sms_messages (referral_id, direction, body, status, needs_review, coax_id, coax_enquiry_id, coax_location_id, channel)
    values (e.referral_id, 'inbound', left(coalesce(p_body, ''), 1600), 'received', true, p_last_message_id, p_enquiry, e.coax_location_id, 'sms')
    returning id into v_reply;
    insert into public.sms_message_events (sms_message_id, coax_enquiry_id, event, coax_message_id)
    values (v_reply, p_enquiry, 'reply_detected', p_last_message_id);
    insert into public.audit_log (actor_id, actor_name, action, entity_type, entity_id, summary)
    values (null, 'Coax', 'sms_received', 'sms_message', v_reply::text,
            case when e.referral_id is null then 'Reply received on a Coax enquiry, not matched to a referral' else 'Reply received on a Coax enquiry' end);
  end if;

  insert into public.sms_message_events (coax_enquiry_id, event, detail)
  values (p_enquiry, 'poll_snapshot', jsonb_build_object('status', left(coalesce(p_status, ''), 40), 'changed', v_changed));
  if lower(coalesce(p_status, '')) not in ('open', 'closed') then
    -- The status values are not documented. Anything other than open or closed is logged for review.
    insert into public.sms_message_events (coax_enquiry_id, event, detail)
    values (p_enquiry, 'poll_snapshot', jsonb_build_object('unexpectedStatus', left(coalesce(p_status, ''), 40)));
  end if;

  if v_closed and e.closed_at is null then
    insert into public.sms_message_events (coax_enquiry_id, event) values (p_enquiry, 'enquiry_closed');
  end if;

  update public.coax_enquiries
  set status = p_status,
      last_message_id = p_last_message_id,
      last_message_hash = v_hash,
      last_polled_at = now(),
      last_changed_at = case when v_changed then now() else e.last_changed_at end,
      poll_failures = 0,
      closed_at = case when v_closed then coalesce(e.closed_at, now()) else e.closed_at end
  where coax_enquiry_id = p_enquiry;

  return jsonb_build_object('known', true, 'changed', v_changed, 'reply', v_reply is not null, 'closed', v_closed);
end;
$$;

-- ---------------------------------------------------------------------------
-- Who may run what. Internal functions: service role only. Api functions: signed in users, checked inside.
-- ---------------------------------------------------------------------------
revoke all on function
  internal.coax_resolve_location(uuid), internal.sms_claim_row(public.sms_messages), internal.sms_take_for_send(uuid),
  internal.sms_claim_queued(integer), internal.sms_record_result(uuid, boolean, text, text, text, boolean, integer),
  internal.coax_clinics_for_match(), internal.coax_locations_upsert(jsonb), internal.coax_poll_targets(integer),
  internal.coax_poll_apply(text, text, text, text, text)
  from public, anon, authenticated;
grant execute on function
  internal.coax_resolve_location(uuid), internal.sms_take_for_send(uuid),
  internal.sms_claim_queued(integer), internal.sms_record_result(uuid, boolean, text, text, text, boolean, integer),
  internal.coax_clinics_for_match(), internal.coax_locations_upsert(jsonb), internal.coax_poll_targets(integer),
  internal.coax_poll_apply(text, text, text, text, text)
  to service_role;

revoke all on function api.coax_locations_list(jsonb), api.coax_location_confirm(jsonb) from public, anon;
grant execute on function api.coax_locations_list(jsonb), api.coax_location_confirm(jsonb) to authenticated;

-- ---------------------------------------------------------------------------
-- Step 0 "Coax #1 already queued" must also count a text that is sending or unknown, so a bulk run never sends the first text
-- twice. The body is the 0013 version with that list widened (copied, not rewritten).
-- ---------------------------------------------------------------------------
create or replace function public.batch_skip_reason(
  r public.referrals, p_action text, p_outcome text, p_send_sms boolean, p_before_final boolean, p_messaging boolean
)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_closed boolean := r.closed_reason is not null or public.status_is_closed(r.status);
  v_sends_text boolean;
begin
  if r.status = 'do_not_contact' then
    return 'Do not contact';
  end if;
  if p_action in ('send_coax', 'log_outcome') then
    if v_closed then return 'Closed. Reopen it to contact.'; end if;
    if r.flag_hcf then return 'HCF, not to call'; end if;
    if r.current_step >= 4 then return 'Cadence finished, nothing due'; end if;
    if p_action = 'log_outcome' and r.current_step = 0 then return 'Coax #1 not sent yet'; end if;
    v_sends_text := p_action = 'send_coax' or (p_outcome in ('lm_coax_sent', 'coax_sent') and coalesce(p_send_sms, true));
    -- The number only matters when a text would really go. With texting off no text is queued, so the call still logs.
    if v_sends_text and p_messaging then
      if nullif(btrim(r.phone), '') is null then return 'No mobile number on file'; end if;
      if not public.is_au_phone(r.phone) then return 'Mobile number is not valid'; end if;
    end if;
    -- Template and queue checks only matter when a text would really go. With texting off the step is marked by hand.
    if p_action = 'send_coax' and p_messaging then
      if not exists (select 1 from public.sms_templates t where t.key = public.cadence_template_key(r.id, r.current_step)) then
        return 'No text template for this step';
      end if;
      if r.current_step = 0 and exists (
        select 1 from public.sms_messages m join public.sms_templates t on t.key = m.template_key
        where m.referral_id = r.id and m.direction = 'outbound' and t.step = 0 and m.status in ('queued', 'sending', 'sent', 'delivered', 'unknown')
      ) then
        return 'Coax #1 already queued';
      end if;
    end if;
    return null;
  elsif p_action = 'assign_owner' then
    return case when v_closed then 'Closed' end;
  elsif p_action = 'to_call_us' then
    if r.status = 'to_call_us' then return 'Already marked to call us'; end if;
    return case when v_closed then 'Closed. Reopen it first.' end;
  elsif p_action = 'close_unsuccessful' then
    if v_closed then return 'Already closed'; end if;
    return case when r.current_step < 4 and not coalesce(p_before_final, false) then 'Cadence not finished' end;
  end if;
  return null;
end;
$$;
