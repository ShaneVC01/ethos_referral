-- 0061_referral_summary_statuses.sql
-- api.referrals_summary returns statuses (referral counts per status under the other filters, ignoring the status
-- filter) for the status buttons on All referrals. It replaces the per step counts added in 0060.

create or replace function api.referrals_summary(p_query jsonb default '{}'::jsonb)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_args jsonb;
  v_as_of date := public.brisbane_day(coalesce(public.try_timestamptz(nullif(p_query ->> 'asOf', '')), now()));
  v_result jsonb;
  v_statuses jsonb;
begin
  perform public.require_permission('referral.view');
  v_args := public.referral_filter_args(p_query);

  execute format($q$
    select jsonb_build_object(
      'total', count(*),
      'active', count(*) filter (where r.closed_reason is null and not public.status_is_closed(r.status)),
      'booked', count(*) filter (where r.status = 'booked'),
      'toCall', count(*) filter (where r.status = 'to_call_us'),
      'overdue', count(*) filter (where r.closed_reason is null and not public.status_is_closed(r.status)
                                    and r.current_step < 4 and r.next_action_at is not null
                                    and public.brisbane_day(r.next_action_at) < $2),
      'dnc', count(*) filter (where r.status = 'do_not_contact'))
    from public.referrals r
    left join public.referrers rf on rf.id = r.referrer_id
    where %s
  $q$, public.referral_where())
  into v_result
  using v_args, v_as_of;

  -- Referrals per status for the status buttons. They ignore the status filter, so each button shows what it would give.
  execute format($q$
    select coalesce(jsonb_object_agg(g.status, g.n), '{}'::jsonb)
    from (
      select r.status::text as status, count(*) as n
      from public.referrals r
      left join public.referrers rf on rf.id = r.referrer_id
      where %s
      group by r.status
    ) g
  $q$, public.referral_where())
  into v_statuses
  using v_args - 'statuses';

  return v_result || jsonb_build_object('statuses', v_statuses);
end;
$$;
