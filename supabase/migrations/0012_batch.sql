-- 0012_batch.sql
-- Batch actions (Phase 3b). One function, api.batch_run, applies one action to a selection of up to 500 referrals.
--
--   * Permission: referral.batch first, then the permission the single action needs (sms.send, contact.log,
--     referral.edit or referral.view), so a batch is never a way round a single action's rule.
--   * Selection: explicit ids, the work queue as the screen shows it (resolved by api.queue_page itself, so the
--     filters are never copied) or the referral list filters (referral_filter_args and referral_where). Duplicates
--     are removed. More than 500 referrals is refused, never silently cut.
--   * Rules: every row goes through the same cores as the single action (apply_contact_log, apply_status_change), so
--     the confirmed final step rule holds: a no contact outcome at step 3 closes the referral as unsuccessful, and
--     reaching the patient does not.
--   * Rows are locked in id order, then their skip reason is checked again under the lock.
--   * Times come from the server, never from the browser.
--   * Audit: one plain language entry per referral changed where the single action writes one, plus one summary
--     entry for the batch. Never old or new values, and the free text close reason is capped at 200 characters.
--   * While texting is off (app_settings.messaging_enabled) send_coax refuses once, plainly. Logging a call still
--     works: its text is simply not queued (public.queue_cadence_sms writes nothing), so the mobile number rules
--     only apply when a text would really go.
--
-- This migration also moves the CSV row builder out of api.referrals_export_csv into public.referrals_csv, so the
-- export button and the batch export share one formatter (and one csv_cell formula safety).

-- ---------------------------------------------------------------------------
-- The one CSV builder: rows chosen by a where fragment (reading only $1) in a given order, as text.
-- ---------------------------------------------------------------------------
create or replace function public.referrals_csv(p_where text, p_order text, p_args jsonb, p_as_of date)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_csv text;
begin
  execute format($q$
    select concat_ws(E'\r\n',
      'Reference,Received,First name,Last name,Date of birth,Age group,Phone,Clinic,Orthodontist,Source,Status,Cadence step,Next action due,Assigned to,Edge patient ID,Booked on',
      string_agg(concat_ws(',',
        public.csv_cell(r.reference_number),
        public.csv_cell(to_char(public.brisbane_day(r.received_at), 'DD/MM/YYYY')),
        public.csv_cell(r.patient_first_name),
        public.csv_cell(r.patient_last_name),
        public.csv_cell(to_char(r.dob, 'DD/MM/YYYY')),
        public.csv_cell(r.age_group::text),
        public.csv_cell(public.digits_only(r.phone)),
        public.csv_cell(c.name),
        public.csv_cell(o.full_name),
        public.csv_cell(case r.source
          when 'ethos_online' then 'Ethos website' when 'email' then 'Email' when 'phone' then 'Phone'
          when 'handwritten_scan' then 'Handwritten scan' when 'practice_template' then 'Practice template'
          when 'mediref' then 'Mediref' when 'wetransfer' then 'WeTransfer' when 'sendinc' then 'Sendinc'
          when 'kiteworks' then 'Kiteworks' when 'patient_referral' then 'Patient referral' else 'Other' end),
        public.csv_cell(case r.status
          when 'new' then 'New' when 'contacting' then 'Contacting' when 'to_call_us' then 'To call us'
          when 'booked' then 'Booked' when 'do_not_contact' then 'Do not contact' when 'unsuccessful' then 'Unsuccessful'
          else 'Declined' end),
        r.current_step::text,
        public.csv_cell(case
          when r.next_action_at is null or r.closed_reason is not null or public.status_is_closed(r.status) or r.current_step >= 4 then ''
          else cs.label || case when public.brisbane_day(r.next_action_at) < $2 then ' overdue, was due ' else ' due ' end
               || to_char(public.brisbane_day(r.next_action_at), 'Dy FMDD Mon') end),
        public.csv_cell(s.name),
        public.csv_cell(r.edge_patient_id),
        public.csv_cell(to_char(public.brisbane_day(r.booked_at), 'DD/MM/YYYY'))
      ), E'\r\n' order by %s, r.id))
    from public.referrals r
    left join public.referrers rf on rf.id = r.referrer_id
    left join public.clinics c on c.id = r.preferred_clinic_id
    left join public.orthodontists o on o.id = r.preferred_orthodontist_id
    left join public.staff s on s.id = r.assigned_to
    left join public.cadence_steps cs on cs.step = r.current_step
    where %s
  $q$, p_order, p_where)
  into v_csv
  using p_args, p_as_of;
  return v_csv;
