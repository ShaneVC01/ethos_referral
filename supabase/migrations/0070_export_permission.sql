-- 0070_export_permission.sql
-- Exporting referrals to CSV is its own permission, referral.export, managed in Settings, Roles and permissions. Nobody gets it
-- by default except the Administrator role, which always holds every permission. It covers the Export CSV button on All referrals
-- (api.referrals_export_csv) and Export to CSV in the batch menu (api.batch_run action export_csv). Both used referral.view.

insert into public.permissions (key, label, category, description, requires, sort) values
  ('referral.export', 'Export referrals to CSV', 'Work queue and referrals',
   'The Export CSV button on All referrals and Export to CSV in the batch menu. Patient details leave the app in the file, so grant it sparingly.',
   array['referral.view'], 16)
on conflict (key) do nothing;
-- The permissions_grant_admin trigger gives the Administrator role the new permission.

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
  perform public.require_permission('referral.export');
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
    when 'export_csv' then 'referral.export'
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

-- Wording: texting through Coax is connected, and the app uses "action" and "Contact timelines".
update public.permissions set description = 'Send and resend texts through Coax.' where key = 'sms.send';
update public.permissions set description = 'Log calls and texts and move a referral to its next action.' where key = 'contact.log';
update public.permissions set label = 'Edit contact timelines', description = 'Settings, Contact timelines: follow up timing and close rules.' where key = 'cadence.edit';
