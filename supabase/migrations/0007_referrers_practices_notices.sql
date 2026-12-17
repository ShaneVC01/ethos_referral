-- 0007_referrers_practices_notices.sql
-- Phase 2b: referrers, practices, Edge history and referrer notices.
--
-- Every function here is SECURITY DEFINER, sets an empty search_path and checks its permission first with
-- public.require_permission(). Reads use the same permission as the table's row level security policy
-- (referrer.view for referrers, practices and history; referral.view for notices), so the rule is the same
-- whichever door is used. Nothing is filtered in the browser. Lists page on the server (100 by default, never
-- more than 1,000) and return { items, total, offset, limit }.
--
-- Shapes are camelCase and match src/domain/entities.ts. Audit rows hold plain language summaries only:
-- field names, never old or new values.

-- ---------------------------------------------------------------------------
-- Text helpers (internal, not callable by the browser)
-- ---------------------------------------------------------------------------
create extension if not exists unaccent with schema extensions;

-- unaccent() is only STABLE, so a generated column cannot use it directly. Naming the dictionary makes the
-- result independent of search_path, which is what makes this wrapper safe to declare IMMUTABLE.
create or replace function public.immutable_unaccent(p_text text)
returns text
language sql
immutable
parallel safe
strict
set search_path = ''
as $$ select extensions.unaccent('extensions.unaccent'::regdictionary, p_text) $$;

-- Mirrors normaliseName() in src/domain/helpers.ts: no accents, lower case, letters and spaces only.
create or replace function public.normalise_name(p_text text)
returns text
language sql
immutable
parallel safe
set search_path = ''
as $$
  select btrim(regexp_replace(
    regexp_replace(lower(public.immutable_unaccent(coalesce(p_text, ''))), '[^a-z\s]', '', 'g'),
    '\s+', ' ', 'g'))
$$;

-- Mirrors digitsOnly(): digits only, with a 61 or +61 prefix on an 11 digit number turned into 0.
create or replace function public.digits_only(p_text text)
returns text
language sql
immutable
parallel safe
set search_path = ''
as $$
  select nullif(
    case
      when regexp_replace(coalesce(p_text, ''), '\D', '', 'g') like '61%'
       and length(regexp_replace(p_text, '\D', '', 'g')) = 11
      then '0' || substr(regexp_replace(p_text, '\D', '', 'g'), 3)
      else regexp_replace(coalesce(p_text, ''), '\D', '', 'g')
    end, '')
$$;

create or replace function public.is_au_phone(p_digits text)
returns boolean
language sql
immutable
parallel safe
set search_path = ''
as $$ select coalesce(public.digits_only(p_digits) ~ '^0\d{9}$', false) $$;

create or replace function public.is_email(p_text text)
returns boolean
language sql
immutable
parallel safe
set search_path = ''
as $$ select coalesce(p_text ~ '^[^\s@]+@[^\s@]+\.[^\s@]+$', false) $$;

-- A uuid from text, or null when the text is not one. Browser supplied ids are never trusted.
create or replace function public.try_uuid(p_text text)
returns uuid
language plpgsql
immutable
set search_path = ''
as $$
begin
  return p_text::uuid;
exception when invalid_text_representation then
  return null;
end;
$$;

create or replace function public.notice_kind_label(p_kind public.referrer_notification_kind)
returns text
language sql
immutable
set search_path = ''
as $$
  select case p_kind
    when 'thank_you' then 'Thank you'
    when 'missing_info' then 'Thank you and missing info'
    when 'unsuccessful_contact' then 'Unsuccessful contact'
    when 'referral_returned' then 'Referral returned'
  end
$$;

