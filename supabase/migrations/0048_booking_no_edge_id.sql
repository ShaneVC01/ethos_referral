-- Booking no longer needs an Edge patient ID. The booking date is the day the booking was made: it defaults to today and
-- can be set earlier (another channel), but not before the referral was received. The audit entry
-- keeps its own time (when the status changed) and notes a different booking date.

create or replace function public.apply_status_change(
  p_referral uuid,
  p_status public.referral_status,
  p_reason text,
  p_edge text,
  p_booked_at timestamptz,
  p_return boolean,
  p_notify boolean
)
returns public.referrals
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  r public.referrals;
  v_prev public.referral_status;
  v_reason text := btrim(coalesce(p_reason, ''));
  v_reopening boolean;
  v_now timestamptz := now();
begin
  select * into r from public.referrals where id = p_referral for update;
  if not found then
    raise exception 'That referral could not be found.' using errcode = 'P0002';
  end if;
  v_prev := r.status;
  -- Reopening a closed referral needs a reason. It goes on the audit trail and shows in the timeline.
  v_reopening := (r.closed_reason is not null or public.status_is_closed(v_prev))
                 and not public.status_is_closed(p_status) and not coalesce(p_return, false);
  if v_reopening and v_reason = '' then
    raise exception 'Add a reason for reopening this referral.' using errcode = '22023';
  end if;

  if p_status = 'booked' then
    -- The Edge patient ID is optional now. A booking date is the day the booking was made: today unless the caller
    -- says otherwise, and never before the referral was received (the app also stops a future date).
    if p_booked_at is not null then
      if public.brisbane_day(p_booked_at) < public.brisbane_day(r.received_at) then
        raise exception 'The booking date cannot be before the referral was received.' using errcode = '22023';
      end if;
    end if;
    if btrim(coalesce(p_edge, '')) <> '' then
      r.edge_patient_id := btrim(p_edge);
    end if;
    r.booked_at := coalesce(p_booked_at, v_now);
    r.status := 'booked';
    r.closed_reason := 'booked';
    r.closed_at := v_now;
  elsif p_status in ('do_not_contact', 'declined') then
    if v_reason = '' then
      raise exception 'Add a reason before closing this referral.' using errcode = '22023';
    end if;
    r.status := p_status;
    r.closed_reason := p_status::text::public.closed_reason;
    r.closed_at := v_now;
  elsif p_status = 'unsuccessful' then
    r.status := 'unsuccessful';
    r.closed_reason := 'unsuccessful';
    r.closed_at := v_now;
  else
    r.status := p_status;
    r.closed_reason := null;
    r.closed_at := null;
  end if;

  if coalesce(p_return, false) then
    if v_reason = '' then
      raise exception 'Add a reason before returning this referral to the referrer.' using errcode = '22023';
    end if;
    r.closed_reason := 'returned';
    r.ref_returned_at := v_now;
    r.closed_at := coalesce(r.closed_at, v_now);
  end if;

  update public.referrals set
    status = r.status, closed_reason = r.closed_reason, closed_at = r.closed_at, edge_patient_id = r.edge_patient_id,
    booked_at = r.booked_at, ref_returned_at = r.ref_returned_at,
    next_action_at = public.next_action_for(r.status, r.closed_reason, r.current_step, r.received_at)
  where id = r.id
  returning * into r;

  if r.referrer_id is not null then
    if coalesce(p_return, false) then
      perform public.create_notice(r.referrer_id, r.id, 'referral_returned', null, v_reason);
    elsif coalesce(p_notify, false) and p_status in ('declined', 'do_not_contact') then
      perform public.create_notice(r.referrer_id, r.id, 'referral_returned', null, v_reason);
    elsif coalesce(p_notify, false) and p_status = 'unsuccessful' then
      perform public.create_notice(r.referrer_id, r.id, 'unsuccessful_contact', null, nullif(v_reason, ''));
    end if;
  end if;

  perform public.write_audit('status_change', 'referral', r.id::text,
    case when v_reopening then 'Reopened from ' || v_prev::text || ': ' || v_reason
         else 'Status changed from ' || v_prev::text || ' to ' || r.status::text
              || case when v_reason <> '' then ': ' || v_reason else '' end
              || case when r.status = 'booked' and public.brisbane_day(r.booked_at) <> public.brisbane_day(v_now)
                      then ', booking made on ' || to_char(public.brisbane_day(r.booked_at), 'DD/MM/YYYY') else '' end end);
  return r;
end;
$$;
