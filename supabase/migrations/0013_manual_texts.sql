-- 0013_manual_texts.sql
-- Moving a referral on by hand while texting is off.
--
-- Coax is not connected yet, but staff must still be able to move referrals through every stage and test the whole
-- process without a text going out. The switch (app_settings.messaging_enabled, see 0011) therefore only decides
-- whether a text is SENT. It never blocks a status or step moving on.
--
--   Switch off:  "Send Coax" (single or batch) records that the person sent the text themselves and moves the step on.
--                Nothing is queued. A call logged with "send the text" logs the call and queues nothing.
--   Switch on:   the same actions queue a real text. Coax #1 moves the step on when Coax reports it sent.
--
-- When the Coax integration is built it only has to turn the switch on and report sends: no screen or rule changes.
--
-- Changes here:
--   * api.settings_get also returns messagingEnabled, so the screens can say what a button will really do.
--   * api.batch_run: send_coax no longer refuses while texting is off. With the switch off it needs contact.log (it only
--     records a contact), with the switch on it still needs sms.send. No samples are shown, because no text is sent.
--   * public.batch_skip_reason: the template and "already queued" checks apply only when a text would go.

create or replace function api.settings_get()
returns jsonb
language plpgsql
stable
security invoker
set search_path = ''
as $$
begin
  if not public.authorize('lookups.view') then
    raise exception 'You do not have permission to do that.' using errcode = '42501';
  end if;
  return (
    select jsonb_build_object(
      'id', 'default',
      'cadence', jsonb_build_object(
        'steps', coalesce((
          select jsonb_agg(jsonb_build_object('step', cs.step, 'label', cs.label, 'offsetAmount', cs.offset_amount,
                                              'offsetUnit', cs.offset_unit, 'templateKey', cs.template_key) order by cs.step)
          from public.cadence_steps cs), '[]'::jsonb),
        'closeUnsuccessfulAfterFinal', a.close_unsuccessful_after_final,
        'notifyReferrerOnUnsuccessful', a.notify_referrer_on_unsuccessful),
      'idleLockMinutes', a.idle_lock_minutes,
      'clinicTimezone', a.clinic_timezone,
      'demoClockEnabled', a.demo_clock_enabled,
      'messagingEnabled', a.messaging_enabled,
      'queueCutoverDate', a.queue_cutover_date,
      'noticeTemplates', coalesce((
        select jsonb_agg(jsonb_build_object('kind', n.kind, 'name', n.name, 'subject', n.subject, 'body', n.body) order by n.kind)
        from public.notice_templates n), '[]'::jsonb))
    from public.app_settings a
    where a.id = 'default');
end;
$$;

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
revoke all on function api.batch_run(jsonb) from public, anon;
grant execute on function api.batch_run(jsonb) to authenticated;
revoke all on function api.settings_get() from public, anon;
grant execute on function api.settings_get() to authenticated;
