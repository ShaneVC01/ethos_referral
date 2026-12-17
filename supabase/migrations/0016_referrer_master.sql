-- 0016_referrer_master.sql
-- Loading the Referrer Master into the database from the Import screen, and linking referrals to their referrers.
-- Depends on 0007 (referrers, practices, referrer_history, normalise_name) and 0015 (the import permission and audit habit).
--
-- The browser reads the workbook and sends rows in small calls. Every call is an upsert, so a call can be sent again and the
-- whole file can be loaded again later (a newer export) without duplicates. Order: practices, referrers, history, finish.
--
-- What a reload does to a referrer already in the app (matched on Referrer ID):
--   * segment, type, the referral counts and the last referral date follow the master (Edge is the system of record);
--   * names, title, phone, email, address, practice and the primary clinic and orthodontist fill blanks only, so details a
--     person corrected in the app are not overwritten;
--   * a referrer switched off in the app stays off. The master can switch one off but never back on.
-- Patient names are never held: history keeps only the Edge patient reference.

-- ---------------------------------------------------------------------------
-- Natural keys, so a reload updates instead of duplicating
-- ---------------------------------------------------------------------------
create unique index practices_name_postcode_norm on practices (lower(name), (coalesce(postcode, '')));
create unique index referrer_history_natural on referrer_history (referrer_id, received_on, (coalesce(edge_patient_ref, '')));

-- ---------------------------------------------------------------------------
-- "Ahn, Steve OHT" to "ahn|steve" (last name, first word of the first name), or null when there is no comma.
-- The same rule as parseReferrerText in src/import/referrer-match.ts.
-- ---------------------------------------------------------------------------
create or replace function public.referrer_text_key(p_name text)
returns text
language sql
stable
set search_path = ''
as $$
  with t as (
    select btrim(regexp_replace(
      regexp_replace(coalesce(p_name, ''), '\m(oht|ohts|dds|bds|dr|dentist|ortho|orthodontist|mr|mrs|ms)\M\.?', ' ', 'gi'),
      '\s+', ' ', 'g')) as v
  )
  select case when position(',' in t.v) = 0 then null
    else nullif(public.normalise_name(left(t.v, position(',' in t.v) - 1)), '')
         || '|' || nullif(split_part(public.normalise_name(substr(t.v, position(',' in t.v) + 1)), ' ', 1), '')
  end
  from t
