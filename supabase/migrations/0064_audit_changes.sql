-- 0064_audit_changes.sql
-- The audit trail says what changed, from what to what.
--   Owner: "Owner changed from A to B" for each referral (it used to say "Owner changed in batch").
--   Preferred clinic, preferred orthodontist and referrer: "... changed from A to B".
--   Contact logged: names the step and says when the progress moved (for example 1st call to 2nd call) or the status changed.
--   Status changes already read "Status changed from X to Y" and are unchanged.

create or replace function public.step_label(p_step integer)
returns text
language sql
immutable
set search_path = ''
as $$
  select case p_step when 0 then 'SMS' when 1 then '1st call' when 2 then '2nd call' when 3 then '3rd call' else 'Finished' end
$$;

-- Writes one "Owner changed from A to B" entry for each referral. Call it before the owner is updated.
-- The current owner is the assigned person, else the person who logged the latest contact.
create or replace function public.write_owner_audit(p_ids uuid[], p_new uuid)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_actor uuid;
  v_actor_name text;
  v_new_name text := coalesce((select name from public.profiles where id = p_new), 'no owner');
begin
  select p.id, p.name into v_actor, v_actor_name from public.profiles p where p.auth_user_id = (select auth.uid());

  insert into public.audit_log (actor_id, actor_name, action, entity_type, entity_id, summary)
  select v_actor, coalesce(v_actor_name, 'System'), 'update', 'referral', r.id::text,
         'Owner changed from ' || coalesce(
           (select p.name from public.profiles p
            where p.id = coalesce(r.assigned_to, (select ca.staff_id from public.contact_attempts ca where ca.referral_id = r.id order by ca.at desc limit 1))),
           'no owner') || ' to ' || v_new_name
  from public.referrals r
  where r.id = any (p_ids);
end;
$$;

revoke all on function public.step_label(integer), public.write_owner_audit(uuid[], uuid) from public, anon, authenticated;

create or replace function public.apply_contact_log(
  p_referral uuid,
  p_step integer,
  p_channel public.contact_channel,
  p_outcome public.contact_outcome,
  p_at timestamptz,
  p_notes text,
  p_sms uuid,
  p_send_sms boolean
)
returns public.contact_attempts
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  r public.referrals;
  v_att public.contact_attempts;
  v_settings public.app_settings;
  v_prev_step integer;
  v_prev_status public.referral_status;
begin
  select * into r from public.referrals where id = p_referral for update;
  if not found then
    raise exception 'That referral could not be found.' using errcode = 'P0002';
  end if;
  if r.closed_reason is not null or public.status_is_closed(r.status) then
    raise exception 'This referral is closed. Reopen it before logging a contact.' using errcode = '22023';
  end if;

  v_prev_step := r.current_step;
  v_prev_status := r.status;

  insert into public.contact_attempts (referral_id, step, channel, outcome, staff_id, at, notes, sms_message_id)
  values (p_referral, p_step, p_channel, p_outcome, public.current_staff_id(), coalesce(p_at, now()), nullif(btrim(p_notes), ''), p_sms)
  returning * into v_att;

  if r.status = 'new' then
    r.status := 'contacting';
  end if;
  -- A call or text for this step or a later one completes it and any missed steps before it. An earlier step is only
  -- recorded: it is an update to a contact already logged, or an extra text, so the cadence does not move.
  if p_step >= r.current_step and r.current_step < 4 then
    r.current_step := p_step + 1;
    -- Day 1, Day 14 and final calls that left a message also send that step's text, unless the person skipped it.
    if p_step >= 1 and p_outcome in ('lm_coax_sent', 'coax_sent') and coalesce(p_send_sms, true) then
      perform public.queue_cadence_sms(r.id, p_step);
    end if;
    select * into v_settings from public.app_settings where id = 'default';
    if p_step = 3 and p_outcome in ('lm_coax_sent', 'coax_sent', 'emailed') and v_settings.close_unsuccessful_after_final then
      r.status := 'unsuccessful';
      r.closed_reason := 'unsuccessful';
      r.closed_at := now();
      if v_settings.notify_referrer_on_unsuccessful and r.referrer_id is not null then
        perform public.create_notice(r.referrer_id, r.id, 'unsuccessful_contact', null, null);
      end if;
    end if;
  end if;

  update public.referrals set
    status = r.status, current_step = r.current_step, closed_reason = r.closed_reason, closed_at = r.closed_at,
    next_action_at = public.next_action_for(r.status, r.closed_reason, r.current_step, r.received_at)
  where id = r.id;

  perform public.write_audit('contact_logged', 'contact_attempt', v_att.id::text,
    'Contact logged: ' || p_outcome::text || ' (' || p_channel::text || ', ' || public.step_label(p_step) || ')'
    || case when r.current_step is distinct from v_prev_step
            then '. Progress moved from ' || public.step_label(v_prev_step) || ' to ' || public.step_label(r.current_step) else '' end
    || case when r.status is distinct from v_prev_status
            then '. Status changed from ' || v_prev_status::text || ' to ' || r.status::text else '' end);
  return v_att;