end;
$$;

-- The list export now uses the shared builder. Same permission, same limits, same output.
create or replace function api.referrals_export_csv(p_query jsonb default '{}'::jsonb)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_args jsonb;
  v_order text;
  v_as_of date := public.brisbane_day(coalesce(public.try_timestamptz(nullif(p_query ->> 'asOf', '')), now()));
  v_count bigint;
begin
  perform public.require_permission('referral.view');
  v_args := public.referral_filter_args(p_query);
  v_order := public.referral_order(p_query);

  execute format('select count(*) from public.referrals r left join public.referrers rf on rf.id = r.referrer_id where %s', public.referral_where())
  into v_count using v_args;
  if v_count > 20000 then
    raise exception 'That is % rows. Narrow the filters to export 20,000 or fewer.', v_count using errcode = '22023';
  end if;

  return public.referrals_csv(public.referral_where(), v_order, v_args, v_as_of);
end;
$$;

-- ---------------------------------------------------------------------------
-- Audit for many records in one statement (same actor lookup as write_audit)
-- ---------------------------------------------------------------------------
create or replace function public.write_audit_many(p_action public.audit_action, p_entity_type text, p_ids uuid[], p_summary text)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_staff uuid;
  v_name text;
begin
  select s.id, s.name into v_staff, v_name
  from public.profiles p
  join public.staff s on s.id = p.staff_id
  where p.id = (select auth.uid());

  insert into public.audit_log (actor_id, actor_name, action, entity_type, entity_id, summary)
  select v_staff, coalesce(v_name, 'System'), p_action, p_entity_type, x::text, p_summary from unnest(p_ids) x;
end;
$$;

-- ---------------------------------------------------------------------------
-- Selection: referral ids, sorted (the lock order), no duplicates, never more than 500.
--   { kind: 'ids', ids: [uuid] }
--   { kind: 'queue', query: <the api.queue_page query> }
--   { kind: 'referrals', query: <the api.referrals_list filters> }
-- ---------------------------------------------------------------------------
create or replace function public.batch_selection_ids(p_selection jsonb)
returns uuid[]
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_kind text;
  v_ids uuid[];
  v_page jsonb;
  v_args jsonb;
  v_query jsonb;
begin
  if jsonb_typeof(p_selection) is distinct from 'object' then
    raise exception 'Choose which referrals to change.' using errcode = '22023';
  end if;
  v_kind := p_selection ->> 'kind';
  v_query := coalesce(p_selection -> 'query', '{}'::jsonb);

  if v_kind = 'ids' then
    if jsonb_typeof(p_selection -> 'ids') is distinct from 'array' then
      raise exception 'Choose which referrals to change.' using errcode = '22023';
    end if;
    if jsonb_array_length(p_selection -> 'ids') > 5000 then
      raise exception 'Select 500 referrals or fewer for one batch. Narrow the filters first.' using errcode = '22023';
    end if;
    select coalesce(array_agg(u order by u), '{}') into v_ids
    from (select distinct public.try_uuid(x) as u from jsonb_array_elements_text(p_selection -> 'ids') x) t
    where u is not null;
  elsif v_kind = 'queue' then
    if jsonb_typeof(v_query) is distinct from 'object' then
      raise exception 'Choose which referrals to change.' using errcode = '22023';
    end if;
    -- The queue function is the one place the queue filters live. A referral can sit on two rows (for example urgent
    -- and due), so rows are collapsed to referrals. Replies with no referral are skipped.
    v_page := api.queue_page(v_query || '{"offset":0,"limit":1000}'::jsonb);
    if (v_page ->> 'total')::integer > jsonb_array_length(v_page -> 'items') then
      raise exception 'Select 500 referrals or fewer for one batch. Narrow the filters first.' using errcode = '22023';
    end if;
    select coalesce(array_agg(u order by u), '{}') into v_ids
    from (select distinct public.try_uuid(x -> 'referral' ->> 'id') as u from jsonb_array_elements(v_page -> 'items') x) t
    where u is not null;
  elsif v_kind = 'referrals' then
    if jsonb_typeof(v_query) is distinct from 'object' then
      raise exception 'Choose which referrals to change.' using errcode = '22023';
    end if;
    v_args := public.referral_filter_args(v_query);
    execute format($q$
      select coalesce(array_agg(t.id order by t.id), '{}')
      from (select r.id from public.referrals r left join public.referrers rf on rf.id = r.referrer_id where %s order by r.id limit 501) t
    $q$, public.referral_where())
    into v_ids using v_args;
  else
    raise exception 'Choose which referrals to change.' using errcode = '22023';
  end if;

  if coalesce(array_length(v_ids, 1), 0) > 500 then
    raise exception 'Select 500 referrals or fewer for one batch. Narrow the filters first.' using errcode = '22023';
  end if;
  return v_ids;
