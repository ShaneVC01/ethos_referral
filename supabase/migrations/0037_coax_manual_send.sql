-- 0037_coax_manual_send.sql
-- Manual sending only, the contact fields sent to Coax, and the messaging switch on.
--
--   * internal.sms_claim_row also returns the name and email of the person the text goes to (the referral's patient, the
--     same person whose mobile is texted). Both are null when not held. sendToCoax sends them with the mobile.
--   * The per minute drain (coax-send-drain) is unscheduled and internal.coax_drain_if_due is dropped. Nothing queues a send
--     on a timer. The daily location sync and enquiry poll stay.
--   * app_settings.messaging_enabled is on, so the staff "Send message" path works. The switch stays in the database as a
--     backend emergency stop: while it is false every send is refused.
--   * internal.public_referral_create no longer queues Coax #1, and api.batch_run refuses send_coax. Either would leave a queued
--     text that nothing sends and that blocks Send messages ("Coax #1 already queued").
--   * require_messaging says "Texting is paused" rather than "Coax is not connected".

-- The claim, as 0034 defined it, plus the person's name and email.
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
  v_name text;
  v_email text;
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

  -- The name and email are the referral's patient, and only when the mobile texted is that patient's own (a corrected or typed
  -- number belongs to someone else, so nothing is sent). An email that is not plausible is not sent.
  select nullif(btrim(concat_ws(' ', r.patient_first_name, r.patient_last_name)), ''),
         case when public.is_email(btrim(r.email)) then btrim(r.email) end
  into v_name, v_email
  from public.referrals r
  where r.id = m.referral_id and public.digits_only(r.phone) = v_to;

  update public.sms_messages
  set status = 'sending', error = null, needs_review = false,
      coax_location_id = v_loc ->> 'coaxLocationId', location_source = v_loc ->> 'source'
  where id = m.id;
  insert into public.sms_message_events (sms_message_id, event, detail)
  values (m.id, 'location_resolved', jsonb_build_object('found', true, 'source', v_loc ->> 'source'));
  -- Written just before the Coax call. Says which contact fields are in the request (never their values).
  insert into public.sms_message_events (sms_message_id, event, detail)
  values (m.id, 'claimed', jsonb_build_object('nameSent', v_name is not null, 'emailSent', v_email is not null));

  return jsonb_build_object('send', true, 'id', m.id, 'to', v_to, 'body', m.body,
                            'coaxLocationId', v_loc ->> 'coaxLocationId', 'name', v_name, 'email', v_email);
end;
$$;

-- Nothing is queued and sent on a timer any more. Unschedule only if the job exists, so a database without it still migrates.
do $$
begin
  if exists (select 1 from cron.job where jobname = 'coax-send-drain') then
    perform cron.unschedule('coax-send-drain');
  end if;
end;
$$;

drop function if exists internal.coax_drain_if_due();

-- Texting is always available to staff. The switch is still checked by every send (require_messaging, sms_take_for_send).
update public.app_settings set messaging_enabled = true where id = 'default';

-- The refusal staff see when the emergency stop is on. It no longer says Coax is not connected.
create or replace function public.require_messaging()
returns void
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not public.messaging_enabled() then
    raise exception 'Texting is paused, so nothing was sent. Nothing was saved.' using errcode = '55000';
  end if;
end;
$$;

-- Public form referrals no longer queue Coax #1 at receipt. Sending is manual only, and a queued step 0 row would block the
-- staff send (batch_skip_reason refuses "Coax #1 already queued"). Staff send Coax #1 from Today, which queues and sends it.
-- The body is the 0030 version with the queue call removed (copied, not rewritten).