end;
$$;

create or replace function api.referral_update_details(p_id uuid, p_patch jsonb)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  r public.referrals;
  v_patch jsonb := coalesce(p_patch, '{}'::jsonb);
  v_flags jsonb;
  v_first text;
  v_last text;
  v_dob date;
  v_phone text;
  v_email text;
  v_clinic uuid;
  v_ortho uuid;
  v_referrer text;
  v_contact text;
  v_address text;
  v_comments text;
  v_labels text[] := '{}';
  v_flag_keys constant text[] := array['existingPatient', 'sibling', 'hcf', 'languageSupport', 'femaleOrthoRequested'];
  v_flag_names constant text[] := array['Existing patient', 'Sibling', 'HCF, do not call', 'Language support', 'Female orthodontist requested'];
  v_new_flag boolean;
  v_cur_flag boolean;
  v_new_flags boolean[];
  i integer;
begin
  perform public.require_permission('referral.edit');
  if jsonb_typeof(v_patch) <> 'object' then
    raise exception 'Send the fields to change as an object.' using errcode = '22023';
  end if;
  select * into r from public.referrals where id = p_id for update;
  if not found then
    raise exception 'That referral could not be found.' using errcode = 'P0002';
  end if;

  v_first := case when v_patch ? 'patientFirstName' then btrim(coalesce(v_patch ->> 'patientFirstName', '')) else r.patient_first_name end;
  v_last := case when v_patch ? 'patientLastName' then btrim(coalesce(v_patch ->> 'patientLastName', '')) else r.patient_last_name end;
  if v_patch ? 'patientFirstName' and v_first = '' then raise exception 'Enter the first name.' using errcode = '22023'; end if;
  if v_patch ? 'patientLastName' and v_last = '' then raise exception 'Enter the last name.' using errcode = '22023'; end if;

  v_dob := r.dob;
  if v_patch ? 'dob' then
    v_dob := public.try_date(nullif(btrim(v_patch ->> 'dob'), ''));
    if nullif(btrim(v_patch ->> 'dob'), '') is not null and v_dob is null then
      raise exception 'Enter the date of birth as DD/MM/YYYY.' using errcode = '22023';
    end if;
    if v_dob > public.brisbane_day(now()) then
      raise exception 'The date of birth cannot be in the future.' using errcode = '22023';
    end if;
  end if;

  v_phone := r.phone;
  if v_patch ? 'phone' then
    v_phone := nullif(btrim(v_patch ->> 'phone'), '');
    if v_phone is not null and not public.is_au_phone(v_phone) then
      raise exception 'Enter a valid Australian phone number, for example 0412 345 678.' using errcode = '22023';
    end if;
    v_phone := public.digits_only(v_phone);
  end if;

  v_email := case when v_patch ? 'email' then nullif(btrim(v_patch ->> 'email'), '') else r.email end;
  if v_patch ? 'email' and v_email is not null and not public.is_email(v_email) then
    raise exception 'Enter an email address like name@example.com.' using errcode = '22023';
  end if;

  v_clinic := r.preferred_clinic_id;
  if v_patch ? 'preferredClinicId' then
    v_clinic := public.try_uuid(nullif(btrim(v_patch ->> 'preferredClinicId'), ''));
    if nullif(btrim(v_patch ->> 'preferredClinicId'), '') is not null
       and not exists (select 1 from public.clinics where id = v_clinic) then
      raise exception 'Choose a clinic from the list.' using errcode = '22023';
    end if;
  end if;
  v_ortho := r.preferred_orthodontist_id;
  if v_patch ? 'preferredOrthodontistId' then
    v_ortho := public.try_uuid(nullif(btrim(v_patch ->> 'preferredOrthodontistId'), ''));
    if nullif(btrim(v_patch ->> 'preferredOrthodontistId'), '') is not null
       and not exists (select 1 from public.orthodontists where id = v_ortho) then
      raise exception 'Choose an orthodontist from the list.' using errcode = '22023';
    end if;
  end if;
  v_referrer := r.referrer_id;
  if v_patch ? 'referrerId' then
    v_referrer := nullif(btrim(v_patch ->> 'referrerId'), '');
    if v_referrer is not null and not exists (select 1 from public.referrers where id = v_referrer) then
      raise exception 'That referrer is not in the Referrer Master. Search for them again.' using errcode = '22023';
    end if;
  end if;
  v_contact := case when v_patch ? 'contactPerson' then nullif(btrim(v_patch ->> 'contactPerson'), '') else r.contact_person end;
  v_address := case when v_patch ? 'address' then nullif(btrim(v_patch ->> 'address'), '') else r.address end;
  v_comments := case when v_patch ? 'comments' then nullif(btrim(v_patch ->> 'comments'), '') else r.comments end;

  -- Which fields changed, in the order the screen shows them.
  if v_first is distinct from r.patient_first_name then v_labels := array_append(v_labels, 'First name'); end if;
  if v_last is distinct from r.patient_last_name then v_labels := array_append(v_labels, 'Last name'); end if;
  if v_dob is distinct from r.dob then v_labels := array_append(v_labels, 'Date of birth'); end if;
  if v_phone is distinct from r.phone then v_labels := array_append(v_labels, 'Phone'); end if;
  if v_contact is distinct from r.contact_person then v_labels := array_append(v_labels, 'Contact person'); end if;
  if v_email is distinct from r.email then v_labels := array_append(v_labels, 'Email'); end if;
  if v_address is distinct from r.address then v_labels := array_append(v_labels, 'Address'); end if;
  if v_clinic is distinct from r.preferred_clinic_id then
    v_labels := array_append(v_labels, 'Preferred clinic changed from '
      || coalesce((select name from public.clinics where id = r.preferred_clinic_id), 'not set') || ' to '
      || coalesce((select name from public.clinics where id = v_clinic), 'not set'));
  end if;
  if v_ortho is distinct from r.preferred_orthodontist_id then
    v_labels := array_append(v_labels, 'Preferred orthodontist changed from '
      || coalesce((select full_name from public.orthodontists where id = r.preferred_orthodontist_id), 'not set') || ' to '
      || coalesce((select full_name from public.orthodontists where id = v_ortho), 'not set'));
  end if;
  if v_referrer is distinct from r.referrer_id then
    v_labels := array_append(v_labels, 'Referrer changed from '
      || coalesce((select nullif(btrim(first_name || ' ' || last_name), '') from public.referrers where id = r.referrer_id), nullif(btrim(r.referrer_text ->> 'name'), ''), 'not set') || ' to '
      || coalesce((select nullif(btrim(first_name || ' ' || last_name), '') from public.referrers where id = v_referrer), 'not set'));
  end if;
  if v_comments is distinct from r.comments then v_labels := array_append(v_labels, 'Comments'); end if;

  v_flags := case when jsonb_typeof(v_patch -> 'flags') = 'object' then v_patch -> 'flags' else '{}'::jsonb end;
  v_new_flags := array[r.flag_existing_patient, r.flag_sibling, r.flag_hcf, r.flag_language_support, r.flag_female_ortho_requested];
  for i in 1 .. array_length(v_flag_keys, 1) loop
    if v_flags ? v_flag_keys[i] and jsonb_typeof(v_flags -> v_flag_keys[i]) = 'boolean' then
      v_new_flag := (v_flags ->> v_flag_keys[i])::boolean;
      v_cur_flag := v_new_flags[i];
      if v_new_flag <> v_cur_flag then
        v_labels := array_append(v_labels, 'Flag: ' || v_flag_names[i]);
        v_new_flags[i] := v_new_flag;
      end if;
    end if;
  end loop;

  if cardinality(v_labels) = 0 then
    return public.referral_json(r);
  end if;

  update public.referrals set
    patient_first_name = v_first, patient_last_name = v_last, dob = v_dob, phone = v_phone, contact_person = v_contact,
    email = v_email, address = v_address, preferred_clinic_id = v_clinic, preferred_orthodontist_id = v_ortho,
    referrer_id = v_referrer, comments = v_comments,
    flag_existing_patient = v_new_flags[1], flag_sibling = v_new_flags[2], flag_hcf = v_new_flags[3],
    flag_language_support = v_new_flags[4], flag_female_ortho_requested = v_new_flags[5],
    -- A chosen clinic or orthodontist replaces "nearest" or "next available". A chosen referrer replaces the typed one.
    preferred_clinic_is_nearest = case when v_clinic is distinct from r.preferred_clinic_id then false else r.preferred_clinic_is_nearest end,
    preferred_orthodontist_is_next_available = case when v_ortho is distinct from r.preferred_orthodontist_id then false else r.preferred_orthodontist_is_next_available end,
    referrer_text = case when v_referrer is distinct from r.referrer_id and v_referrer is not null then null else r.referrer_text end,
    age_group = case when v_dob is distinct from r.dob and not r.age_group_overridden then public.derive_age_group(v_dob, r.received_at) else r.age_group end,
    dedupe_key = public.dedupe_key(v_first, v_last, v_phone, v_dob)
  where id = p_id
  returning * into r;

  perform public.write_audit('update', 'referral', p_id::text, 'Patient details updated: ' || array_to_string(v_labels, ', '));
  return public.referral_json(r);
end;
$$;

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
      -- One entry per referral, with who owned it before and who owns it now.
      perform public.write_owner_audit(v_targets, v_staff);
      update public.referrals set assigned_to = v_staff where id = any (v_targets);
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