-- ---------------------------------------------------------------------------
-- Search columns: written when a row is saved, so a search never recomputes them.
-- Referrers match on a normalised name (O'Shea finds Oshea). Practices match on plain lower case text,
-- because practice names often carry digits and punctuation.
-- A sequential scan over these is fast to tens of thousands of rows. Add a pg_trgm index only if the tables outgrow that.
-- ---------------------------------------------------------------------------
alter table public.referrers
  add column name_search text generated always as (public.normalise_name(first_name || ' ' || last_name)) stored;
alter table public.practices
  add column name_search text generated always as (lower(public.immutable_unaccent(name))) stored;

-- ---------------------------------------------------------------------------
-- JSON builders
-- ---------------------------------------------------------------------------
create or replace function public.referrer_json(r public.referrers)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object(
    'id', r.id, 'segment', r.segment, 'type', r.type, 'practiceId', r.practice_id, 'title', r.title,
    'firstName', r.first_name, 'lastName', r.last_name, 'phone', r.phone, 'email', r.email, 'address', r.address,
    'primaryClinicId', r.primary_clinic_id, 'primaryOrthodontistId', r.primary_orthodontist_id,
    'fyReferrals', r.fy_referrals, 'totalReferrals', r.total_referrals, 'totalStarted', r.total_started,
    'lastReferralAt', r.last_referral_on, 'active', r.active)
$$;

create or replace function public.practice_json(p public.practices)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object(
    'id', p.id, 'name', p.name, 'address', p.address, 'suburb', p.suburb, 'state', p.state,
    'postcode', p.postcode, 'phone', p.phone, 'email', p.email)
$$;

create or replace function public.notice_json(n public.referrer_notifications)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object(
    'id', n.id, 'referrerId', n.referrer_id, 'referralId', n.referral_id, 'kind', n.kind, 'status', n.status,
    'createdAt', n.created_at, 'sentAt', n.sent_at, 'createdBy', n.created_by, 'sentBy', n.sent_by,
    'missingItems', coalesce(to_jsonb(n.missing_items), '[]'::jsonb), 'note', n.note,
    'emailSubject', n.email_subject, 'emailBody', n.email_body)
$$;

-- ---------------------------------------------------------------------------
-- Cleaning and checking referrer and practice input
-- ---------------------------------------------------------------------------
create or replace function public.referrer_clean(p jsonb)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object(
    'title', nullif(btrim(p ->> 'title'), ''),
    'firstName', btrim(coalesce(p ->> 'firstName', '')),
    'lastName', btrim(coalesce(p ->> 'lastName', '')),
    'type', btrim(coalesce(p ->> 'type', '')),
    'segment', btrim(coalesce(p ->> 'segment', '')),
    'practiceId', nullif(btrim(p ->> 'practiceId'), ''),
    'phone', public.digits_only(p ->> 'phone'),
    'email', nullif(btrim(p ->> 'email'), ''),
    'address', nullif(btrim(p ->> 'address'), ''),
    'primaryClinicId', nullif(btrim(p ->> 'primaryClinicId'), ''),
    'primaryOrthodontistId', nullif(btrim(p ->> 'primaryOrthodontistId'), ''),
    'active', coalesce((p ->> 'active')::boolean, true))
$$;

-- p_only names the fields to check (an edit only checks what it changed). Null checks everything.
create or replace function public.referrer_validate(p jsonb, p_only text[] default null)
returns void
language plpgsql
stable
set search_path = ''
as $$
begin
  if (p_only is null or 'firstName' = any (p_only)) and p ->> 'firstName' = '' then
    raise exception 'Enter the first name.' using errcode = '22023';
  end if;
  if (p_only is null or 'lastName' = any (p_only)) and p ->> 'lastName' = '' then
    raise exception 'Enter the last name.' using errcode = '22023';
  end if;
  if (p_only is null or 'type' = any (p_only)) and p ->> 'type' = '' then
    raise exception 'Choose the referrer type.' using errcode = '22023';
  end if;
  if (p_only is null or 'segment' = any (p_only)) and p ->> 'segment' = '' then
    raise exception 'Choose the segment.' using errcode = '22023';
  end if;
  if (p_only is null or 'phone' = any (p_only)) and p ->> 'phone' is not null and not public.is_au_phone(p ->> 'phone') then
    raise exception 'Enter a valid Australian phone number, for example 0412 345 678.' using errcode = '22023';
  end if;
  if (p_only is null or 'email' = any (p_only)) and p ->> 'email' is not null and not public.is_email(p ->> 'email') then
    raise exception 'Enter an email address like name@example.com.' using errcode = '22023';
  end if;
  if (p_only is null or 'practiceId' = any (p_only)) and p ->> 'practiceId' is not null
     and not exists (select 1 from public.practices where id = public.try_uuid(p ->> 'practiceId')) then
    raise exception 'Choose a practice from the list, or add it first.' using errcode = '22023';
  end if;
  if (p_only is null or 'primaryClinicId' = any (p_only)) and p ->> 'primaryClinicId' is not null
     and not exists (select 1 from public.clinics where id = public.try_uuid(p ->> 'primaryClinicId')) then
    raise exception 'Choose a clinic from the list.' using errcode = '22023';
  end if;
  if (p_only is null or 'primaryOrthodontistId' = any (p_only)) and p ->> 'primaryOrthodontistId' is not null
     and not exists (select 1 from public.orthodontists where id = public.try_uuid(p ->> 'primaryOrthodontistId')) then
    raise exception 'Choose an orthodontist from the list.' using errcode = '22023';
  end if;
end;
$$;

create or replace function public.practice_clean(p jsonb)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object(
    'name', btrim(coalesce(p ->> 'name', '')),
    'address', nullif(btrim(p ->> 'address'), ''),
    'suburb', nullif(btrim(p ->> 'suburb'), ''),
    'state', nullif(btrim(p ->> 'state'), ''),
    'postcode', nullif(btrim(p ->> 'postcode'), ''),
    'phone', public.digits_only(p ->> 'phone'),
    'email', nullif(btrim(p ->> 'email'), ''))
$$;

create or replace function public.practice_validate(p jsonb)
returns void
language plpgsql
stable
set search_path = ''
as $$
begin
  if p ->> 'name' = '' then
    raise exception 'Enter the practice name.' using errcode = '22023';
  end if;
  if p ->> 'phone' is not null and not public.is_au_phone(p ->> 'phone') then
    raise exception 'Enter a valid Australian phone number, for example 0412 345 678.' using errcode = '22023';
  end if;
  if p ->> 'email' is not null and not public.is_email(p ->> 'email') then
    raise exception 'Enter an email address like name@example.com.' using errcode = '22023';
  end if;
  if p ->> 'postcode' is not null and p ->> 'postcode' !~ '^\d{4}$' then
    raise exception 'Enter a 4-digit postcode.' using errcode = '22023';
  end if;
end;
$$;

-- ---------------------------------------------------------------------------
-- Referrer notice writer, shared by the staff screen now and the cadence engine later (Phase 3).
-- The actor is the signed in staff member, or null when the system raises it.
-- ---------------------------------------------------------------------------
create or replace function public.create_notice(
  p_referrer text,
  p_referral uuid,
  p_kind public.referrer_notification_kind,
  p_missing text[],
  p_note text
)
returns public.referrer_notifications
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_n public.referrer_notifications;
begin
  insert into public.referrer_notifications (referrer_id, referral_id, kind, created_by, missing_items, note)
  values (p_referrer, p_referral, p_kind, public.current_staff_id(), coalesce(p_missing, '{}'), nullif(btrim(p_note), ''))
  returning * into v_n;
  perform public.write_audit('notification_created', 'referrer_notification', v_n.id::text,
    'Referrer notice created: ' || public.notice_kind_label(p_kind));
  return v_n;
end;
$$;

-- ---------------------------------------------------------------------------
-- Referrers: reads
-- ---------------------------------------------------------------------------
-- Typeahead. Active referrers only. Matches the name, the practice name or the exact R#### id.
create or replace function api.referrers_search(p_q text default '', p_limit integer default 20)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_raw text := nullif(btrim(left(coalesce(p_q, ''), 100)), '');
  v_is_id boolean := coalesce(v_raw ~* '^R\d+$', false);   -- R0123 matches the id only, not every name with an r in it
  v_name text := nullif(public.normalise_name(v_raw), '');
  v_npat text := case when v_name is null or v_is_id then null else '%' || public.like_escape(v_name) || '%' end;
  v_ppat text := case when v_raw is null or v_is_id then null else '%' || public.like_escape(lower(public.immutable_unaccent(v_raw))) || '%' end;
  v_limit integer := greatest(1, least(coalesce(p_limit, 20), 100));
begin
  perform public.require_permission('referrer.view');
  return coalesce((
    select jsonb_agg(public.referrer_json(q.r) order by q.rn)
    from (
      select r, row_number() over (order by lower(r.last_name), lower(r.first_name), r.id) as rn
      from public.referrers r
      left join public.practices pr on pr.id = r.practice_id
      where r.active
        and (v_raw is null or lower(r.id) = lower(v_raw) or r.name_search like v_npat or pr.name_search like v_ppat)
      order by rn
      limit v_limit
    ) q
  ), '[]'::jsonb);
end;
$$;

-- Query: { search, segment, professionalType, clinicId, activeOnly, sort, desc, offset, limit }
-- Sort fields: name | type | practice | suburb | segment | conversion | totalReferrals | lastReferral
create or replace function api.referrers_list(p_query jsonb default '{}'::jsonb)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_raw text := nullif(btrim(left(coalesce(p_query ->> 'search', ''), 100)), '');
  v_is_id boolean := coalesce(v_raw ~* '^R\d+$', false);
  v_name text := nullif(public.normalise_name(v_raw), '');
  v_npat text := case when v_name is null or v_is_id then null else '%' || public.like_escape(v_name) || '%' end;
  v_ppat text := case when v_raw is null or v_is_id then null else '%' || public.like_escape(lower(public.immutable_unaccent(v_raw))) || '%' end;
  v_segment text := nullif(p_query ->> 'segment', '');
  v_type text := nullif(p_query ->> 'professionalType', '');
  v_clinic uuid := public.try_uuid(nullif(p_query ->> 'clinicId', ''));
  v_active boolean := coalesce((p_query ->> 'activeOnly')::boolean, false);
  v_sort text := coalesce(nullif(p_query ->> 'sort', ''), 'name');
  v_dir text := case when coalesce((p_query ->> 'desc')::boolean, false) then 'desc' else 'asc' end;
  v_limit integer := public.clamp_limit(nullif(p_query ->> 'limit', '')::integer);
  v_offset integer := greatest(0, coalesce(nullif(p_query ->> 'offset', '')::integer, 0));
  v_order text;
  v_result jsonb;
begin
  perform public.require_permission('referrer.view');

  if nullif(p_query ->> 'clinicId', '') is not null and v_clinic is null then
    return jsonb_build_object('items', '[]'::jsonb, 'total', 0, 'offset', v_offset, 'limit', v_limit);
  end if;

  -- Fixed list. The fragment is chosen here and never built from client text. @ stands for the direction.
  v_order := case v_sort
    when 'name' then 'lower(r.last_name) @, lower(r.first_name) @'
    when 'type' then 'lower(r.type) @'
    when 'practice' then 'lower(pr.name) @ nulls last'
    when 'suburb' then 'lower(pr.suburb) @ nulls last'
    when 'segment' then 'lower(r.segment) @'
    when 'conversion' then '(case when r.total_referrals > 0 then least(100, greatest(0, round(r.total_started::numeric * 100 / r.total_referrals))) end) @ nulls last'
    when 'totalReferrals' then 'r.total_referrals @'
    when 'lastReferral' then 'r.last_referral_on @ nulls last'
    else null
  end;
  if v_order is null then
    raise exception 'Unknown sort field.' using errcode = '22023';
  end if;
  v_order := replace(v_order, '@', v_dir);

  execute format($q$
    select jsonb_build_object(
      'items', coalesce(jsonb_agg(z.item order by z.rn), '[]'::jsonb),
      'total', coalesce(max(z.total), 0),
      'offset', $8,
      'limit', $9
    )
    from (
      select q.rn, q.total,
             public.referrer_json(q.r) || jsonb_build_object(
               'practiceName', q.practice_name, 'suburb', q.suburb, 'conversionRate', q.conversion) as item
      from (
        select r, pr.name as practice_name, pr.suburb,
               case when r.total_referrals > 0
                    then least(100, greatest(0, round(r.total_started::numeric * 100 / r.total_referrals))) end as conversion,
               count(*) over () as total,
               row_number() over (order by %s, r.id) as rn
        from public.referrers r
        left join public.practices pr on pr.id = r.practice_id
        where ($1::text is null or lower(r.id) = lower($1) or r.name_search like $2 or pr.name_search like $3)
          and ($4::text is null or r.segment = $4)
          and ($5::text is null or r.type = $5)
          and ($6::uuid is null or r.primary_clinic_id = $6)
          and (not $7::boolean or r.active)
      ) q
      where q.rn > $8 and q.rn <= $8 + $9
    ) z
  $q$, v_order)
  into v_result
  using v_raw, v_npat, v_ppat, v_segment, v_type, v_clinic, v_active, v_offset, v_limit;

  return v_result;
end;
$$;

create or replace function api.referrer_get(p_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_row public.referrers;
begin
  perform public.require_permission('referrer.view');
  select * into v_row from public.referrers where id = p_id;
  if not found then
    return null;
  end if;
  return public.referrer_json(v_row);
end;
$$;

-- Distinct professional types, for the filter.
create or replace function api.referrer_types()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public.require_permission('referrer.view');
  return coalesce((
    select jsonb_agg(t.type order by lower(t.type))
    from (select distinct type from public.referrers where type <> '') t
  ), '[]'::jsonb);
end;
$$;

-- Of these ids, the ones already in the Referrer Master. For the master import preview.
create or replace function api.referrer_existing_ids(p_ids text[])
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public.require_permission('referrer.view');
  if coalesce(cardinality(p_ids), 0) > 20000 then
    raise exception 'Too many IDs in one request. Send 20,000 or fewer.' using errcode = '22023';
  end if;
  return coalesce((select jsonb_agg(r.id order by r.id) from public.referrers r where r.id = any (p_ids)), '[]'::jsonb);
end;
$$;

-- ---------------------------------------------------------------------------
-- Edge history (no patient names, only Edge references)
-- ---------------------------------------------------------------------------
-- Query: { sort, desc, offset, limit }. Sort fields: receivedOn | clinic | orthodontist | booked. Newest first by default.
create or replace function api.referrer_history_page(p_referrer text, p_query jsonb default '{}'::jsonb)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_sort text := coalesce(nullif(p_query ->> 'sort', ''), 'receivedOn');
  v_dir text := case when coalesce((p_query ->> 'desc')::boolean, true) then 'desc' else 'asc' end;
  v_limit integer := public.clamp_limit(nullif(p_query ->> 'limit', '')::integer);
  v_offset integer := greatest(0, coalesce(nullif(p_query ->> 'offset', '')::integer, 0));
  v_order text;
  v_result jsonb;
begin
  perform public.require_permission('referrer.view');

  v_order := case v_sort
    when 'receivedOn' then 'h.received_on @'
    when 'clinic' then 'lower(c.name) @ nulls last'
    when 'orthodontist' then 'lower(o.full_name) @ nulls last'
    when 'booked' then 'h.booked @'
    else null
  end;
  if v_order is null then
    raise exception 'Unknown sort field.' using errcode = '22023';
  end if;
  v_order := replace(v_order, '@', v_dir);

  execute format($q$
    select jsonb_build_object(
      'items', coalesce(jsonb_agg(z.item order by z.rn), '[]'::jsonb),
      'total', coalesce(max(z.total), 0),
      'offset', $3,
      'limit', $2
    )
    from (
      select q.rn, q.total, jsonb_build_object(
        'id', q.id, 'referrerId', q.referrer_id, 'receivedOn', q.received_on, 'edgePatientRef', q.edge_patient_ref,
        'clinicId', q.clinic_id, 'orthodontistId', q.orthodontist_id, 'booked', q.booked, 'notes', q.notes) as item
      from (
        select h.id, h.referrer_id, h.received_on, h.edge_patient_ref, h.clinic_id, h.orthodontist_id, h.booked, h.notes,
               count(*) over () as total,
               row_number() over (order by %s, h.id) as rn
        from public.referrer_history h
        left join public.clinics c on c.id = h.clinic_id
        left join public.orthodontists o on o.id = h.orthodontist_id
        where h.referrer_id = $1
      ) q
      where q.rn > $3 and q.rn <= $3 + $2
    ) z
  $q$, v_order)
  into v_result
  using p_referrer, v_limit, v_offset;

  return v_result;
end;
$$;

-- Everything for one referrer, newest first, never more than 1,000 rows. Prefer referrer_history_page for screens.
create or replace function api.referrer_history_list(p_referrer text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public.require_permission('referrer.view');
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', q.id, 'referrerId', q.referrer_id, 'receivedOn', q.received_on, 'edgePatientRef', q.edge_patient_ref,
      'clinicId', q.clinic_id, 'orthodontistId', q.orthodontist_id, 'booked', q.booked, 'notes', q.notes) order by q.received_on desc, q.id)
    from (
      select * from public.referrer_history h where h.referrer_id = p_referrer
      order by h.received_on desc, h.id limit 1000
    ) q
  ), '[]'::jsonb);
