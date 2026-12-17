-- 0017_link_referrers_faster.sql
-- api.referrals_link_referrers (from 0016) worked out the name rule once per referral, and a tracker repeats the same few
-- hundred referrer names thousands of times. Timed on 4,300 typed names against 1,400 referrers it took about 6 seconds,
-- too close to the per request time limit. Two causes, both fixed:
--   * the name rule ran once per referral: it now runs once per distinct typed name and once per referrer;
--   * the update joined referrals to the matches by name and the planner chose a nested loop (5 million comparisons):
--     the matches are now one name to referrer lookup and the update reads it, so there is no join to misplan.
-- The result and the rules are the same as 0016: see its header. Only the function body changes.

create or replace function api.referrals_link_referrers()
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_typed integer;
  v_ambiguous integer;
  v_linked integer;
  v_remaining integer;
  v_names jsonb;
  v_map jsonb;
begin
  perform public.require_permission('import.run');

  select count(*)::integer into v_typed from public.referrals r
  where r.referrer_id is null and jsonb_typeof(r.referrer_text) = 'object' and btrim(coalesce(r.referrer_text ->> 'name', '')) <> '';

  -- A typed name that fits exactly one referrer links every referral that holds it. A name that fits more than one is left.
  with names as materialized (
    select distinct r.referrer_text ->> 'name' as name
    from public.referrals r
    where r.referrer_id is null and jsonb_typeof(r.referrer_text) = 'object'
  ), keyed as materialized (
    select n.name, public.referrer_text_key(n.name) as k from names n
  ), rk as materialized (
    select f.id, public.normalise_name(f.last_name) || '|' || public.normalise_name(f.first_name) as k from public.referrers f
  ), hit as (
    select kd.name, min(rk.id) as referrer_id, count(*) as fits
    from keyed kd join rk on rk.k = kd.k
    where kd.k is not null
    group by kd.name
  )
  select coalesce(jsonb_object_agg(h.name, h.referrer_id), '{}'::jsonb) into v_map from hit h where h.fits = 1;

  update public.referrals r
  set referrer_id = v_map ->> (r.referrer_text ->> 'name'), referrer_text = null
  where r.referrer_id is null and jsonb_typeof(r.referrer_text) = 'object' and v_map ? (r.referrer_text ->> 'name');
  get diagnostics v_linked = row_count;

  -- Names that fit more than one referrer were not linked, so they are still typed: count the referrals holding them.
  with names as materialized (
    select r.referrer_text ->> 'name' as name, count(*) as referrals
    from public.referrals r
    where r.referrer_id is null and jsonb_typeof(r.referrer_text) = 'object'
    group by 1
  ), keyed as materialized (
    select n.name, n.referrals, public.referrer_text_key(n.name) as k from names n
  ), rk as materialized (
    select f.id, public.normalise_name(f.last_name) || '|' || public.normalise_name(f.first_name) as k from public.referrers f
  ), shared as materialized (
    select rk.k from rk group by rk.k having count(*) > 1
  )
  select coalesce(sum(kd.referrals), 0)::integer into v_ambiguous
  from keyed kd join shared on shared.k = kd.k
  where kd.k is not null;

  select count(*)::integer into v_remaining from public.referrals r
  where r.referrer_id is null and jsonb_typeof(r.referrer_text) = 'object' and btrim(coalesce(r.referrer_text ->> 'name', '')) <> '';

  select coalesce(jsonb_agg(jsonb_build_object('name', n.name, 'referrals', n.referrals) order by n.referrals desc, n.name), '[]'::jsonb) into v_names
  from (
    select btrim(r.referrer_text ->> 'name') as name, count(*)::integer as referrals
    from public.referrals r
    where r.referrer_id is null and jsonb_typeof(r.referrer_text) = 'object' and btrim(coalesce(r.referrer_text ->> 'name', '')) <> ''
    group by 1 order by 2 desc, 1 limit 50
  ) n;

  if v_linked > 0 then
    perform public.write_audit('update', 'referral', null,
      'Linked ' || v_linked || ' referrals to referrers from the names typed on them, ' || v_remaining || ' still typed');
  end if;

  return jsonb_build_object('typed', v_typed, 'linked', v_linked, 'ambiguous', v_ambiguous, 'remaining', v_remaining, 'names', v_names);
end;
$$;
revoke all on function api.referrals_link_referrers() from public, anon;
grant execute on function api.referrals_link_referrers() to authenticated;
