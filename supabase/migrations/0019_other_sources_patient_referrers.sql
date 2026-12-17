-- 0019_other_sources_patient_referrers.sql
-- One list of referrers, three kinds (decided with the client):
--   * a professional in a practice (type is their professional type, for example Dental Surgeon), keyed on Referrer ID;
--   * an Other source (Website, Family Member, Staff, BBC, ...), from the Other Sources tab, type 'Other source';
--   * a previous patient who referred someone, from the Patient Referrers tab, type 'Patient referrer'.
-- The last two have no Referrer ID in the workbook, so they are matched on the name Edge uses ("Family Member (Other)",
-- "Jane Citizen (Patient)"), held in referrers.edge_name, and given an id from their own range (R900001 upwards) so a newer
-- export with more professionals can never collide with them. Patient referrers hold the patient's name as the referrer;
-- the patients they referred are never stored (history keeps only the Edge patient reference).

alter table public.referrers add column edge_name text;
create unique index referrers_edge_name on public.referrers (lower(edge_name)) where edge_name is not null;

create sequence public.referrer_source_seq start with 900001 minvalue 900001;
revoke all on sequence public.referrer_source_seq from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- api.referrer_create (from 0007): the next number now ignores the R900001 range, so a referrer added by hand does not
-- take the numbers sources and patient referrers use.
-- ---------------------------------------------------------------------------
create or replace function api.referrer_create(p_input jsonb)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_clean jsonb;
  v_next bigint;
  v_id text;
  v_row public.referrers;
begin
  perform public.require_permission('referrer.create');
  v_clean := public.referrer_clean(coalesce(p_input, '{}'::jsonb));
  if not (v_clean ->> 'active')::boolean then
    perform public.require_permission('referrer.deactivate');
  end if;
  perform public.referrer_validate(v_clean);

  -- One writer at a time, so two people adding a referrer never get the same number.
  perform pg_advisory_xact_lock(hashtext('referrer_id'));
  select coalesce(max(substr(id, 2)::bigint) filter (where substr(id, 2)::bigint < 900000), 0) + 1 into v_next from public.referrers;
  v_id := 'R' || repeat('0', greatest(0, 4 - length(v_next::text))) || v_next::text;

  insert into public.referrers (
    id, segment, type, practice_id, title, first_name, last_name, phone, email, address,
    primary_clinic_id, primary_orthodontist_id, active)
  values (
    v_id, v_clean ->> 'segment', v_clean ->> 'type', public.try_uuid(v_clean ->> 'practiceId'), v_clean ->> 'title',
    v_clean ->> 'firstName', v_clean ->> 'lastName', v_clean ->> 'phone', v_clean ->> 'email', v_clean ->> 'address',
    public.try_uuid(v_clean ->> 'primaryClinicId'), public.try_uuid(v_clean ->> 'primaryOrthodontistId'),
    (v_clean ->> 'active')::boolean)
  returning * into v_row;

  perform public.write_audit('create', 'referrer', v_row.id, 'Referrer ' || v_row.id || ' added');
  return public.referrer_json(v_row);
end;
$$;
revoke all on function api.referrer_create(jsonb) from public, anon;
grant execute on function api.referrer_create(jsonb) to authenticated;

-- ---------------------------------------------------------------------------
-- api.master_load_sources: up to 500 Other Sources and Patient Referrers rows. Matched on the Edge name (case ignored).
-- A reload brings type, segment, the counts and the last referral date up to date and keeps names and a primary clinic
-- already held. Nothing is ever switched off or on here. New rows get the next id in the R900001 range.
-- Row: { edgeName, kind ('source' or 'patient'), firstName, lastName, segment, fyReferrals, totalReferrals, totalStarted,
--        lastReferralAt, primaryClinicId }
-- ---------------------------------------------------------------------------
create or replace function api.master_load_sources(p_rows jsonb)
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
    raise exception 'Send the sources as a list.' using errcode = '22023';
  end if;
  if jsonb_array_length(p_rows) > 500 then
    raise exception 'Send at most 500 rows at a time.' using errcode = '22023';
  end if;

  with src as (
    select distinct on (lower(btrim(x."edgeName")))
      left(btrim(x."edgeName"), 200) as edge_name,
      case x.kind when 'patient' then 'Patient referrer' else 'Other source' end as type,
      left(btrim(coalesce(x."firstName", '')), 100) as first_name,
      left(btrim(x."lastName"), 100) as last_name,
      left(btrim(coalesce(x.segment, '')), 100) as segment,
      greatest(0, coalesce(x."fyReferrals", 0)) as fy_referrals,
      greatest(0, coalesce(x."totalReferrals", 0)) as total_referrals,
      greatest(0, coalesce(x."totalStarted", 0)) as total_started,
      public.try_date(left(coalesce(x."lastReferralAt", ''), 10)) as last_referral_on,
      c.id as clinic_id
    from jsonb_to_recordset(p_rows) as x("edgeName" text, kind text, "firstName" text, "lastName" text, segment text,
                                         "fyReferrals" integer, "totalReferrals" integer, "totalStarted" integer,
                                         "lastReferralAt" text, "primaryClinicId" text)
    left join public.clinics c on c.id = public.try_uuid(x."primaryClinicId")
    where x.kind in ('source', 'patient') and btrim(coalesce(x."edgeName", '')) <> '' and btrim(coalesce(x."lastName", '')) <> ''
    order by lower(btrim(x."edgeName"))
  ), upd as (
    update public.referrers r set
      type = s.type,
      segment = s.segment,
      fy_referrals = s.fy_referrals,
      total_referrals = s.total_referrals,
      total_started = s.total_started,
      last_referral_on = coalesce(s.last_referral_on, r.last_referral_on),
      primary_clinic_id = coalesce(r.primary_clinic_id, s.clinic_id)
    from src s
    where lower(r.edge_name) = lower(s.edge_name)
    returning 1
  ), ins as (
    insert into public.referrers (id, segment, type, first_name, last_name, primary_clinic_id, fy_referrals, total_referrals,
                                  total_started, last_referral_on, edge_name, active)
    select 'R' || nextval('public.referrer_source_seq'), s.segment, s.type, s.first_name, s.last_name, s.clinic_id,
           s.fy_referrals, s.total_referrals, s.total_started, s.last_referral_on, s.edge_name, true
    from src s
    where not exists (select 1 from public.referrers r where lower(r.edge_name) = lower(s.edge_name))
    returning 1
  )
  select (select count(*) from ins)::integer, (select count(*) from upd)::integer into v_added, v_updated;

  return jsonb_build_object('received', jsonb_array_length(p_rows), 'added', v_added, 'updated', v_updated);