end;
$$;

-- Counts for the profile summary. The financial year starts on 1 July: FY25 is 1 July 2024 to 30 June 2025.
create or replace function api.referrer_history_stats(p_referrer text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_result jsonb;
begin
  perform public.require_permission('referrer.view');
  select jsonb_build_object(
    'fy25', jsonb_build_object(
      'referrals', count(*) filter (where h.received_on >= date '2024-07-01' and h.received_on < date '2025-07-01'),
      'booked', count(*) filter (where h.received_on >= date '2024-07-01' and h.received_on < date '2025-07-01' and h.booked)),
    'fy26', jsonb_build_object(
      'referrals', count(*) filter (where h.received_on >= date '2025-07-01' and h.received_on < date '2026-07-01'),
      'booked', count(*) filter (where h.received_on >= date '2025-07-01' and h.received_on < date '2026-07-01' and h.booked)))
  into v_result
  from public.referrer_history h
  where h.referrer_id = p_referrer;
  return v_result;
end;
$$;

-- ---------------------------------------------------------------------------
-- Referrers: writes
-- ---------------------------------------------------------------------------
-- Input: the ReferrerInput fields. The R#### id is assigned here. Creating an inactive referrer needs referrer.deactivate.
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
  select coalesce(max(substr(id, 2)::bigint), 0) + 1 into v_next from public.referrers;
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

-- Patch: any of the ReferrerInput fields. Only what changed is checked. Changing active needs referrer.deactivate.
create or replace function api.referrer_update(p_id text, p_patch jsonb)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_row public.referrers;
  v_cur jsonb;
  v_patch jsonb := coalesce(p_patch, '{}'::jsonb);
  v_clean jsonb;
  v_keys constant text[] := array['title', 'firstName', 'lastName', 'type', 'segment', 'practiceId', 'phone', 'email',
                                  'address', 'primaryClinicId', 'primaryOrthodontistId', 'active'];
  v_labels constant text[] := array['Title', 'First name', 'Last name', 'Type', 'Segment', 'Practice', 'Phone', 'Email',
                                    'Address', 'Primary clinic', 'Primary orthodontist', 'Active'];
  v_changed text[] := '{}';
  v_labels_changed text[] := '{}';
  i integer;
begin
  perform public.require_permission('referrer.edit');
  if jsonb_typeof(v_patch) <> 'object' then
    raise exception 'Send the fields to change as an object.' using errcode = '22023';
  end if;
  select * into v_row from public.referrers where id = p_id for update;
  if not found then
    raise exception 'That referrer could not be found.' using errcode = 'P0002';
  end if;

  v_cur := public.referrer_json(v_row);
  -- A missing or null active means "leave it".
  v_clean := public.referrer_clean(
    (v_cur || v_patch) || jsonb_build_object('active', coalesce((v_patch ->> 'active')::boolean, v_row.active)));

  for i in 1 .. array_length(v_keys, 1) loop
    if (v_cur -> v_keys[i]) is distinct from (v_clean -> v_keys[i]) then
      v_changed := v_changed || v_keys[i];
      v_labels_changed := v_labels_changed || v_labels[i];
    end if;
  end loop;

  if cardinality(v_changed) = 0 then
    return v_cur;
  end if;
  if 'active' = any (v_changed) then
    perform public.require_permission('referrer.deactivate');
  end if;
  perform public.referrer_validate(v_clean, v_changed);

  update public.referrers set
    segment = v_clean ->> 'segment',
    type = v_clean ->> 'type',
    practice_id = public.try_uuid(v_clean ->> 'practiceId'),
    title = v_clean ->> 'title',
    first_name = v_clean ->> 'firstName',
    last_name = v_clean ->> 'lastName',
    phone = v_clean ->> 'phone',
    email = v_clean ->> 'email',
    address = v_clean ->> 'address',
    primary_clinic_id = public.try_uuid(v_clean ->> 'primaryClinicId'),
    primary_orthodontist_id = public.try_uuid(v_clean ->> 'primaryOrthodontistId'),
    active = (v_clean ->> 'active')::boolean
  where id = p_id
  returning * into v_row;

  perform public.write_audit('update', 'referrer', p_id,
    'Referrer details updated: ' || array_to_string(v_labels_changed, ', '));
  return public.referrer_json(v_row);
end;
$$;

-- ---------------------------------------------------------------------------
-- Practices
-- ---------------------------------------------------------------------------
create or replace function api.practice_get(p_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_row public.practices;
begin
  perform public.require_permission('referrer.view');
  select * into v_row from public.practices where id = p_id;
  if not found then
    return null;
  end if;
  return public.practice_json(v_row);
end;
$$;

-- Typeahead by name, suburb or postcode.
create or replace function api.practices_search(p_q text default '', p_limit integer default 20)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_raw text := nullif(btrim(left(coalesce(p_q, ''), 100)), '');
  v_pat text := case when v_raw is null then null else '%' || public.like_escape(lower(public.immutable_unaccent(v_raw))) || '%' end;
  v_limit integer := greatest(1, least(coalesce(p_limit, 20), 100));
begin
  perform public.require_permission('referrer.view');
  return coalesce((
    select jsonb_agg(public.practice_json(q.p) order by q.rn)
    from (
      select p, row_number() over (order by lower(p.name), p.postcode nulls last, p.id) as rn
      from public.practices p
      where v_raw is null
         or p.name_search like v_pat
         or lower(public.immutable_unaccent(coalesce(p.suburb, ''))) like v_pat
         or p.postcode like v_pat
      order by rn
      limit v_limit
    ) q
  ), '[]'::jsonb);
end;
$$;

-- Every practice, by name, capped at 1,000. For lists that show the practice name and suburb.
create or replace function api.practices_list()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public.require_permission('referrer.view');
  return coalesce((
    select jsonb_agg(public.practice_json(q.p) order by q.rn)
    from (
      select p, row_number() over (order by lower(p.name), p.postcode nulls last, p.id) as rn
      from public.practices p
      order by rn
      limit 1000
    ) q
  ), '[]'::jsonb);
end;
$$;

create or replace function api.practice_create(p_input jsonb)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_clean jsonb;
  v_row public.practices;
begin
  perform public.require_permission('practice.edit');
  v_clean := public.practice_clean(coalesce(p_input, '{}'::jsonb));
  perform public.practice_validate(v_clean);

  begin
    insert into public.practices (name, address, suburb, state, postcode, phone, email)
    values (v_clean ->> 'name', v_clean ->> 'address', v_clean ->> 'suburb', v_clean ->> 'state',
            v_clean ->> 'postcode', v_clean ->> 'phone', v_clean ->> 'email')
    returning * into v_row;
  exception when unique_violation then
    raise exception 'A practice with that name and postcode already exists.' using errcode = '23505';
  end;

  perform public.write_audit('create', 'practice', v_row.id::text, 'Practice ' || v_row.name || ' added');
  return public.practice_json(v_row);
end;
$$;

create or replace function api.practice_update(p_id uuid, p_patch jsonb)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_row public.practices;
  v_cur jsonb;
  v_clean jsonb;
  v_keys constant text[] := array['name', 'address', 'suburb', 'state', 'postcode', 'phone', 'email'];
  v_changed text[] := '{}';
  i integer;
begin
  perform public.require_permission('practice.edit');
  if jsonb_typeof(coalesce(p_patch, '{}'::jsonb)) <> 'object' then
    raise exception 'Send the fields to change as an object.' using errcode = '22023';
  end if;
  select * into v_row from public.practices where id = p_id for update;
  if not found then
    raise exception 'That practice could not be found.' using errcode = 'P0002';
  end if;

  v_cur := public.practice_json(v_row);
  v_clean := public.practice_clean(v_cur || coalesce(p_patch, '{}'::jsonb));
  perform public.practice_validate(v_clean);

  for i in 1 .. array_length(v_keys, 1) loop
    if (v_cur -> v_keys[i]) is distinct from (v_clean -> v_keys[i]) then
      v_changed := v_changed || v_keys[i];
    end if;
  end loop;
  if cardinality(v_changed) = 0 then
    return v_cur;
  end if;

  begin
    update public.practices set
      name = v_clean ->> 'name', address = v_clean ->> 'address', suburb = v_clean ->> 'suburb',
      state = v_clean ->> 'state', postcode = v_clean ->> 'postcode', phone = v_clean ->> 'phone',
      email = v_clean ->> 'email'
    where id = p_id
    returning * into v_row;
  exception when unique_violation then
    raise exception 'A practice with that name and postcode already exists.' using errcode = '23505';
  end;

  perform public.write_audit('update', 'practice', p_id::text, 'Practice details updated: ' || array_to_string(v_changed, ', '));
  return public.practice_json(v_row);
end;
$$;

-- ---------------------------------------------------------------------------
-- Referrer notices
-- ---------------------------------------------------------------------------
-- Query: { referrerId, referralId, status, kind, search, sort, desc, offset, limit }
-- Sort fields: createdAt | referrer | patient | type | status | createdBy. Newest first by default.
create or replace function api.notices_page(p_query jsonb default '{}'::jsonb)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_referrer text := nullif(p_query ->> 'referrerId', '');
  v_referral uuid := public.try_uuid(nullif(p_query ->> 'referralId', ''));
  v_status text := nullif(p_query ->> 'status', '');
  v_kind text := nullif(p_query ->> 'kind', '');
  v_raw text := nullif(btrim(left(coalesce(p_query ->> 'search', ''), 100)), '');
  v_name text := nullif(public.normalise_name(v_raw), '');
  v_npat text := case when v_name is null then null else '%' || public.like_escape(v_name) || '%' end;
  v_rpat text := case when v_raw is null then null else '%' || public.like_escape(v_raw) || '%' end;
  v_sort text := coalesce(nullif(p_query ->> 'sort', ''), 'createdAt');
  v_dir text := case when coalesce((p_query ->> 'desc')::boolean, true) then 'desc' else 'asc' end;
  v_limit integer := public.clamp_limit(nullif(p_query ->> 'limit', '')::integer);
  v_offset integer := greatest(0, coalesce(nullif(p_query ->> 'offset', '')::integer, 0));
  v_order text;
  v_result jsonb;
begin
  perform public.require_permission('referral.view');

  -- A referralId that is not a uuid can match nothing, so say so rather than ignore it.
  if nullif(p_query ->> 'referralId', '') is not null and v_referral is null then
    return jsonb_build_object('items', '[]'::jsonb, 'total', 0, 'offset', v_offset, 'limit', v_limit);
  end if;

  v_order := case v_sort
    when 'createdAt' then 'n.created_at @'
    when 'referrer' then 'lower(btrim(rf.first_name || '' '' || rf.last_name)) @ nulls last'
    when 'patient' then 'lower(btrim(r.patient_first_name || '' '' || r.patient_last_name)) @ nulls last'
    when 'type' then 'public.notice_kind_label(n.kind) @'
    when 'status' then 'n.status::text @'
    when 'createdBy' then 'lower(s.name) @ nulls last'
    else null
  end;
  if v_order is null then
    raise exception 'Unknown sort field.' using errcode = '22023';
  end if;
  v_order := replace(v_order, '@', v_dir);

  execute format($q$
    select jsonb_build_object(
      'items', coalesce(jsonb_agg(z.item order by z.rn), '[]'::jsonb),
      'total', coalesce(max(z.total), 0),
      'offset', $7,
      'limit', $8
    )
    from (
      select q.rn, q.total,
             public.notice_json(q.n) || jsonb_build_object(
               'referrerName', q.referrer_name, 'referrerEmail', q.referrer_email, 'practiceName', q.practice_name,
               'patientName', q.patient_name, 'referenceNumber', q.reference_number, 'createdByName', q.created_by_name) as item
      from (
        select n,
               nullif(btrim(rf.first_name || ' ' || rf.last_name), '') as referrer_name,
               rf.email as referrer_email,
               pr.name as practice_name,
               nullif(btrim(r.patient_first_name || ' ' || r.patient_last_name), '') as patient_name,
               r.reference_number,
               s.name as created_by_name,
               count(*) over () as total,
               row_number() over (order by %s, n.id) as rn
        from public.referrer_notifications n
        left join public.referrers rf on rf.id = n.referrer_id
        left join public.practices pr on pr.id = rf.practice_id
        left join public.referrals r on r.id = n.referral_id
        left join public.staff s on s.id = n.created_by
        where ($1::text is null or n.referrer_id = $1)
          and ($2::uuid is null or n.referral_id = $2)
          and ($3::text is null or n.status::text = $3)
          and ($4::text is null or n.kind::text = $4)
          and (($5::text is null and $6::text is null)
               or ($5::text is not null and (public.normalise_name(rf.first_name || ' ' || rf.last_name) like $5
                                              or public.normalise_name(pr.name) like $5
                                              or public.normalise_name(r.patient_first_name || ' ' || r.patient_last_name) like $5))
               or ($6::text is not null and r.reference_number ilike $6))
      ) q
      where q.rn > $7 and q.rn <= $7 + $8
    ) z
  $q$, v_order)
  into v_result
  using v_referrer, v_referral, v_status, v_kind, v_npat, v_rpat, v_offset, v_limit;

  return v_result;
end;
$$;

-- Notices for a referrer or a referral, newest first, capped at 1,000. Query: { referrerId, referralId, status }
create or replace function api.notices_list(p_query jsonb default '{}'::jsonb)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_referrer text := nullif(p_query ->> 'referrerId', '');
  v_referral uuid := public.try_uuid(nullif(p_query ->> 'referralId', ''));
  v_status text := nullif(p_query ->> 'status', '');
begin
  perform public.require_permission('referral.view');
  if nullif(p_query ->> 'referralId', '') is not null and v_referral is null then
    return '[]'::jsonb;
  end if;
  return coalesce((
    select jsonb_agg(public.notice_json(q.n) order by q.rn)
    from (
      select n, row_number() over (order by n.created_at desc, n.id) as rn
      from public.referrer_notifications n
      where (v_referrer is null or n.referrer_id = v_referrer)
        and (v_referral is null or n.referral_id = v_referral)
        and (v_status is null or n.status::text = v_status)
      order by rn
      limit 1000
    ) q
  ), '[]'::jsonb);
end;
$$;

-- Input: { referralId, kind, missingItems, note }. Fails when the referral has no referrer from the master.
create or replace function api.notice_create(p_input jsonb)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_in jsonb := coalesce(p_input, '{}'::jsonb);
  v_referral_id uuid := public.try_uuid(v_in ->> 'referralId');
  v_referrer text;
  v_missing text[];
  v_note text := v_in ->> 'note';
  v_n public.referrer_notifications;
begin
  perform public.require_permission('notice.manage');

  if v_in ->> 'kind' is null or not (v_in ->> 'kind') = any (enum_range(null::public.referrer_notification_kind)::text[]) then
    raise exception 'Choose the type of notice.' using errcode = '22023';
  end if;
  if jsonb_typeof(v_in -> 'missingItems') = 'array' then
    select coalesce(array_agg(btrim(x)) filter (where btrim(x) <> ''), '{}') into v_missing
    from jsonb_array_elements_text(v_in -> 'missingItems') x;
  end if;
  if cardinality(coalesce(v_missing, '{}')) > 30 then
    raise exception 'List 30 missing items or fewer.' using errcode = '22023';
  end if;
  if length(coalesce(v_note, '')) > 2000 then
    raise exception 'Keep the note under 2,000 characters.' using errcode = '22023';
  end if;

  select r.referrer_id into v_referrer from public.referrals r where r.id = v_referral_id;
  if not found then
    raise exception 'That referral could not be found.' using errcode = 'P0002';
  end if;
  if v_referrer is null then
    raise exception 'This referral has no referrer from the referrer master, so there is no one to notify.' using errcode = '22023';
  end if;

  v_n := public.create_notice(v_referrer, v_referral_id, (v_in ->> 'kind')::public.referrer_notification_kind, v_missing, v_note);
  return public.notice_json(v_n);
end;
$$;

-- Marks a notice sent (who, when and the wording as sent) or dismissed. The email itself leaves through the
-- staff member's own mail app, so this only records it.
create or replace function api.notice_update(p_id uuid, p_status text, p_email jsonb default null)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_n public.referrer_notifications;
  v_sent boolean := p_status = 'sent';
begin
  perform public.require_permission('notice.manage');
  if p_status is null or p_status not in ('sent', 'dismissed') then
    raise exception 'Choose sent or dismissed.' using errcode = '22023';
  end if;

  select * into v_n from public.referrer_notifications where id = p_id for update;
  if not found then
    raise exception 'That notification could not be found.' using errcode = 'P0002';
  end if;

  update public.referrer_notifications set
    status = p_status::public.referrer_notification_status,
    sent_at = case when v_sent then now() else null end,
    sent_by = case when v_sent then public.current_staff_id() else null end,
    email_subject = case when v_sent then left(p_email ->> 'subject', 500) else email_subject end,
    email_body = case when v_sent then left(p_email ->> 'body', 10000) else email_body end
  where id = p_id
  returning * into v_n;

  if v_sent then
    perform public.write_audit('notification_sent', 'referrer_notification', p_id::text,
      'Referrer notice marked sent: ' || public.notice_kind_label(v_n.kind));
  else
    perform public.write_audit('update', 'referrer_notification', p_id::text,
      'Referrer notice dismissed: ' || public.notice_kind_label(v_n.kind));
  end if;
  return public.notice_json(v_n);
end;
$$;

-- ---------------------------------------------------------------------------
-- Privileges. Helpers are internal. Only the api functions are for the browser.
-- ---------------------------------------------------------------------------
revoke all on function
  public.immutable_unaccent(text), public.normalise_name(text), public.digits_only(text), public.is_au_phone(text),
  public.is_email(text), public.try_uuid(text), public.notice_kind_label(public.referrer_notification_kind),
  public.referrer_json(public.referrers), public.practice_json(public.practices),
  public.notice_json(public.referrer_notifications),
  public.referrer_clean(jsonb), public.referrer_validate(jsonb, text[]),
  public.practice_clean(jsonb), public.practice_validate(jsonb),
  public.create_notice(text, uuid, public.referrer_notification_kind, text[], text)
  from public, anon, authenticated;

revoke all on function
  api.referrers_search(text, integer), api.referrers_list(jsonb), api.referrer_get(text), api.referrer_types(),
  api.referrer_existing_ids(text[]), api.referrer_history_page(text, jsonb), api.referrer_history_list(text),
  api.referrer_history_stats(text), api.referrer_create(jsonb), api.referrer_update(text, jsonb),
  api.practice_get(uuid), api.practices_search(text, integer), api.practices_list(),
  api.practice_create(jsonb), api.practice_update(uuid, jsonb),
  api.notices_page(jsonb), api.notices_list(jsonb), api.notice_create(jsonb), api.notice_update(uuid, text, jsonb)
  from public, anon;

grant execute on function
  api.referrers_search(text, integer), api.referrers_list(jsonb), api.referrer_get(text), api.referrer_types(),
  api.referrer_existing_ids(text[]), api.referrer_history_page(text, jsonb), api.referrer_history_list(text),
  api.referrer_history_stats(text), api.referrer_create(jsonb), api.referrer_update(text, jsonb),
  api.practice_get(uuid), api.practices_search(text, integer), api.practices_list(),
  api.practice_create(jsonb), api.practice_update(uuid, jsonb),
  api.notices_page(jsonb), api.notices_list(jsonb), api.notice_create(jsonb), api.notice_update(uuid, text, jsonb)
  to authenticated;
