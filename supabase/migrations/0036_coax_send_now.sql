-- 0036_coax_send_now.sql
-- Staff sends that wait for Coax (Edge Function sms-send-now). Both functions run as the caller and check their permissions.
-- They never call Coax. The Edge Function then claims the text and sends it through the one shared send path.
--
--   api.sms_due_plan(selection)     the due Coax texts in a selection: eligible rows (with their step) and skipped rows with the
--                                   reason. Reads only. It uses the batch rules (public.batch_skip_reason), so nothing new is decided here.
--   api.sms_queue_due(referral)     queues the referral's due text. It re-checks the batch rules under the row lock and returns the
--                                   text id and the step. Refuses with the same plain reason the plan shows.

create or replace function api.sms_due_plan(p_selection jsonb)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_ids uuid[];
  v_id uuid;
  r public.referrals;
  v_skip text;
  v_eligible jsonb := '[]'::jsonb;
  v_skipped jsonb := '[]'::jsonb;
begin
  perform public.require_permission('referral.batch');
  perform public.require_permission('sms.send');
  perform public.require_messaging();

  v_ids := public.batch_selection_ids(p_selection);
  if coalesce(array_length(v_ids, 1), 0) = 0 then
    raise exception 'Select at least one referral first.' using errcode = '22023';
  end if;

  foreach v_id in array v_ids loop
    select * into r from public.referrals where id = v_id;
    if not found then
      v_skipped := v_skipped || jsonb_build_array(jsonb_build_object('id', v_id, 'reason', 'No longer exists', 'label', v_id::text));
      continue;
    end if;
    v_skip := public.batch_skip_reason(r, 'send_coax', null, null, false, true);
    if v_skip is not null then
      v_skipped := v_skipped || jsonb_build_array(jsonb_build_object('id', r.id, 'reason', v_skip, 'label', r.reference_number));
      continue;
    end if;
    v_eligible := v_eligible || jsonb_build_array(jsonb_build_object('id', r.id, 'label', r.reference_number, 'step', r.current_step));
  end loop;

  return jsonb_build_object('matched', array_length(v_ids, 1), 'eligible', v_eligible, 'skipped', v_skipped);
end;
$$;

create or replace function api.sms_queue_due(p_referral uuid)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  r public.referrals;
  v_skip text;
  v_sms uuid;
begin
  perform public.require_permission('referral.batch');
  perform public.require_permission('sms.send');
  perform public.require_messaging();

  select * into r from public.referrals where id = p_referral for update;
  if not found then
    raise exception 'That referral could not be found.' using errcode = 'P0002';
  end if;
  v_skip := public.batch_skip_reason(r, 'send_coax', null, null, false, true);
  if v_skip is not null then
    raise exception '%', v_skip using errcode = '22023';
  end if;
  v_sms := public.queue_cadence_sms(r.id, r.current_step);
  if v_sms is null then
    raise exception 'No text could be queued for this step. Check the mobile number and the text template.' using errcode = '22023';
  end if;
  return jsonb_build_object('smsMessageId', v_sms, 'step', r.current_step);
end;
$$;

revoke all on function api.sms_due_plan(jsonb), api.sms_queue_due(uuid) from public, anon;
grant execute on function api.sms_due_plan(jsonb), api.sms_queue_due(uuid) to authenticated;