end;
$$;

-- ---------------------------------------------------------------------------
-- The plain language reason a referral is skipped, or null when the action applies. Same rules as the single actions.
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
    if p_action = 'send_coax' then
      if not exists (select 1 from public.sms_templates t where t.key = public.cadence_template_key(r.id, r.current_step)) then
        return 'No text template for this step';
      end if;
      if r.current_step = 0 and exists (
        select 1 from public.sms_messages m join public.sms_templates t on t.key = m.template_key
        where m.referral_id = r.id and m.direction = 'outbound' and t.step = 0 and m.status in ('queued', 'sent', 'delivered')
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

-- ---------------------------------------------------------------------------
-- api.batch_run
-- Request: { selection, params: { action, ... }, dryRun }
--   actions: send_coax | log_outcome { outcome, notes, sendSms } | assign_owner { staffId } | to_call_us
--            | close_unsuccessful { notifyReferrer, reason, beforeFinal } | export_csv
-- Result: { done, matched, skipped: [{ id, reason, label }], samples: [{ id, label, body, templateKey }], csv? }
-- A dry run returns the same counts, skipped rows and samples and writes nothing.
-- ---------------------------------------------------------------------------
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
  v_perm := case v_action
    when 'send_coax' then 'sms.send'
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

  if v_action = 'send_coax' then
    perform public.require_messaging();
  elsif v_action = 'log_outcome' then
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
      if v_action = 'send_coax' and jsonb_array_length(v_samples) < 3 then
        v_sample_key := public.cadence_template_key(r.id, r.current_step);
        select public.render_sms_body(t.body, public.sms_merge_values(r.id)) into v_label from public.sms_templates t where t.key = v_sample_key;
        v_samples := v_samples || jsonb_build_array(jsonb_build_object('id', r.id, 'label', r.patient_first_name, 'body', v_label, 'templateKey', v_sample_key));
      end if;
      continue;
    end if;

    if v_action = 'send_coax' then
      if r.current_step = 0 then
        -- Coax #1 is queued here. The step moves on when Coax reports the text sent (Phase 3c), not before.
        perform public.queue_cadence_sms(r.id, 0);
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
      when 'send_coax' then 'Coax text sent' when 'log_outcome' then 'Contact logged' when 'assign_owner' then 'Owner changed'
      when 'to_call_us' then 'Marked to call us' else 'Closed as unsuccessful' end
      || ', ' || coalesce(array_length(v_targets, 1), 0) || ' done, ' || jsonb_array_length(v_skipped) || ' skipped');
  end if;

  return jsonb_build_object('done', coalesce(array_length(v_targets, 1), 0), 'matched', array_length(v_ids, 1),
    'skipped', v_skipped, 'samples', v_samples);
end;
$$;

-- ---------------------------------------------------------------------------
-- Grants
-- ---------------------------------------------------------------------------
revoke all on function public.referrals_csv(text, text, jsonb, date), public.write_audit_many(public.audit_action, text, uuid[], text),
  public.batch_selection_ids(jsonb),
  public.batch_skip_reason(public.referrals, text, text, boolean, boolean, boolean) from public, anon, authenticated;
revoke all on function api.batch_run(jsonb) from public, anon;
grant execute on function api.batch_run(jsonb) to authenticated;
