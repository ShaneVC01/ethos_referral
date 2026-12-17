-- 0020_dashboard_metrics.sql
-- api.dashboard_metrics: every number on the Dashboard, calculated here over the whole data set. The browser receives only
-- aggregates (counts, rates, small ranked lists capped at 50), never referral, contact or patient rows.
--
-- Query: { preset: month | last_month | quarter | fy | last_12 | custom, from, to (custom only, YYYY-MM-DD), clinicId }
-- All days are the clinic calendar (Australia/Brisbane). The clinic filter is the referral's preferred clinic.
--
-- Definitions
--   Received     referrals whose received day is in the period.
--   Booked       received referrals whose status is booked. Booking rate = booked / received.
--   Lost         received referrals declined, unsuccessful or do not contact. Resolved rate = booked / (booked + lost): recent
--                periods still hold open referrals, so this is the fairer measure of how well the program converts.
--   Contacted    received referrals with at least one logged contact. Within 24 hours = first contact within 24 hours of receipt.
--   Compared to  the same stretch of the previous period (previous month, quarter, financial year or 12 months; for custom dates
--                the same number of days straight before). A period still running is compared up to the same day.
--   Open now     status new, contacting or to call us, today, whatever the period. Overdue = next action day is before today.
--   Edge         referrer_history, loaded from the Referrer Master: referrals Edge recorded, and how many started treatment.
--   Referrers    named lists show professionals only. Other sources and patient referrers appear only as totals, so a manager
--                with dashboard access never sees a patient's name here.
-- Imported tracker dates have a day, not a time, so first contact times for imported referrals are approximate.

create or replace function api.dashboard_metrics(p_query jsonb default '{}'::jsonb)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_q jsonb := coalesce(p_query, '{}'::jsonb);
  v_preset text := coalesce(nullif(v_q ->> 'preset', ''), 'quarter');
  v_clinic uuid := public.try_uuid(nullif(v_q ->> 'clinicId', ''));
  v_clinic_name text;
  v_today date := (now() at time zone 'Australia/Brisbane')::date;
  v_from date;
  v_to date;
  v_eff_to date;
  v_shift interval;
  v_pfrom date;
  v_pto date;
  v_len integer;
  v_a date;
  v_b date;
  v_zero constant jsonb := '{"received":0,"booked":0,"lost":0,"open":0,"toCallUs":0,"doNotContact":0,"contacted":0,"within24h":0,"medianHours":null,"medianDaysToBook":null}';
  v_out jsonb;