$$;
revoke all on function public.referrer_text_key(text) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- api.master_load_practices: up to 500 practices. Matched on name and postcode. Blanks are filled, nothing is overwritten.
-- Row: { name, suburb, state, postcode, phone, email, address }
-- ---------------------------------------------------------------------------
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
      nullif(left(btrim(coalesce(x.postcode, '')), 10), '') as postcode,
      nullif(public.digits_only(x.phone), '') as phone,
      nullif(left(btrim(coalesce(x.email, '')), 200), '') as email,
      nullif(left(btrim(coalesce(x.address, '')), 300), '') as address
    from jsonb_to_recordset(p_rows) as x(name text, suburb text, state text, postcode text, phone text, email text, address text)
    where btrim(coalesce(x.name, '')) <> ''
    order by lower(btrim(x.name)), coalesce(nullif(btrim(x.postcode), ''), '')
  ), up as (
    insert into public.practices as p (name, suburb, state, postcode, phone, email, address)
    select s.name, s.suburb, s.state, s.postcode, s.phone, s.email, s.address from src s
    on conflict (lower(name), (coalesce(postcode, ''))) do update set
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

-- ---------------------------------------------------------------------------
-- api.master_load_referrers: up to 500 referrers, matched on Referrer ID (R plus digits). A row with another kind of id is
-- ignored. The practice is found by name and postcode (load practices first). An unknown clinic or orthodontist becomes empty.
-- Row: { id, segment, type, practiceName, practicePostcode, title, firstName, lastName, phone, email, address,
--        primaryClinicId, primaryOrthodontistId, fyReferrals, totalReferrals, totalStarted, lastReferralAt, active }
-- ---------------------------------------------------------------------------
create or replace function api.master_load_referrers(p_rows jsonb)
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
    raise exception 'Send the referrers as a list.' using errcode = '22023';
  end if;
  if jsonb_array_length(p_rows) > 500 then
    raise exception 'Send at most 500 rows at a time.' using errcode = '22023';
  end if;

  with src as (
    select distinct on (x.id)
      x.id,
      left(btrim(coalesce(x.segment, '')), 100) as segment,
      left(btrim(coalesce(x.type, '')), 100) as type,
      p.id as practice_id,
      nullif(left(btrim(coalesce(x.title, '')), 50), '') as title,
      left(btrim(coalesce(x."firstName", '')), 100) as first_name,
      left(btrim(coalesce(x."lastName", '')), 100) as last_name,
      nullif(public.digits_only(x.phone), '') as phone,
      nullif(left(btrim(coalesce(x.email, '')), 200), '') as email,
      nullif(left(btrim(coalesce(x.address, '')), 300), '') as address,
      c.id as clinic_id,
      o.id as ortho_id,
      greatest(0, coalesce(x."fyReferrals", 0)) as fy_referrals,
      greatest(0, coalesce(x."totalReferrals", 0)) as total_referrals,
      greatest(0, coalesce(x."totalStarted", 0)) as total_started,
      public.try_date(left(coalesce(x."lastReferralAt", ''), 10)) as last_referral_on,
      coalesce(x.active, true) as active
    from jsonb_to_recordset(p_rows) as x(
      id text, segment text, type text, "practiceName" text, "practicePostcode" text, title text, "firstName" text, "lastName" text,
      phone text, email text, address text, "primaryClinicId" text, "primaryOrthodontistId" text,
      "fyReferrals" integer, "totalReferrals" integer, "totalStarted" integer, "lastReferralAt" text, active boolean)
    left join public.practices p
      on btrim(coalesce(x."practiceName", '')) <> ''
     and lower(p.name) = lower(btrim(x."practiceName"))
     and coalesce(p.postcode, '') = coalesce(nullif(btrim(x."practicePostcode"), ''), '')
    left join public.clinics c on c.id = public.try_uuid(x."primaryClinicId")
    left join public.orthodontists o on o.id = public.try_uuid(x."primaryOrthodontistId")
    where x.id ~ '^R[0-9]{1,12}$'
    order by x.id
  ), up as (
    insert into public.referrers as r (id, segment, type, practice_id, title, first_name, last_name, phone, email, address,
                                       primary_clinic_id, primary_orthodontist_id, fy_referrals, total_referrals, total_started,
                                       last_referral_on, active)
    select s.id, s.segment, s.type, s.practice_id, s.title, s.first_name, s.last_name, s.phone, s.email, s.address,
           s.clinic_id, s.ortho_id, s.fy_referrals, s.total_referrals, s.total_started, s.last_referral_on, s.active
    from src s
    on conflict (id) do update set
      segment = excluded.segment,
      type = excluded.type,
      fy_referrals = excluded.fy_referrals,
      total_referrals = excluded.total_referrals,
      total_started = excluded.total_started,
      last_referral_on = coalesce(excluded.last_referral_on, r.last_referral_on),
      first_name = coalesce(nullif(r.first_name, ''), excluded.first_name),
      last_name = coalesce(nullif(r.last_name, ''), excluded.last_name),
      title = coalesce(r.title, excluded.title),
      practice_id = coalesce(r.practice_id, excluded.practice_id),
      phone = coalesce(r.phone, excluded.phone),
      email = coalesce(r.email, excluded.email),
      address = coalesce(r.address, excluded.address),
      primary_clinic_id = coalesce(r.primary_clinic_id, excluded.primary_clinic_id),
      primary_orthodontist_id = coalesce(r.primary_orthodontist_id, excluded.primary_orthodontist_id),
      active = r.active and excluded.active
    returning (xmax = 0) as inserted
  )
  select count(*) filter (where inserted)::integer, count(*) filter (where not inserted)::integer into v_added, v_updated from up;

  return jsonb_build_object('received', jsonb_array_length(p_rows), 'added', v_added, 'updated', v_updated);
end;
$$;
revoke all on function api.master_load_referrers(jsonb) from public, anon;
grant execute on function api.master_load_referrers(jsonb) to authenticated;

-- ---------------------------------------------------------------------------
-- api.master_load_history: up to 500 Edge referral history rows (load referrers first). Matched on referrer, date and Edge
-- patient reference. A row for a referrer that is not in the database is skipped and counted.
-- Row: { referrerId, receivedOn, edgePatientRef, clinicId, orthodontistId, booked, notes }
-- ---------------------------------------------------------------------------
create or replace function api.master_load_history(p_rows jsonb)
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
    raise exception 'Send the history as a list.' using errcode = '22023';
  end if;
  if jsonb_array_length(p_rows) > 500 then
    raise exception 'Send at most 500 rows at a time.' using errcode = '22023';
  end if;

  with src as (
    select distinct on (x."referrerId", public.try_date(left(coalesce(x."receivedOn", ''), 10)), coalesce(nullif(btrim(x."edgePatientRef"), ''), ''))
      x."referrerId" as referrer_id,
      public.try_date(left(coalesce(x."receivedOn", ''), 10)) as received_on,
      nullif(left(btrim(coalesce(x."edgePatientRef", '')), 100), '') as edge_patient_ref,
      c.id as clinic_id,
      o.id as ortho_id,
      coalesce(x.booked, false) as booked,
      nullif(left(btrim(coalesce(x.notes, '')), 500), '') as notes
    from jsonb_to_recordset(p_rows) as x("referrerId" text, "receivedOn" text, "edgePatientRef" text, "clinicId" text,
                                         "orthodontistId" text, booked boolean, notes text)
    join public.referrers rf on rf.id = x."referrerId"
    left join public.clinics c on c.id = public.try_uuid(x."clinicId")
    left join public.orthodontists o on o.id = public.try_uuid(x."orthodontistId")
    where public.try_date(left(coalesce(x."receivedOn", ''), 10)) is not null
    order by x."referrerId", public.try_date(left(coalesce(x."receivedOn", ''), 10)), coalesce(nullif(btrim(x."edgePatientRef"), ''), '')
  ), up as (
    insert into public.referrer_history as h (referrer_id, received_on, edge_patient_ref, clinic_id, orthodontist_id, booked, notes)
    select s.referrer_id, s.received_on, s.edge_patient_ref, s.clinic_id, s.ortho_id, s.booked, s.notes from src s
    on conflict (referrer_id, received_on, (coalesce(edge_patient_ref, ''))) do update set
      clinic_id = excluded.clinic_id,
      orthodontist_id = excluded.orthodontist_id,
      booked = excluded.booked,
      notes = excluded.notes
    returning (xmax = 0) as inserted
  )
  select count(*) filter (where inserted)::integer, count(*) filter (where not inserted)::integer into v_added, v_updated from up;

  return jsonb_build_object('received', jsonb_array_length(p_rows), 'added', v_added, 'updated', v_updated,
                            'skipped', jsonb_array_length(p_rows) - v_added - v_updated);
end;
$$;
revoke all on function api.master_load_history(jsonb) from public, anon;
grant execute on function api.master_load_history(jsonb) to authenticated;

-- ---------------------------------------------------------------------------
-- api.master_load_finish: what the master holds now, and one audit entry for the load.
-- ---------------------------------------------------------------------------
create or replace function api.master_load_finish()
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_referrers integer;
  v_practices integer;
  v_history integer;
begin
  perform public.require_permission('import.run');
  select count(*)::integer into v_referrers from public.referrers;
  select count(*)::integer into v_practices from public.practices;
  select count(*)::integer into v_history from public.referrer_history;
  perform public.write_audit('update', 'referrer_master', null,
    'Referrer Master loaded: it now holds ' || v_referrers || ' referrers, ' || v_practices || ' practices and ' || v_history || ' history rows');
  return jsonb_build_object('referrers', v_referrers, 'practices', v_practices, 'history', v_history);
end;
$$;
revoke all on function api.master_load_finish() from public, anon;
grant execute on function api.master_load_finish() to authenticated;

-- ---------------------------------------------------------------------------
-- api.referrals_link_referrers: turn typed referrer names into links to the Referrer Master.
-- A referral that has a typed name and no referrer is linked when exactly one referrer has that last name and first name
-- (same rule as parseReferrerText, whole names must match, role words such as OHT and Dr are ignored). A name that fits more
-- than one referrer, or none, or has no comma, is left as typed. Safe to run again at any time.
-- Returns { typed, linked, ambiguous, remaining, names: [{ name, referrals }] } (the 50 commonest names still typed).
-- Note: linking changes the referral, so a later rollback of the import that created it will keep it.
-- ---------------------------------------------------------------------------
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
begin
  perform public.require_permission('import.run');

  select count(*)::integer into v_typed from public.referrals r
  where r.referrer_id is null and jsonb_typeof(r.referrer_text) = 'object' and btrim(coalesce(r.referrer_text ->> 'name', '')) <> '';

  -- Names that fit more than one referrer are counted and left alone.
  select count(*)::integer into v_ambiguous from (
    select r.id
    from public.referrals r
    join public.referrers f on public.normalise_name(f.last_name) || '|' || public.normalise_name(f.first_name) = public.referrer_text_key(r.referrer_text ->> 'name')
    where r.referrer_id is null and jsonb_typeof(r.referrer_text) = 'object'
    group by r.id having count(*) > 1
  ) a;

  update public.referrals r
  set referrer_id = m.referrer_id, referrer_text = null
  from (
    select r2.id as referral_id, min(f.id) as referrer_id
    from public.referrals r2
    join public.referrers f on public.normalise_name(f.last_name) || '|' || public.normalise_name(f.first_name) = public.referrer_text_key(r2.referrer_text ->> 'name')
    where r2.referrer_id is null and jsonb_typeof(r2.referrer_text) = 'object'
    group by r2.id having count(*) = 1
  ) m
  where r.id = m.referral_id;
  get diagnostics v_linked = row_count;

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
