-- 0060_referral_type_owner_stages.sql
-- The All referrals page gets the work queue's filters.
--   ageGroups  list of A, Y, C or none (not set). A referral matches any of them.
--   ownerId    the owner: the assigned person, or when nobody is assigned the person who logged the latest contact.
--   summary    also returns stages: referral counts per cadence step under the other filters (the step filter is ignored).

create or replace function public.referral_filter_args(p jsonb)
returns jsonb
language plpgsql
stable
set search_path = ''
as $$
declare
  v_raw text := nullif(btrim(left(coalesce(p ->> 'search', ''), 100)), '');
  -- Names never hold digits, so a search with digits is a reference or phone search and skips the name match.
  v_name text := case when v_raw ~ '\d' then null else nullif(public.normalise_name(v_raw), '') end;
  v_digits text := nullif(public.digits_only(v_raw), '');
  v_from date := public.try_date(nullif(p ->> 'receivedFrom', ''));
  v_to date := public.try_date(nullif(p ->> 'receivedTo', ''));
  v_cfrom date := public.try_date(nullif(p ->> 'closedFrom', ''));
  v_cto date := public.try_date(nullif(p ->> 'closedTo', ''));
  v_due timestamptz := public.try_timestamptz(nullif(p ->> 'dueBefore', ''));
  v_statuses text[];
  v_steps text[] := public.filter_list(p, 'steps', 'currentStep');
  v_clinics text[] := public.filter_list(p, 'clinicIds', 'clinicId');
  v_orthos text[] := public.filter_list(p, 'orthodontistIds', 'orthodontistId');
  v_assigned uuid := public.try_uuid(nullif(p ->> 'assignedTo', ''));
  v_sources text[] := public.filter_list(p, 'sources', 'source');
  v_flag text := nullif(p ->> 'flag', '');
  v_ages text[] := public.filter_list(p, 'ageGroups', 'ageGroup');
  v_owner uuid := public.try_uuid(nullif(p ->> 'ownerId', ''));
begin
  if coalesce(p, '{}'::jsonb) = 'null'::jsonb or jsonb_typeof(coalesce(p, '{}'::jsonb)) <> 'object' then
    raise exception 'Send the filters as an object.' using errcode = '22023';
  end if;
  if (nullif(p ->> 'receivedFrom', '') is not null and v_from is null) or (nullif(p ->> 'receivedTo', '') is not null and v_to is null) then
    raise exception 'Enter dates as YYYY-MM-DD.' using errcode = '22023';
  end if;
  if (nullif(p ->> 'closedFrom', '') is not null and v_cfrom is null) or (nullif(p ->> 'closedTo', '') is not null and v_cto is null) then
    raise exception 'Enter dates as YYYY-MM-DD.' using errcode = '22023';
  end if;
  if nullif(p ->> 'dueBefore', '') is not null and v_due is null then
    raise exception 'Enter the due time as a date and time.' using errcode = '22023';
  end if;
  if jsonb_typeof(p -> 'statuses') = 'array' and jsonb_array_length(p -> 'statuses') > 0 then
    select array_agg(x) into v_statuses from jsonb_array_elements_text(p -> 'statuses') x;
    if exists (select 1 from unnest(v_statuses) s where s <> all (enum_range(null::public.referral_status)::text[])) then
      raise exception 'Unknown status.' using errcode = '22023';
    end if;
  end if;
  if exists (select 1 from unnest(coalesce(v_steps, '{}')) x where x !~ '^[0-4]$') then
    raise exception 'The cadence step is 0 to 4.' using errcode = '22023';
  end if;
  if exists (select 1 from unnest(coalesce(v_clinics, '{}') || coalesce(v_orthos, '{}')) x where public.try_uuid(x) is null) then
    raise exception 'Choose from the list.' using errcode = '22023';
  end if;
  if nullif(p ->> 'assignedTo', '') is not null and v_assigned is null then
    raise exception 'Choose from the list.' using errcode = '22023';
  end if;
  if exists (select 1 from unnest(coalesce(v_sources, '{}')) x where x <> all (enum_range(null::public.referral_source)::text[])) then
    raise exception 'Unknown source.' using errcode = '22023';
  end if;
  if exists (select 1 from unnest(coalesce(v_ages, '{}')) x where x <> all (array['A', 'Y', 'C', 'none'])) then
    raise exception 'Unknown referral type.' using errcode = '22023';
  end if;
  if nullif(p ->> 'ownerId', '') is not null and v_owner is null then
    raise exception 'Choose from the list.' using errcode = '22023';
  end if;
  if v_flag is not null and v_flag <> all (array['urgent', 'existingPatient', 'sibling', 'hcf', 'languageSupport', 'femaleOrthoRequested']) then
    raise exception 'Unknown flag.' using errcode = '22023';
  end if;

  return jsonb_strip_nulls(jsonb_build_object(
    'namePat', case when v_name is null then null else '%' || public.like_escape(v_name) || '%' end,
    'rawPat', case when v_raw is null then null else '%' || public.like_escape(v_raw) || '%' end,
    'phonePat', case when length(coalesce(v_digits, '')) >= 4 then '%' || v_digits || '%' else null end,
    'statuses', to_jsonb(v_statuses),
    'steps', to_jsonb(v_steps),
    'clinics', (select to_jsonb(array_agg(public.try_uuid(x)::text)) from unnest(v_clinics) x),
    'orthos', (select to_jsonb(array_agg(public.try_uuid(x)::text)) from unnest(v_orthos) x),
    'sources', to_jsonb(v_sources),
    'ages', to_jsonb(v_ages),
    'owner', v_owner,
    'referrer', nullif(p ->> 'referrerId', ''),
    'assigned', v_assigned,
    'flag', v_flag,
    'onlyOpen', case when coalesce((p ->> 'onlyOpen')::boolean, false) then true else null end,
    'from', case when v_from is null then null else (v_from::timestamp at time zone 'Australia/Brisbane') end,
    'to', case when v_to is null then null else ((v_to + 1)::timestamp at time zone 'Australia/Brisbane') end,
    'closedFrom', case when v_cfrom is null then null else (v_cfrom::timestamp at time zone 'Australia/Brisbane') end,
    'closedTo', case when v_cto is null then null else ((v_cto + 1)::timestamp at time zone 'Australia/Brisbane') end,
    'dueBefore', v_due));