begin
  perform public.require_permission('dashboard.view');
  if v_preset not in ('month', 'last_month', 'quarter', 'fy', 'last_12', 'custom') then
    raise exception 'That period is not valid.' using errcode = '22023';
  end if;
  if nullif(v_q ->> 'clinicId', '') is not null then
    select c.name into v_clinic_name from public.clinics c where c.id = v_clinic;
    if v_clinic is null or v_clinic_name is null then
      raise exception 'That clinic is not valid.' using errcode = '22023';
    end if;
  end if;

  if v_preset = 'month' then
    v_from := date_trunc('month', v_today::timestamp)::date;
    v_to := (v_from + interval '1 month - 1 day')::date;
    v_shift := interval '1 month';
  elsif v_preset = 'last_month' then
    v_from := (date_trunc('month', v_today::timestamp) - interval '1 month')::date;
    v_to := (v_from + interval '1 month - 1 day')::date;
    v_shift := interval '1 month';
  elsif v_preset = 'quarter' then
    v_from := date_trunc('quarter', v_today::timestamp)::date;
    v_to := (v_from + interval '3 months - 1 day')::date;
    v_shift := interval '3 months';
  elsif v_preset = 'fy' then
    v_from := case when extract(month from v_today) >= 7 then make_date(extract(year from v_today)::int, 7, 1)
                   else make_date(extract(year from v_today)::int - 1, 7, 1) end;
    v_to := (v_from + interval '1 year - 1 day')::date;
    v_shift := interval '1 year';
  elsif v_preset = 'last_12' then
    v_from := (date_trunc('month', v_today::timestamp) - interval '11 months')::date;
    v_to := (date_trunc('month', v_today::timestamp) + interval '1 month - 1 day')::date;
    v_shift := interval '12 months';
  else
    v_a := coalesce(public.try_date(left(coalesce(v_q ->> 'from', ''), 10)), v_today);
    v_b := coalesce(public.try_date(left(coalesce(v_q ->> 'to', ''), 10)), v_today);
    v_from := least(v_a, v_b);  -- reversed dates are swapped
    v_to := greatest(v_a, v_b);
  end if;

  -- A period still running is measured to today, and compared with the same days of the previous period.
  v_eff_to := least(v_to, v_today);
  if v_preset = 'custom' then
    v_len := greatest(1, v_eff_to - v_from + 1);
    v_pto := v_from - 1;
    v_pfrom := v_from - v_len;
  else
    v_pfrom := (v_from - v_shift)::date;
    v_pto := (v_eff_to - v_shift)::date;
  end if;

  with
  r as materialized (
    select f.id, (f.received_at at time zone 'Australia/Brisbane')::date as day, f.received_at, f.status, f.current_step,
           f.closed_reason, coalesce(f.booked_at, f.closed_at) as booked_ts, f.next_action_at, f.referrer_id, f.source,
           f.preferred_clinic_id, f.preferred_orthodontist_id
    from public.referrals f
    where v_clinic is null or f.preferred_clinic_id = v_clinic
  ),
  fc as materialized (
    select ca.referral_id, min(ca.at) as first_at
    from public.contact_attempts ca join r on r.id = ca.referral_id
    group by ca.referral_id
  ),
  pr as materialized (
    select r.*, case when r.day between v_from and v_to then 'cur' else 'prev' end as per, f.first_at,
           (r.status = 'booked') as is_booked,
           (r.status in ('declined', 'unsuccessful', 'do_not_contact')) as is_lost,
           (r.status in ('new', 'contacting', 'to_call_us')) as is_open
    from r left join fc f on f.referral_id = r.id
    where r.day between v_from and v_to or r.day between v_pfrom and v_pto
  ),
  kpi as (
    select p.per,
      jsonb_build_object(
        'received', count(*), 'booked', count(*) filter (where p.is_booked), 'lost', count(*) filter (where p.is_lost),
        'open', count(*) filter (where p.is_open), 'toCallUs', count(*) filter (where p.status = 'to_call_us'),
        'doNotContact', count(*) filter (where p.status = 'do_not_contact'),
        'contacted', count(*) filter (where p.first_at is not null),
        'within24h', count(*) filter (where p.first_at is not null and p.first_at <= p.received_at + interval '24 hours'),
        'medianHours', round((percentile_cont(0.5) within group (order by greatest(0, extract(epoch from p.first_at - p.received_at) / 3600))
                              filter (where p.first_at is not null))::numeric, 1),
        'medianDaysToBook', round((percentile_cont(0.5) within group (order by (public.brisbane_day(p.booked_ts) - p.day))
                                   filter (where p.is_booked and p.booked_ts is not null))::numeric, 1)) as j
    from pr p group by p.per
  ),
  months as (
    select (date_trunc('month', v_eff_to::timestamp) - make_interval(months => g.i))::date as m from generate_series(23, 0, -1) as g(i)
  ),
  trend as (
    select mo.m, count(r.id) as received, count(r.id) filter (where r.status = 'booked') as booked,
           count(r.id) filter (where r.status in ('declined', 'unsuccessful', 'do_not_contact')) as lost
    from months mo
    left join r on date_trunc('month', r.day::timestamp)::date = mo.m
    where mo.m >= (date_trunc('month', v_eff_to::timestamp) - interval '11 months')::date
    group by mo.m
  ),
  edge as (
    select mo.m, count(h.id) as referrals, count(h.id) filter (where h.booked) as started
    from months mo
    left join public.referrer_history h on date_trunc('month', h.received_on::timestamp)::date = mo.m
                                       and (v_clinic is null or h.clinic_id = v_clinic)
    group by mo.m
  ),
  cur as (select * from pr where per = 'cur'),
  contact_mix as (
    select ca.outcome::text as k, count(*) as c
    from public.contact_attempts ca join r on r.id = ca.referral_id
    where (ca.at at time zone 'Australia/Brisbane')::date between v_from and v_eff_to
    group by ca.outcome
  ),
  lag as (
    select case when d <= 0 then 'Same day' when d <= 2 then '1 to 2 days' when d <= 7 then '3 to 7 days'
                when d <= 14 then '8 to 14 days' when d <= 30 then '15 to 30 days' else 'Over 30 days' end as label,
           case when d <= 0 then 1 when d <= 2 then 2 when d <= 7 then 3 when d <= 14 then 4 when d <= 30 then 5 else 6 end as ord
    from (select public.brisbane_day(c.booked_ts) - c.day as d from cur c where c.is_booked and c.booked_ts is not null) x
  ),
  fc_buckets as (
    select case when first_at is null then 'No contact yet'
                when first_at < received_at + interval '24 hours' then 'Under 24 hours'
                when first_at < received_at + interval '48 hours' then '24 to 48 hours'
                when first_at < received_at + interval '72 hours' then '48 to 72 hours'
                else 'Over 72 hours' end as label,
           case when first_at is null then 5 when first_at < received_at + interval '24 hours' then 1
                when first_at < received_at + interval '48 hours' then 2 when first_at < received_at + interval '72 hours' then 3 else 4 end as ord
    from cur
  ),
  open_now as (select r.* from r where r.status in ('new', 'contacting', 'to_call_us')),
  ageing as (
    select case when v_today - day <= 7 then '0 to 7 days' when v_today - day <= 14 then '8 to 14 days'
                when v_today - day <= 30 then '15 to 30 days' when v_today - day <= 90 then '31 to 90 days' else 'Over 90 days' end as label,
           case when v_today - day <= 7 then 1 when v_today - day <= 14 then 2 when v_today - day <= 30 then 3
                when v_today - day <= 90 then 4 else 5 end as ord
    from open_now
  ),
  overdue as (
    select least(o.current_step, 3) as step, count(*) as c, min(o.next_action_at) as oldest
    from open_now o
    where o.next_action_at is not null and public.brisbane_day(o.next_action_at) < v_today
    group by least(o.current_step, 3)
  ),
  wk as (select (date_trunc('week', v_today::timestamp)::date - 7 * g.i) as ws from generate_series(7, 0, -1) as g(i)),
  wc as (
    select ca.staff_id, date_trunc('week', (ca.at at time zone 'Australia/Brisbane')::timestamp)::date as ws, count(*) as c
    from public.contact_attempts ca join r on r.id = ca.referral_id
    where ca.staff_id is not null and (ca.at at time zone 'Australia/Brisbane')::date >= (select min(wk.ws) from wk)
    group by 1, 2
  ),
  wstaff as (select wc.staff_id, sum(wc.c) as total from wc group by wc.staff_id),
  wrows as (
    select s.staff_id, st.initials, s.total,
           (select jsonb_agg(coalesce(x.c, 0) order by wk.ws) from wk left join wc x on x.ws = wk.ws and x.staff_id = s.staff_id) as weeks
    from wstaff s join public.staff st on st.id = s.staff_id
    order by s.total desc, st.initials limit 50
  ),
  sms as (
    select m.status::text as status, m.error
    from public.sms_messages m left join r on r.id = m.referral_id
    where m.direction = 'outbound' and (m.created_at at time zone 'Australia/Brisbane')::date between v_from and v_eff_to
      and (v_clinic is null or r.id is not null)
  ),
  rr as materialized (
    select c.*, f.type as ref_type, f.segment as ref_segment, f.practice_id, f.id as ref_id,
           btrim(f.first_name || ' ' || f.last_name) as ref_name, f.total_referrals, f.total_started,
           case when c.referrer_id is null then 'Typed name, not linked'
                when f.type = 'Other source' then 'Other source'
                when f.type = 'Patient referrer' then 'Patient referrer'
                else 'Professional' end as kind
    from cur c left join public.referrers f on f.id = c.referrer_id
  ),
  top_ref as (
    select x.ref_id, x.ref_name, x.ref_type, x.ref_segment, pc.name as practice, count(*) as received,
           count(*) filter (where x.is_booked) as booked, x.total_referrals, x.total_started
    from rr x left join public.practices pc on pc.id = x.practice_id
    where x.kind = 'Professional'
    group by x.ref_id, x.ref_name, x.ref_type, x.ref_segment, pc.name, x.total_referrals, x.total_started
    order by count(*) desc, count(*) filter (where x.is_booked) desc, x.ref_name limit 15
  ),
  top_prac as (
    select pc.name, pc.segment, count(*) as received, count(*) filter (where x.is_booked) as booked, count(distinct x.ref_id) as referrers
    from rr x join public.practices pc on pc.id = x.practice_id
    where x.kind = 'Professional'
    group by pc.id, pc.name, pc.segment
    order by count(*) desc, pc.name limit 10
  ),
  ref_stats as (
    select count(distinct x.ref_id) filter (where x.kind = 'Professional') as active_referrers,
           count(distinct x.ref_id) filter (where x.kind = 'Professional' and
             not exists (select 1 from r r2 where r2.referrer_id = x.ref_id and r2.day < v_from)
             and not exists (select 1 from public.referrer_history h where h.referrer_id = x.ref_id and h.received_on < v_from)) as new_referrers,
           count(*) filter (where x.kind = 'Professional') as professional_received,
           count(*) filter (where x.referrer_id is not null) as linked_received
    from rr x
  ),
  at_risk as (
    select f.id, btrim(f.first_name || ' ' || f.last_name) as name, pc.name as practice, f.total_referrals, f.last_referral_on
    from public.referrers f left join public.practices pc on pc.id = f.practice_id
    where f.active and f.segment = 'Lapsing' and f.type not in ('Other source', 'Patient referrer')
      and (v_clinic is null or f.primary_clinic_id = v_clinic)
    order by f.total_referrals desc, f.last_name limit 10
  )
  select jsonb_build_object(
    'asOf', v_today,
    'range', jsonb_build_object('from', v_from, 'to', v_to),
    'previousRange', jsonb_build_object('from', v_pfrom, 'to', v_pto),
    'clinicId', v_clinic, 'clinicName', v_clinic_name,
    'totalReferrals', (select count(*) from public.referrals),
    'current', coalesce((select j from kpi where per = 'cur'), v_zero),
    'previous', coalesce((select j from kpi where per = 'prev'), v_zero),
    'trend', (select coalesce(jsonb_agg(jsonb_build_object('month', to_char(t.m, 'YYYY-MM'), 'received', t.received, 'booked', t.booked, 'lost', t.lost) order by t.m), '[]') from trend t),
    'edge', (select coalesce(jsonb_agg(jsonb_build_object('month', to_char(e.m, 'YYYY-MM'), 'referrals', e.referrals, 'started', e.started) order by e.m), '[]') from edge e),
    'statusMix', (select coalesce(jsonb_agg(jsonb_build_object('key', s.status, 'count', s.c) order by s.c desc), '[]')
                  from (select status::text as status, count(*) as c from cur group by status) s),
    'closedReasons', (select coalesce(jsonb_agg(jsonb_build_object('key', s.k, 'count', s.c) order by s.c desc), '[]')
                      from (select closed_reason::text as k, count(*) as c from cur where closed_reason is not null and closed_reason <> 'booked' group by closed_reason) s),
    'contactOutcomes', (select coalesce(jsonb_agg(jsonb_build_object('key', m.k, 'count', m.c) order by m.c desc), '[]') from contact_mix m),
    'bookingLag', (select coalesce(jsonb_agg(jsonb_build_object('label', l.label, 'count', l.c) order by l.ord), '[]')
                   from (select label, ord, count(*) as c from lag group by label, ord) l),
    'firstContact', (select coalesce(jsonb_agg(jsonb_build_object('label', b.label, 'count', b.c) order by b.ord), '[]')
                     from (select label, ord, count(*) as c from fc_buckets group by label, ord) b),
    'open', jsonb_build_object(
      'total', (select count(*) from open_now),
      'overdue', (select coalesce(sum(o.c), 0) from overdue o),
      'ageing', (select coalesce(jsonb_agg(jsonb_build_object('label', a.label, 'count', a.c) order by a.ord), '[]')
                 from (select label, ord, count(*) as c from ageing group by label, ord) a)),
    'overdueBySteps', (select coalesce(jsonb_agg(jsonb_build_object('step', o.step, 'count', o.c, 'oldestDueAt', o.oldest) order by o.step), '[]') from overdue o),
    'byClinic', (select coalesce(jsonb_agg(jsonb_build_object('key', s.k, 'label', s.label, 'received', s.received, 'booked', s.booked) order by s.received desc, s.label), '[]')
                 from (select x.preferred_clinic_id::text as k, coalesce(cl.name, 'Not set') as label, count(*) as received, count(*) filter (where x.is_booked) as booked
                       from cur x left join public.clinics cl on cl.id = x.preferred_clinic_id
                       group by x.preferred_clinic_id, cl.name order by count(*) desc, cl.name limit 50) s),
    'byOrtho', (select coalesce(jsonb_agg(jsonb_build_object('key', s.k, 'label', s.label, 'received', s.received, 'booked', s.booked) order by s.received desc, s.label), '[]')
                from (select x.preferred_orthodontist_id::text as k, coalesce(o.full_name, 'Not set') as label, count(*) as received, count(*) filter (where x.is_booked) as booked
                      from cur x left join public.orthodontists o on o.id = x.preferred_orthodontist_id
                      group by x.preferred_orthodontist_id, o.full_name order by count(*) desc, o.full_name limit 50) s),
    'bySource', (select coalesce(jsonb_agg(jsonb_build_object('key', s.k, 'label', s.k, 'received', s.received, 'booked', s.booked) order by s.received desc, s.k), '[]')
                 from (select x.source::text as k, count(*) as received, count(*) filter (where x.is_booked) as booked from cur x group by x.source) s),
    'workload', jsonb_build_object(
      'weekStarts', (select jsonb_agg(to_char(wk.ws, 'YYYY-MM-DD') order by wk.ws) from wk),
      'rows', (select coalesce(jsonb_agg(jsonb_build_object('staffId', w.staff_id, 'label', w.initials, 'weeks', w.weeks, 'total', w.total) order by w.total desc, w.initials), '[]') from wrows w),
      'rowsTotal', (select count(*) from wstaff),
      'contactsTotal', (select coalesce(sum(total), 0) from wstaff)),
    'sms', jsonb_build_object(
      'sent', (select count(*) from sms),
      'delivered', (select count(*) from sms where status = 'delivered'),
      'failed', (select count(*) from sms where status = 'failed'),
      'pending', (select count(*) from sms where status in ('queued', 'sent')),
      'reasons', (select coalesce(jsonb_agg(jsonb_build_object('label', s.label, 'count', s.c) order by s.c desc), '[]')
                  from (select coalesce(nullif(btrim(error), ''), 'No reason given') as label, count(*) as c from sms where status = 'failed'
                        group by 1 order by 2 desc limit 10) s)),
    'referrers', jsonb_build_object(
      'kinds', (select coalesce(jsonb_agg(jsonb_build_object('label', s.kind, 'received', s.received, 'booked', s.booked) order by s.received desc), '[]')
                from (select kind, count(*) as received, count(*) filter (where is_booked) as booked from rr group by kind) s),
      'segments', (select coalesce(jsonb_agg(jsonb_build_object('label', s.label, 'received', s.received, 'booked', s.booked) order by s.received desc, s.label), '[]')
                   from (select coalesce(nullif(ref_segment, ''), 'Not set') as label, count(*) as received, count(*) filter (where is_booked) as booked
                         from rr where kind = 'Professional' group by 1) s),
      'types', (select coalesce(jsonb_agg(jsonb_build_object('label', s.label, 'received', s.received, 'booked', s.booked) order by s.received desc, s.label), '[]')
                from (select coalesce(nullif(ref_type, ''), 'Not set') as label, count(*) as received, count(*) filter (where is_booked) as booked
                      from rr where kind = 'Professional' group by 1 order by 2 desc, 1 limit 12) s),
      'top', (select coalesce(jsonb_agg(jsonb_build_object('id', t.ref_id, 'name', t.ref_name, 'type', t.ref_type, 'segment', t.ref_segment, 'practice', t.practice,
                                         'received', t.received, 'booked', t.booked, 'lifetimeReferrals', t.total_referrals, 'lifetimeStarted', t.total_started)
                                         order by t.received desc, t.booked desc, t.ref_name), '[]') from top_ref t),
      'practices', (select coalesce(jsonb_agg(jsonb_build_object('name', p.name, 'segment', p.segment, 'received', p.received, 'booked', p.booked, 'referrers', p.referrers)
                                              order by p.received desc, p.name), '[]') from top_prac p),
      'stats', (select jsonb_build_object('active', s.active_referrers, 'new', s.new_referrers, 'professionalReceived', s.professional_received,
                                          'linkedReceived', s.linked_received,
                                          'top10Received', (select coalesce(sum(t.received), 0) from (select received from top_ref limit 10) t)) from ref_stats s),
      'atRisk', (select coalesce(jsonb_agg(jsonb_build_object('id', a.id, 'name', a.name, 'practice', a.practice, 'lifetimeReferrals', a.total_referrals,
                                           'lastReferralOn', a.last_referral_on) order by a.total_referrals desc, a.name), '[]') from at_risk a))
  ) into v_out;

  return v_out;
end;
$$;
revoke all on function api.dashboard_metrics(jsonb) from public, anon;
grant execute on function api.dashboard_metrics(jsonb) to authenticated;
