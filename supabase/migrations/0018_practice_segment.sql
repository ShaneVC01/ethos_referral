-- 0018_practice_segment.sql
-- The Practices tab of the Referrer Master carries a segment for each practice (Active, Lapsing, Lapsed, No referral recorded
-- in Edge), the same idea as the segment already held on each referrer. It is stored and shown, and a reload of the master
-- brings it up to date (Edge is the system of record). People do not edit it in the app, so practice_update is unchanged.

alter table public.practices add column segment text not null default '';

create or replace function public.practice_json(p public.practices)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object(
    'id', p.id, 'name', p.name, 'address', p.address, 'suburb', p.suburb, 'state', p.state,
    'postcode', p.postcode, 'phone', p.phone, 'email', p.email, 'segment', p.segment)
$$;

-- api.master_load_practices (from 0016) again, now taking and keeping the segment.
-- Row: { name, segment, suburb, state, postcode, phone, email, address }
create or replace function api.master_load_practices(p_rows jsonb)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_added integer;
  v_updated integer;
begin
  perform public.require_permission('import.run');
  if p_rows is null or jsonb_typeof(p_rows) <> 'array' then
    raise exception 'Send the practices as a list.' using errcode = '22023';
  end if;
  if jsonb_array_length(p_rows) > 500 then
    raise exception 'Send at most 500 rows at a time.' using errcode = '22023';
  end if;

  with src as (
    select distinct on (lower(btrim(x.name)), coalesce(nullif(btrim(x.postcode), ''), ''))
      left(btrim(x.name), 200) as name,
      nullif(left(btrim(coalesce(x.suburb, '')), 100), '') as suburb,
      nullif(left(btrim(coalesce(x.state, '')), 20), '') as state,
      left(btrim(coalesce(x.segment, '')), 100) as segment,
      nullif(left(btrim(coalesce(x.postcode, '')), 10), '') as postcode,
      nullif(public.digits_only(x.phone), '') as phone,
      nullif(left(btrim(coalesce(x.email, '')), 200), '') as email,
      nullif(left(btrim(coalesce(x.address, '')), 300), '') as address
    from jsonb_to_recordset(p_rows) as x(name text, segment text, suburb text, state text, postcode text, phone text, email text, address text)
    where btrim(coalesce(x.name, '')) <> ''
    order by lower(btrim(x.name)), coalesce(nullif(btrim(x.postcode), ''), '')
  ), up as (
    insert into public.practices as p (name, segment, suburb, state, postcode, phone, email, address)
    select s.name, s.segment, s.suburb, s.state, s.postcode, s.phone, s.email, s.address from src s
    on conflict (lower(name), (coalesce(postcode, ''))) do update set
      segment = coalesce(nullif(excluded.segment, ''), p.segment),
      suburb = coalesce(p.suburb, excluded.suburb),
      state = coalesce(p.state, excluded.state),
      phone = coalesce(p.phone, excluded.phone),
      email = coalesce(p.email, excluded.email),
      address = coalesce(p.address, excluded.address)
    returning (xmax = 0) as inserted
  )
  select count(*) filter (where inserted)::integer, count(*) filter (where not inserted)::integer into v_added, v_updated from up;

  return jsonb_build_object('received', jsonb_array_length(p_rows), 'added', v_added, 'updated', v_updated);
end;
$$;
revoke all on function api.master_load_practices(jsonb) from public, anon;
grant execute on function api.master_load_practices(jsonb) to authenticated;