create or replace function internal.public_referral_create(p jsonb)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_pat jsonb := p -> 'patient';
  v_pref jsonb := p -> 'preferences';
  v_ref jsonb := p -> 'referrer';
  v_clinic text := nullif(v_pref ->> 'clinicId', '');
  v_ortho text := nullif(v_pref ->> 'orthodontistId', '');
  v_nearest boolean := coalesce(v_clinic = 'nearest', false);
  v_next boolean := coalesce(v_ortho = 'next_available', false);
  v_urgent text := nullif(btrim(v_pref ->> 'urgentReason'), '');
  v_language text := nullif(btrim(v_pref ->> 'interpreterLanguage'), '');
  v_guardian text := nullif(btrim(v_pat ->> 'guardianName'), '');
  -- The referrer is a person (first and last name, as on the website form) at a practice. The name is what the staff screens
  -- show and what links to the Referrer Master. The practice name leads the address line. Older payloads (practiceName and
  -- address only) still work.
  v_ref_name text := coalesce(nullif(btrim(concat_ws(' ', v_ref ->> 'firstName', v_ref ->> 'lastName')), ''), nullif(btrim(v_ref ->> 'practiceName'), ''));
  v_ref_address text := coalesce(nullif(concat_ws(', ', case when nullif(btrim(concat_ws(' ', v_ref ->> 'firstName', v_ref ->> 'lastName')), '') is not null then nullif(btrim(v_ref ->> 'practiceName'), '') end, nullif(btrim(v_ref ->> 'street'), ''), nullif(btrim(v_ref ->> 'suburb'), '')), ''), v_ref ->> 'address');
  v_referral_date date := public.try_date(nullif(p ->> 'referralDate', ''));
  v_today date := public.brisbane_day(now());
  v_received text;
  v_match text;
  v_key text;
  v_dupe boolean;
  v_comments text;
  v_clean jsonb;
  v_row public.referrals;
