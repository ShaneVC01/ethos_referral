-- 0056_dashboard_year_overview.sql
-- The dashboard is now one year at a time. api.dashboard_metrics (and every figure it produced) is removed and replaced by
-- api.dashboard_overview, which counts on the server and returns aggregates only.
--
-- Query: { year } (2000 to the current year, default the current year). Days are the clinic calendar (Australia/Brisbane).
--   months         12 rows for the selected year: referrals received in that month and how many of those are now booked.
--                  previousReceived and previousBooked are the same month of the year before (12 full months, not year to date).
--                  Booked % = booked / received, worked out by the page (a month with nothing received has no percentage).
--   statusByMonth  the selected year's referrals by received month and current status. The page adds months up for the whole year.
--   byClinic, byOrtho  the selected year's referrals by preferred clinic and orthodontist, with how many are booked.
--   years          the years that can be chosen: the earliest year with a referral up to the current year.

drop function if exists api.dashboard_metrics(jsonb);

create or replace function api.dashboard_overview(p_query jsonb default '{}'::jsonb)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_q jsonb := coalesce(p_query, '{}'::jsonb);
  v_cur integer := extract(year from (now() at time zone 'Australia/Brisbane'))::integer;
  v_year integer;
  v_first integer;
  v_out jsonb;
begin
  perform public.require_permission('dashboard.view');

  begin
    v_year := coalesce(nullif(v_q ->> 'year', '')::integer, v_cur);
  exception when others then
    raise exception 'That year is not valid.' using errcode = '22023';
  end;
  if v_year < 2000 or v_year > v_cur then
    raise exception 'That year is not valid.' using errcode = '22023';
  end if;

  select coalesce(min(extract(year from (f.received_at at time zone 'Australia/Brisbane'))::integer), v_cur) into v_first
  from public.referrals f;

  with
  r as materialized (
    select extract(year from (f.received_at at time zone 'Australia/Brisbane'))::integer as y,
           extract(month from (f.received_at at time zone 'Australia/Brisbane'))::integer as m,
           f.status, (f.status = 'booked') as is_booked, f.preferred_clinic_id, f.preferred_orthodontist_id
    from public.referrals f
    where f.received_at >= make_timestamptz(v_year - 1, 1, 1, 0, 0, 0, 'Australia/Brisbane')
      and f.received_at < make_timestamptz(v_year + 1, 1, 1, 0, 0, 0, 'Australia/Brisbane')
  ),
  cur as (select * from r where y = v_year),
  prev as (select * from r where y = v_year - 1)
  select jsonb_build_object(
    'year', v_year,
    'previousYear', v_year - 1,
    'years', (select coalesce(jsonb_agg(g.y order by g.y desc), '[]'::jsonb) from generate_series(least(v_first, v_cur), v_cur) g(y)),
    'months', (select jsonb_agg(jsonb_build_object(
                  'month', g.m,
                  'received', (select count(*) from cur c where c.m = g.m),
                  'booked', (select count(*) from cur c where c.m = g.m and c.is_booked),
                  'previousReceived', (select count(*) from prev p where p.m = g.m),
                  'previousBooked', (select count(*) from prev p where p.m = g.m and p.is_booked)) order by g.m)
               from generate_series(1, 12) g(m)),
    'statusByMonth', (select coalesce(jsonb_agg(jsonb_build_object('month', s.m, 'status', s.status, 'count', s.c) order by s.m, s.status), '[]'::jsonb)
                      from (select c.m, c.status::text as status, count(*) as c from cur c group by c.m, c.status) s),
    'byClinic', (select coalesce(jsonb_agg(jsonb_build_object('key', s.k, 'label', s.label, 'received', s.received, 'booked', s.booked) order by s.received desc, s.label), '[]'::jsonb)
                 from (select x.preferred_clinic_id::text as k, coalesce(cl.name, 'Not set') as label, count(*) as received, count(*) filter (where x.is_booked) as booked
                       from cur x left join public.clinics cl on cl.id = x.preferred_clinic_id
                       group by x.preferred_clinic_id, cl.name order by count(*) desc, cl.name limit 50) s),
    'byOrtho', (select coalesce(jsonb_agg(jsonb_build_object('key', s.k, 'label', s.label, 'received', s.received, 'booked', s.booked) order by s.received desc, s.label), '[]'::jsonb)
                from (select x.preferred_orthodontist_id::text as k, coalesce(o.full_name, 'Not set') as label, count(*) as received, count(*) filter (where x.is_booked) as booked
                      from cur x left join public.orthodontists o on o.id = x.preferred_orthodontist_id
                      group by x.preferred_orthodontist_id, o.full_name order by count(*) desc, o.full_name limit 50) s)
  ) into v_out;
  return v_out;
end;
$$;
revoke all on function api.dashboard_overview(jsonb) from public, anon;
grant execute on function api.dashboard_overview(jsonb) to authenticated;