end;
$$;
revoke all on function api.master_load_sources(jsonb) from public, anon;
grant execute on function api.master_load_sources(jsonb) to authenticated;

-- ---------------------------------------------------------------------------
-- api.master_load_history (from 0016): a row names its referrer by Referrer ID, or by Edge name for an Other source or a
-- Patient referrer. A row for a referrer not held, with no valid date, or repeated in the call is skipped and counted.
-- Row: { referrerId or referrerEdgeName, receivedOn, edgePatientRef, clinicId, orthodontistId, booked, notes }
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
    select distinct on (coalesce(a.id, b.id), public.try_date(left(coalesce(x."receivedOn", ''), 10)), coalesce(nullif(btrim(x."edgePatientRef"), ''), ''))
      coalesce(a.id, b.id) as referrer_id,
      public.try_date(left(coalesce(x."receivedOn", ''), 10)) as received_on,
      nullif(left(btrim(coalesce(x."edgePatientRef", '')), 100), '') as edge_patient_ref,
      c.id as clinic_id,
      o.id as ortho_id,
      coalesce(x.booked, false) as booked,
      nullif(left(btrim(coalesce(x.notes, '')), 500), '') as notes
    from jsonb_to_recordset(p_rows) as x("referrerId" text, "referrerEdgeName" text, "receivedOn" text, "edgePatientRef" text,
                                         "clinicId" text, "orthodontistId" text, booked boolean, notes text)
    left join public.referrers a on a.id = x."referrerId"
    left join public.referrers b on x."referrerId" is null and b.edge_name is not null
                                and lower(b.edge_name) = lower(btrim(coalesce(x."referrerEdgeName", '')))
    left join public.clinics c on c.id = public.try_uuid(x."clinicId")
    left join public.orthodontists o on o.id = public.try_uuid(x."orthodontistId")
    where coalesce(a.id, b.id) is not null
      and public.try_date(left(coalesce(x."receivedOn", ''), 10)) is not null
    order by coalesce(a.id, b.id), public.try_date(left(coalesce(x."receivedOn", ''), 10)), coalesce(nullif(btrim(x."edgePatientRef"), ''), '')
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
-- api.referrals_link_referrers (from 0017): a second way for a typed name to find its referrer. Besides "Last, First" for a
-- professional, a typed name that is exactly the name of an Other source ("FAMILY MEMBER", "Website") or of a Patient
-- referrer links to it. A typed name that fits more than one referrer by either rule is still left alone.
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
  v_map jsonb;
begin
  perform public.require_permission('import.run');

  select count(*)::integer into v_typed from public.referrals r
  where r.referrer_id is null and jsonb_typeof(r.referrer_text) = 'object' and btrim(coalesce(r.referrer_text ->> 'name', '')) <> '';

  -- Each name rule runs once per distinct typed name and once per referrer (see 0017 for why).
  with names as materialized (
    select distinct r.referrer_text ->> 'name' as name
    from public.referrals r
    where r.referrer_id is null and jsonb_typeof(r.referrer_text) = 'object'
  ), keyed as materialized (
    select n.name, public.referrer_text_key(n.name) as k, public.normalise_name(n.name) as plain from names n
  ), rk as materialized (
    select f.id, public.normalise_name(f.last_name) || '|' || public.normalise_name(f.first_name) as k
    from public.referrers f
  ), rs as materialized (
    select f.id, public.normalise_name(btrim(f.first_name || ' ' || f.last_name)) as plain
    from public.referrers f where f.type in ('Other source', 'Patient referrer')
  ), found as (
    select kd.name, rk.id from keyed kd join rk on rk.k = kd.k where kd.k is not null
    union
    select kd.name, rs.id from keyed kd join rs on rs.plain = kd.plain where kd.plain <> ''
  ), hit as (
    select f.name, min(f.id) as referrer_id, count(*) as fits from found f group by f.name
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
    select n.name, n.referrals, public.referrer_text_key(n.name) as k, public.normalise_name(n.name) as plain from names n
  ), rk as materialized (
    select f.id, public.normalise_name(f.last_name) || '|' || public.normalise_name(f.first_name) as k
    from public.referrers f
  ), rs as materialized (
    select f.id, public.normalise_name(btrim(f.first_name || ' ' || f.last_name)) as plain
    from public.referrers f where f.type in ('Other source', 'Patient referrer')
  ), found as (
    select kd.name, kd.referrals, rk.id from keyed kd join rk on rk.k = kd.k where kd.k is not null
    union
    select kd.name, kd.referrals, rs.id from keyed kd join rs on rs.plain = kd.plain where kd.plain <> ''
  ), multi as (
    select f.name, max(f.referrals) as referrals from found f group by f.name having count(*) > 1
  )
  select coalesce(sum(m.referrals), 0)::integer into v_ambiguous from multi m;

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