begin
  if jsonb_typeof(p) <> 'object' or jsonb_typeof(v_pat) <> 'object' or jsonb_typeof(v_pref) <> 'object' then
    raise exception 'The form details are missing.' using errcode = '22023';
  end if;
  if (p ->> 'consent') is distinct from 'true' then
    raise exception 'Consent is required.' using errcode = '22023';
  end if;
  if (p ->> 'submitter') <> all (array['practice', 'patient']) then
    raise exception 'Choose who is sending the referral.' using errcode = '22023';
  end if;
  if coalesce(v_pat ->> 'mobile', '') !~ '^04\d{8}$' then
    raise exception 'Enter an Australian mobile number.' using errcode = '22023';
  end if;
  if p ->> 'submitter' = 'practice' then
    if nullif(btrim(v_pref ->> 'comments'), '') is null then raise exception 'Tell us why you are referring this patient.' using errcode = '22023'; end if;
    -- The date of the referral may be earlier than today but never in the future, and not more than a year back.
    if nullif(p ->> 'referralDate', '') is not null and (v_referral_date is null or v_referral_date > v_today or v_referral_date < v_today - 365) then
      raise exception 'Check the date of the referral.' using errcode = '22023';
    end if;
    -- Today keeps the real time of receipt. An earlier day is held at midday Brisbane time.
    if v_referral_date is not null and v_referral_date < v_today then v_received := to_char(v_referral_date, 'YYYY-MM-DD') || ' 12:00:00+10'; end if;
  end if;
  if p ->> 'submitter' = 'patient' then
    if v_nearest then raise exception 'Select the nearest branch.' using errcode = '22023'; end if;
    if nullif(btrim(v_pat ->> 'email'), '') is null then raise exception 'Enter an email address.' using errcode = '22023'; end if;
    if nullif(btrim(v_pref ->> 'comments'), '') is null then raise exception 'Tell us how we can help.' using errcode = '22023'; end if;
  end if;
  -- A choice that is not a real, active clinic or orthodontist is refused rather than quietly dropped.
  if not v_nearest and not exists (select 1 from public.clinics c where c.id = public.try_uuid(v_clinic) and c.active) then
    raise exception 'Choose a clinic from the list.' using errcode = '22023';
  end if;
  if not v_next and not exists (select 1 from public.orthodontists o where o.id = public.try_uuid(v_ortho) and o.active) then
    raise exception 'Choose an orthodontist from the list.' using errcode = '22023';
  end if;
  -- A flood guard behind Turnstile: far more public referrals than the clinics ever get in ten minutes.
  if (select count(*) from public.referrals r where r.source = 'ethos_online' and r.created_at > now() - interval '10 minutes') >= 100 then
    raise exception 'The form is busy. Try again in a few minutes.' using errcode = '53300';
  end if;

  v_key := public.dedupe_key(v_pat ->> 'firstName', v_pat ->> 'lastName', v_pat ->> 'mobile', public.try_date(v_pat ->> 'dob'));
  v_dupe := exists (select 1 from public.referrals r where r.dedupe_key = v_key and r.received_at > now() - interval '90 days');

  v_comments := nullif(concat_ws(E'\n',
    nullif(btrim(v_pref ->> 'comments'), ''),
    case when v_urgent is not null then 'Urgent: ' || v_urgent end,
    case when v_guardian is not null then 'Guardian: ' || v_guardian end,
    case when v_dupe then 'Possible duplicate of an existing referral. Check before contacting.' end), '');

  -- A referrer who is clearly in the Referrer Master is linked at once and silently. Anyone else is kept as the typed
  -- details, for staff to match or add from the referral.
  v_match := case when jsonb_typeof(v_ref) = 'object'
                  then public.match_referrer(v_ref ->> 'firstName', v_ref ->> 'lastName', v_ref ->> 'email', v_ref ->> 'phone', v_ref ->> 'practiceName') end;

  v_clean := public.referral_clean_input(jsonb_build_object(
    'source', 'ethos_online',
    'receivedAt', v_received,
    'submissionType', case when p ->> 'submitter' = 'practice' then 'referring_patient' else 'new_appointment' end,
    'patientFirstName', v_pat ->> 'firstName',
    'patientLastName', v_pat ->> 'lastName',
    'dob', v_pat ->> 'dob',
    'phone', v_pat ->> 'mobile',
    'contactPerson', v_guardian,
    'email', v_pat ->> 'email',
    'address', nullif(btrim(concat_ws(' ', nullif(concat_ws(', ', nullif(btrim(v_pat ->> 'street'), ''), nullif(btrim(v_pat ->> 'suburb'), '')), ''), nullif(btrim(v_pat ->> 'postcode'), ''))), ''),
    'preferredClinicId', case when v_nearest then null else v_clinic end,
    'preferredClinicIsNearest', v_nearest,
    'preferredOrthodontistId', case when v_next then null else v_ortho end,
    'preferredOrthodontistIsNextAvailable', v_next,
    'referrerId', v_match,
    'referrerText', case when jsonb_typeof(v_ref) = 'object'
                         then jsonb_build_object('name', v_ref_name, 'address', v_ref_address, 'phone', v_ref ->> 'phone', 'email', v_ref ->> 'email') end,
    'comments', v_comments,
    'flags', jsonb_build_object('urgent', v_urgent is not null, 'languageSupport', v_language is not null,
                                'femaleOrthoRequested', coalesce((v_pref ->> 'femaleOrthodontist')::boolean, false))) ||
    jsonb_build_object('urgentReason', v_urgent));

  v_row := public.insert_referral(v_clean, 'new', 0, null, null, null, v_comments);
  insert into public.audit_log (actor_id, actor_name, action, entity_type, entity_id, summary)
  values (null, 'Public form', 'create', 'referral', v_row.id::text,
          'Referral ' || v_row.reference_number || ' received from the public form' || case when v_dupe then ', flagged as a possible duplicate' else '' end ||
          case when v_match is not null then ', linked to referrer ' || v_match else '' end);

  return jsonb_build_object('id', v_row.id, 'reference', v_row.reference_number);
end;
$$;