end;
$$;

create or replace function public.referral_where()
returns text
language sql
immutable
set search_path = ''
as $w$
  select $f$
    ((($1 ->> 'namePat') is null and ($1 ->> 'rawPat') is null and ($1 ->> 'phonePat') is null)
      or (($1 ->> 'namePat') is not null
          and (r.name_search like ($1 ->> 'namePat') or rf.name_search like ($1 ->> 'namePat')
               or public.normalise_name(r.referrer_text ->> 'name') like ($1 ->> 'namePat')))
      or (($1 ->> 'rawPat') is not null and r.reference_number ilike ($1 ->> 'rawPat'))
      or (($1 ->> 'phonePat') is not null and r.phone like ($1 ->> 'phonePat')))
    and (($1 -> 'statuses') is null or r.status::text = any (select jsonb_array_elements_text($1 -> 'statuses')))
    and (($1 -> 'steps') is null or r.current_step::text = any (select jsonb_array_elements_text($1 -> 'steps')))
    and (($1 -> 'clinics') is null or r.preferred_clinic_id::text = any (select jsonb_array_elements_text($1 -> 'clinics')))
    and (($1 -> 'orthos') is null or r.preferred_orthodontist_id::text = any (select jsonb_array_elements_text($1 -> 'orthos')))
    and (($1 -> 'sources') is null or r.source::text = any (select jsonb_array_elements_text($1 -> 'sources')))
    and (($1 -> 'ages') is null
         or ('none' = any (select jsonb_array_elements_text($1 -> 'ages')) and r.age_group is null)
         or r.age_group::text = any (select jsonb_array_elements_text($1 -> 'ages')))
    and (($1 ->> 'owner') is null
         or coalesce(r.assigned_to, (select ca.staff_id from public.contact_attempts ca where ca.referral_id = r.id order by ca.at desc limit 1)) = ($1 ->> 'owner')::uuid)
    and (($1 ->> 'referrer') is null or r.referrer_id = ($1 ->> 'referrer'))
    and (($1 ->> 'assigned') is null or r.assigned_to = ($1 ->> 'assigned')::uuid)
    and (($1 ->> 'flag') is null or case ($1 ->> 'flag')
           when 'urgent' then r.flag_urgent when 'existingPatient' then r.flag_existing_patient
           when 'sibling' then r.flag_sibling when 'hcf' then r.flag_hcf
           when 'languageSupport' then r.flag_language_support when 'femaleOrthoRequested' then r.flag_female_ortho_requested
           else false end)
    and (($1 ->> 'onlyOpen') is null or r.status = 'new')
    and (($1 ->> 'from') is null or r.received_at >= ($1 ->> 'from')::timestamptz)
    and (($1 ->> 'to') is null or r.received_at < ($1 ->> 'to')::timestamptz)
    and (($1 ->> 'closedFrom') is null or r.closed_at >= ($1 ->> 'closedFrom')::timestamptz)
    and (($1 ->> 'closedTo') is null or r.closed_at < ($1 ->> 'closedTo')::timestamptz)
    and (($1 ->> 'dueBefore') is null or r.next_action_at < ($1 ->> 'dueBefore')::timestamptz)
  $f$
$w$;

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
  v_stages jsonb;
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

  -- Referrals per cadence step for the stage buttons. They ignore the step filter, so each button shows what it would give.
  execute format($q$
    select coalesce(jsonb_object_agg(g.step, g.n), '{}'::jsonb)
    from (
      select r.current_step::text as step, count(*) as n
      from public.referrals r
      left join public.referrers rf on rf.id = r.referrer_id
      where %s
      group by r.current_step
    ) g
  $q$, public.referral_where())
  into v_stages
  using v_args - 'steps';

  return v_result || jsonb_build_object('stages', v_stages);
end;
$$;
