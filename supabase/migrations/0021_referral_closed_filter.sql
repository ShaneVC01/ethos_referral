-- 0021_referral_closed_filter.sql
-- The Do not contact page filters by the day a referral was closed, as every other list filters by the day it was received.
-- The shared filter (public.referral_filter_args and public.referral_where, used by the list, the summary, the CSV export
-- and batch selection) gains two optional keys: closedFrom and closedTo, both YYYY-MM-DD in the clinic calendar,
-- inclusive. A referral with no closed date never matches a closed date filter. Nothing else about the filter changes.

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
  v_step integer;
  v_clinic uuid := public.try_uuid(nullif(p ->> 'clinicId', ''));
  v_ortho uuid := public.try_uuid(nullif(p ->> 'orthodontistId', ''));
  v_assigned uuid := public.try_uuid(nullif(p ->> 'assignedTo', ''));
  v_source text := nullif(p ->> 'source', '');
  v_flag text := nullif(p ->> 'flag', '');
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
  if nullif(p ->> 'currentStep', '') is not null then
    if (p ->> 'currentStep') !~ '^[0-4]$' then
      raise exception 'The cadence step is 0 to 4.' using errcode = '22023';
    end if;
    v_step := (p ->> 'currentStep')::integer;
  end if;
  if (nullif(p ->> 'clinicId', '') is not null and v_clinic is null)
     or (nullif(p ->> 'orthodontistId', '') is not null and v_ortho is null)
     or (nullif(p ->> 'assignedTo', '') is not null and v_assigned is null) then
    raise exception 'Choose from the list.' using errcode = '22023';
  end if;
  if v_source is not null and v_source <> all (enum_range(null::public.referral_source)::text[]) then
    raise exception 'Unknown source.' using errcode = '22023';
  end if;
  if v_flag is not null and v_flag <> all (array['urgent', 'existingPatient', 'sibling', 'hcf', 'languageSupport', 'femaleOrthoRequested']) then
    raise exception 'Unknown flag.' using errcode = '22023';
  end if;

  return jsonb_strip_nulls(jsonb_build_object(
    'namePat', case when v_name is null then null else '%' || public.like_escape(v_name) || '%' end,
    'rawPat', case when v_raw is null then null else '%' || public.like_escape(v_raw) || '%' end,
    'phonePat', case when length(coalesce(v_digits, '')) >= 4 then '%' || v_digits || '%' else null end,
    'statuses', to_jsonb(v_statuses),
    'step', v_step,
    'clinic', v_clinic,
    'ortho', v_ortho,
    'source', v_source,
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
    and (($1 ->> 'step') is null or r.current_step = ($1 ->> 'step')::integer)
    and (($1 ->> 'clinic') is null or r.preferred_clinic_id = ($1 ->> 'clinic')::uuid)
    and (($1 ->> 'ortho') is null or r.preferred_orthodontist_id = ($1 ->> 'ortho')::uuid)
    and (($1 ->> 'source') is null or r.source::text = ($1 ->> 'source'))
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