-- api.batch_run refuses send_coax. A batch Coax #1 would only queue a text, which nothing then sends, and the queued row would block
-- Send messages ("Coax #1 already queued"). Texts go out one referral at a time from Send messages. Every other action is
-- unchanged: this is the 0013 body with that refusal added (copied, not rewritten).

create or replace function api.batch_run(p_request jsonb)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_action text := p_request -> 'params' ->> 'action';
  v_dry boolean := coalesce((p_request ->> 'dryRun')::boolean, false);
  v_perm text;
  v_messaging boolean := public.messaging_enabled();
  v_ids uuid[];
  v_id uuid;
  r public.referrals;
  v_skip text;
  v_outcome text := p_request -> 'params' ->> 'outcome';
  v_channel public.contact_channel;
  v_send_sms boolean := (p_request -> 'params' ->> 'sendSms')::boolean;
  v_notes text := left(btrim(coalesce(p_request -> 'params' ->> 'notes', '')), 1000);
  v_reason text := left(btrim(coalesce(p_request -> 'params' ->> 'reason', '')), 200);
  v_notify boolean := coalesce((p_request -> 'params' ->> 'notifyReferrer')::boolean, false);
  v_before_final boolean := coalesce((p_request -> 'params' ->> 'beforeFinal')::boolean, false);
  v_staff uuid := public.try_uuid(nullif(p_request -> 'params' ->> 'staffId', ''));
  v_targets uuid[] := '{}';
  v_skipped jsonb := '[]'::jsonb;
  v_samples jsonb := '[]'::jsonb;
  v_sample_key text;
  v_label text;
  v_csv text;
  v_existing integer;
begin
  perform public.require_permission('referral.batch');
  if v_action = 'send_coax' then
    raise exception 'Send texts from Send messages, one referral at a time.' using errcode = '22023';
  end if;
  v_perm := case v_action
    when 'send_coax' then case when v_messaging then 'sms.send' else 'contact.log' end
    when 'log_outcome' then 'contact.log'
    when 'assign_owner' then 'referral.edit'
    when 'to_call_us' then 'referral.edit'
    when 'close_unsuccessful' then 'referral.edit'
    when 'export_csv' then 'referral.view'
  end;
  if v_perm is null then
    raise exception 'Choose an action.' using errcode = '22023';
  end if;
  perform public.require_permission(v_perm);

  if v_action = 'log_outcome' then
    if v_outcome is null or v_outcome <> all (array['lm_coax_sent', 'coax_sent', 'spoke_pt_parent', 'emailed']) then
      raise exception 'Choose an outcome that can be logged in a batch.' using errcode = '22023';
    end if;
    v_channel := case v_outcome when 'coax_sent' then 'sms' when 'emailed' then 'email' else 'call' end;
  elsif v_action = 'assign_owner' then
    if nullif(p_request -> 'params' ->> 'staffId', '') is not null
       and not exists (select 1 from public.staff where id = v_staff and active) then
      raise exception 'Choose an active staff member.' using errcode = '22023';
    end if;
  end if;

  v_ids := public.batch_selection_ids(p_request -> 'selection');
  if coalesce(array_length(v_ids, 1), 0) = 0 then
    raise exception 'Select at least one referral first.' using errcode = '22023';
  end if;

  if v_action = 'export_csv' then
    select count(*) into v_existing from public.referrals where id = any (v_ids);
    select coalesce(jsonb_agg(jsonb_build_object('id', x, 'reason', 'No longer exists', 'label', x::text)), '[]'::jsonb) into v_skipped
    from unnest(v_ids) x where not exists (select 1 from public.referrals where id = x);
    if not v_dry then
      v_csv := public.referrals_csv('r.id = any (select jsonb_array_elements_text($1 -> ''ids'')::uuid)', 'r.received_at desc',
        jsonb_build_object('ids', to_jsonb(v_ids)), public.brisbane_day(now()));
    end if;
    return jsonb_strip_nulls(jsonb_build_object('done', v_existing, 'matched', array_length(v_ids, 1), 'skipped', v_skipped,
      'samples', '[]'::jsonb, 'csv', v_csv));
  end if;

  -- Lock in id order, then decide each row under the lock.
  foreach v_id in array v_ids loop
    if v_dry then
      select * into r from public.referrals where id = v_id;
    else
      select * into r from public.referrals where id = v_id for update;
    end if;
    if not found then
      v_skipped := v_skipped || jsonb_build_array(jsonb_build_object('id', v_id, 'reason', 'No longer exists', 'label', v_id::text));
      continue;
    end if;
    v_skip := public.batch_skip_reason(r, v_action, v_outcome, v_send_sms, v_before_final, v_messaging);
    if v_skip is not null then
      v_skipped := v_skipped || jsonb_build_array(jsonb_build_object('id', v_id, 'reason', v_skip, 'label', r.reference_number));
      continue;
    end if;
    v_targets := v_targets || v_id;

    if v_dry then
      if v_action = 'send_coax' and v_messaging and jsonb_array_length(v_samples) < 3 then
        v_sample_key := public.cadence_template_key(r.id, r.current_step);
        select public.render_sms_body(t.body, public.sms_merge_values(r.id)) into v_label from public.sms_templates t where t.key = v_sample_key;
        v_samples := v_samples || jsonb_build_array(jsonb_build_object('id', r.id, 'label', r.patient_first_name, 'body', v_label, 'templateKey', v_sample_key));
      end if;
      continue;
    end if;

    if v_action = 'send_coax' then
      if r.current_step = 0 and v_messaging then
        -- Coax #1 is queued here. The step moves on when Coax reports the text sent, not before.
        perform public.queue_cadence_sms(r.id, 0);
      elsif r.current_step = 0 then
        -- Texting is off: the person sent Coax #1 themselves, so the step is recorded and moves on. Nothing is queued.
        perform public.apply_contact_log(r.id, 0, 'sms', 'coax_sent', now(), null, null, false);
      else
        perform public.apply_contact_log(r.id, r.current_step, 'call', 'lm_coax_sent', now(), null, null, true);
      end if;
    elsif v_action = 'log_outcome' then
      perform public.apply_contact_log(r.id, r.current_step, v_channel, v_outcome::public.contact_outcome, now(), nullif(v_notes, ''), null,
        coalesce(v_send_sms, true));
    elsif v_action = 'to_call_us' then
      perform public.apply_status_change(r.id, 'to_call_us', null, null, null, false, false);
    elsif v_action = 'close_unsuccessful' then
      perform public.apply_status_change(r.id, 'unsuccessful', nullif(v_reason, ''), null, null, false, v_notify);
    end if;
  end loop;

  if not v_dry and coalesce(array_length(v_targets, 1), 0) > 0 then
    if v_action = 'assign_owner' then
      update public.referrals set assigned_to = v_staff where id = any (v_targets);
      perform public.write_audit_many('update', 'referral', v_targets, 'Owner changed in batch');
    end if;
    perform public.write_audit('update', 'referral', null, 'Batch: ' || case v_action
      when 'send_coax' then case when v_messaging then 'Coax text sent' else 'Coax marked as sent' end when 'log_outcome' then 'Contact logged' when 'assign_owner' then 'Owner changed'
      when 'to_call_us' then 'Marked to call us' else 'Closed as unsuccessful' end
      || ', ' || coalesce(array_length(v_targets, 1), 0) || ' done, ' || jsonb_array_length(v_skipped) || ' skipped');
  end if;

  return jsonb_build_object('done', coalesce(array_length(v_targets, 1), 0), 'matched', array_length(v_ids, 1),
    'skipped', v_skipped, 'samples', v_samples);
end;
$$;

revoke all on function public.batch_skip_reason(public.referrals, text, text, boolean, boolean, boolean) from public, anon, authenticated;
