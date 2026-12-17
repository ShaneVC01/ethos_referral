-- 0067_language_note_urgent_filter.sql
-- 1. The language a patient needs. The public form and the staff form ask for it when language support is ticked, but only the
--    tick was stored. It now has its own column, shown on the referral, and api.referral_set_language sets or clears it.
--    Referrals received before this change have the tick but not the language: it was never saved, so it cannot be recovered.
-- 2. The work queue gets an "urgent only" filter (urgentOnly), the same as the Show urgent switch on All referrals, which
--    already used the flag filter.

alter table public.referrals add column if not exists language_note text;


create or replace function public.referral_json(r public.referrals)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object(
    'id', r.id, 'referenceNumber', r.reference_number, 'receivedAt', r.received_at, 'source', r.source,
    'submissionType', r.submission_type, 'patientFirstName', r.patient_first_name, 'patientLastName', r.patient_last_name,
    'dob', r.dob, 'ageGroup', r.age_group, 'ageGroupOverridden', r.age_group_overridden, 'phone', r.phone,
    'contactPerson', r.contact_person, 'email', r.email, 'address', r.address,
    'preferredClinicId', r.preferred_clinic_id, 'preferredClinicIsNearest', r.preferred_clinic_is_nearest,
    'preferredOrthodontistId', r.preferred_orthodontist_id,
    'preferredOrthodontistIsNextAvailable', r.preferred_orthodontist_is_next_available,
    'referrerId', r.referrer_id,
    'referrerText', case when r.referrer_text is null then null else jsonb_build_object(
      'name', coalesce(r.referrer_text ->> 'name', ''), 'address', r.referrer_text ->> 'address',
      'phone', r.referrer_text ->> 'phone', 'email', r.referrer_text ->> 'email') end,
    'comments', r.comments,
    'flags', jsonb_build_object(
      'urgent', r.flag_urgent, 'existingPatient', r.flag_existing_patient, 'sibling', r.flag_sibling,
      'hcf', r.flag_hcf, 'languageSupport', r.flag_language_support, 'femaleOrthoRequested', r.flag_female_ortho_requested),
    'urgentReason', r.urgent_reason, 'languageNote', r.language_note, 'edgePatientId', r.edge_patient_id, 'bookedAt', r.booked_at, 'status', r.status,
    'currentStep', r.current_step, 'nextActionAt', r.next_action_at, 'assignedTo', r.assigned_to,
    'refReturnedAt', r.ref_returned_at, 'closedReason', r.closed_reason, 'closedAt', r.closed_at,
    'dedupeKey', r.dedupe_key,
    'importRef', case when r.import_batch_id is null then null
                      else jsonb_build_object('batchId', r.import_batch_id, 'sheet', coalesce(r.import_sheet, ''), 'row', coalesce(r.import_row, 0)) end,
    'createdAt', r.created_at, 'createdBy', r.created_by, 'updatedAt', r.updated_at)
$$;

create or replace function public.referral_clean_input(p jsonb)
returns jsonb
language plpgsql
stable
set search_path = ''
as $$
declare
  v_first text := btrim(coalesce(p ->> 'patientFirstName', ''));
  v_last text := btrim(coalesce(p ->> 'patientLastName', ''));
  v_dob_text text := nullif(btrim(p ->> 'dob'), '');
  v_dob date := public.try_date(nullif(btrim(p ->> 'dob'), ''));
  v_received timestamptz := coalesce(public.try_timestamptz(nullif(p ->> 'receivedAt', '')), now());
  v_source text := coalesce(p ->> 'source', '');
  v_sub text := coalesce(nullif(p ->> 'submissionType', ''), 'new_appointment');
  v_age text := nullif(p ->> 'ageGroup', '');
  v_clinic text := nullif(btrim(p ->> 'preferredClinicId'), '');
  v_ortho text := nullif(btrim(p ->> 'preferredOrthodontistId'), '');
  v_referrer text := nullif(btrim(p ->> 'referrerId'), '');
  v_text jsonb := p -> 'referrerText';
  v_flags jsonb := coalesce(p -> 'flags', '{}'::jsonb);
begin
  if jsonb_typeof(p) <> 'object' then
    raise exception 'Send the referral as an object.' using errcode = '22023';
  end if;
  if nullif(p ->> 'receivedAt', '') is not null and public.try_timestamptz(nullif(p ->> 'receivedAt', '')) is null then
    raise exception 'Enter the date the referral was received.' using errcode = '22023';
  end if;
  if v_first = '' then raise exception 'Enter the first name.' using errcode = '22023'; end if;
  if v_last = '' then raise exception 'Enter the last name.' using errcode = '22023'; end if;
  if v_dob_text is not null and v_dob is null then
    raise exception 'Enter the date of birth as DD/MM/YYYY.' using errcode = '22023';
  end if;
  if v_dob is not null and v_dob > public.brisbane_day(now()) then
    raise exception 'The date of birth cannot be in the future.' using errcode = '22023';
  end if;
  if v_source <> all (enum_range(null::public.referral_source)::text[]) then
    raise exception 'Choose where the referral came from.' using errcode = '22023';
  end if;
  if v_sub <> all (enum_range(null::public.submission_type)::text[]) then
    raise exception 'Choose the type of submission.' using errcode = '22023';
  end if;
  if v_age is not null and v_age <> all (array['A', 'Y', 'C']) then
    raise exception 'The age group is A, Y or C.' using errcode = '22023';
  end if;
  if v_clinic is not null and not exists (select 1 from public.clinics where id = public.try_uuid(v_clinic)) then
    raise exception 'Choose a clinic from the list.' using errcode = '22023';
  end if;
  if v_ortho is not null and not exists (select 1 from public.orthodontists where id = public.try_uuid(v_ortho)) then
    raise exception 'Choose an orthodontist from the list.' using errcode = '22023';
  end if;
  if v_referrer is not null and not exists (select 1 from public.referrers where id = v_referrer) then
    raise exception 'That referrer is not in the Referrer Master. Search for them again.' using errcode = '22023';
  end if;

  return jsonb_build_object(
    'receivedAt', v_received,
    'source', v_source,
    'submissionType', v_sub,
    'patientFirstName', v_first,
    'patientLastName', v_last,
    'dob', v_dob,
    'ageGroup', v_age,
    'phone', public.digits_only(p ->> 'phone'),
    'contactPerson', nullif(btrim(p ->> 'contactPerson'), ''),
    'email', nullif(btrim(p ->> 'email'), ''),
    'address', nullif(btrim(p ->> 'address'), ''),
    'preferredClinicId', v_clinic,
    'preferredClinicIsNearest', coalesce((p ->> 'preferredClinicIsNearest')::boolean, false) and v_clinic is null,
    'preferredOrthodontistId', v_ortho,
    'preferredOrthodontistIsNextAvailable', coalesce((p ->> 'preferredOrthodontistIsNextAvailable')::boolean, false) and v_ortho is null,
    'referrerId', v_referrer,
    'referrerText', case
      when v_referrer is null and jsonb_typeof(v_text) = 'object' and btrim(coalesce(v_text ->> 'name', '')) <> ''
      then jsonb_build_object('name', btrim(v_text ->> 'name'), 'address', nullif(btrim(v_text ->> 'address'), ''),
                              'phone', nullif(btrim(v_text ->> 'phone'), ''), 'email', nullif(btrim(v_text ->> 'email'), ''))
      else null end,
    'comments', nullif(btrim(p ->> 'comments'), ''),
    'urgent', coalesce((v_flags ->> 'urgent')::boolean, false),
    'urgentReason', nullif(btrim(p ->> 'urgentReason'), ''),
    'languageNote', nullif(left(btrim(p ->> 'languageNote'), 60), ''),
    'existingPatient', coalesce((v_flags ->> 'existingPatient')::boolean, false),
    'sibling', coalesce((v_flags ->> 'sibling')::boolean, false),
    'hcf', coalesce((v_flags ->> 'hcf')::boolean, false),
    'languageSupport', coalesce((v_flags ->> 'languageSupport')::boolean, false),
    'femaleOrthoRequested', coalesce((v_flags ->> 'femaleOrthoRequested')::boolean, false));
end;
$$;

create or replace function public.insert_referral(
  p_clean jsonb,
  p_status public.referral_status,
  p_step integer,
  p_edge text,
  p_booked_at timestamptz,
  p_closed_reason public.closed_reason,
  p_comments text
)
returns public.referrals
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_received timestamptz := (p_clean ->> 'receivedAt')::timestamptz;
  v_dob date := (p_clean ->> 'dob')::date;
  v_override public.age_group := (p_clean ->> 'ageGroup')::public.age_group;
  v_row public.referrals;
begin
  insert into public.referrals (
    received_at, source, submission_type, patient_first_name, patient_last_name, dob, age_group, age_group_overridden,
    phone, contact_person, email, address, preferred_clinic_id, preferred_clinic_is_nearest, preferred_orthodontist_id,
    preferred_orthodontist_is_next_available, referrer_id, referrer_text, comments, flag_urgent, urgent_reason,
    flag_existing_patient, flag_sibling, flag_hcf, flag_language_support, language_note, flag_female_ortho_requested,
    status, current_step, edge_patient_id, booked_at, closed_reason, closed_at, next_action_at, dedupe_key, created_by)
  values (
    v_received, (p_clean ->> 'source')::public.referral_source, (p_clean ->> 'submissionType')::public.submission_type,
    p_clean ->> 'patientFirstName', p_clean ->> 'patientLastName', v_dob,
    coalesce(v_override, public.derive_age_group(v_dob, v_received)), v_override is not null,
    p_clean ->> 'phone', p_clean ->> 'contactPerson', p_clean ->> 'email', p_clean ->> 'address',
    public.try_uuid(p_clean ->> 'preferredClinicId'), (p_clean ->> 'preferredClinicIsNearest')::boolean,
    public.try_uuid(p_clean ->> 'preferredOrthodontistId'), (p_clean ->> 'preferredOrthodontistIsNextAvailable')::boolean,
    p_clean ->> 'referrerId', p_clean -> 'referrerText', coalesce(p_comments, p_clean ->> 'comments'),
    (p_clean ->> 'urgent')::boolean, case when (p_clean ->> 'urgent')::boolean then p_clean ->> 'urgentReason' end,
    (p_clean ->> 'existingPatient')::boolean, (p_clean ->> 'sibling')::boolean, (p_clean ->> 'hcf')::boolean,
    (p_clean ->> 'languageSupport')::boolean, case when (p_clean ->> 'languageSupport')::boolean then p_clean ->> 'languageNote' end,
    (p_clean ->> 'femaleOrthoRequested')::boolean,
    p_status, p_step, p_edge, p_booked_at, p_closed_reason, case when p_closed_reason is null then null else now() end,
    public.next_action_for(p_status, p_closed_reason, p_step, v_received),
    public.dedupe_key(p_clean ->> 'patientFirstName', p_clean ->> 'patientLastName', p_clean ->> 'phone', v_dob),
    public.current_staff_id())
  returning * into v_row;
  return v_row;
end;
$$;

create or replace function internal.public_referral_create(p jsonb)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_pat jsonb := p -> 'patient';
  v_pref jsonb := p -> 'preferences';
  v_ref jsonb := p -> 'referrer';
  v_clinic text := nullif(v_pref ->> 'clinicId', '');
  v_ortho text := nullif(v_pref ->> 'orthodontistId', '');
  v_nearest boolean := coalesce(v_clinic = 'nearest', false);
  v_next boolean := coalesce(v_ortho = 'next_available', false);
  v_urgent text := nullif(btrim(v_pref ->> 'urgentReason'), '');
  v_language text := nullif(btrim(v_pref ->> 'interpreterLanguage'), '');
  v_guardian text := nullif(btrim(v_pat ->> 'guardianName'), '');
  -- The referrer is a person (first and last name, as on the website form) at a practice. The name is what the staff screens
  -- show and what links to the Referrer Master. The practice name leads the address line. Older payloads (practiceName and
  -- address only) still work.
  v_ref_name text := coalesce(nullif(btrim(concat_ws(' ', v_ref ->> 'firstName', v_ref ->> 'lastName')), ''), nullif(btrim(v_ref ->> 'practiceName'), ''));
  v_ref_address text := coalesce(nullif(concat_ws(', ', case when nullif(btrim(concat_ws(' ', v_ref ->> 'firstName', v_ref ->> 'lastName')), '') is not null then nullif(btrim(v_ref ->> 'practiceName'), '') end, nullif(btrim(v_ref ->> 'street'), ''), nullif(btrim(v_ref ->> 'suburb'), '')), ''), v_ref ->> 'address');
  v_referral_date date := public.try_date(nullif(p ->> 'referralDate', ''));
  v_today date := public.brisbane_day(now());
  v_received text;
  v_match text;
  v_key text;
  v_dupe boolean;
  v_comments text;
  v_clean jsonb;
  v_row public.referrals;
begin
  if jsonb_typeof(p) <> 'object' or jsonb_typeof(v_pat) <> 'object' or jsonb_typeof(v_pref) <> 'object' then
    raise exception 'The form details are missing.' using errcode = '22023';
  end if;
  if (p ->> 'consent') is distinct from 'true' then
    raise exception 'Consent is required.' using errcode = '22023';
  end if;
  if (p ->> 'submitter') <> all (array['practice', 'patient']) then
    raise exception 'Choose who is sending the referral.' using errcode = '22023';
  end if;
  if coalesce(v_pat ->> 'mobile', '') !~ '^04\d{8}$' then
    raise exception 'Enter an Australian mobile number.' using errcode = '22023';
  end if;
  if p ->> 'submitter' = 'practice' then
    if nullif(btrim(v_pref ->> 'comments'), '') is null then raise exception 'Tell us why you are referring this patient.' using errcode = '22023'; end if;
    -- The date of the referral may be earlier than today but never in the future, and not more than a year back.
    if nullif(p ->> 'referralDate', '') is not null and (v_referral_date is null or v_referral_date > v_today or v_referral_date < v_today - 365) then
      raise exception 'Check the date of the referral.' using errcode = '22023';
    end if;
    -- Today keeps the real time of receipt. An earlier day is held at midday Brisbane time.
    if v_referral_date is not null and v_referral_date < v_today then v_received := to_char(v_referral_date, 'YYYY-MM-DD') || ' 12:00:00+10'; end if;
  end if;
  if p ->> 'submitter' = 'patient' then
    if v_nearest then raise exception 'Select the nearest branch.' using errcode = '22023'; end if;
    if nullif(btrim(v_pat ->> 'email'), '') is null then raise exception 'Enter an email address.' using errcode = '22023'; end if;
    if nullif(btrim(v_pref ->> 'comments'), '') is null then raise exception 'Tell us how we can help.' using errcode = '22023'; end if;
  end if;
  -- A choice that is not a real, active clinic or orthodontist is refused rather than quietly dropped.
  if not v_nearest and not exists (select 1 from public.clinics c where c.id = public.try_uuid(v_clinic) and c.active) then
    raise exception 'Choose a clinic from the list.' using errcode = '22023';
  end if;
  if not v_next and not exists (select 1 from public.orthodontists o where o.id = public.try_uuid(v_ortho) and o.active) then
    raise exception 'Choose an orthodontist from the list.' using errcode = '22023';
  end if;
  -- A flood guard behind Turnstile: far more public referrals than the clinics ever get in ten minutes.
  if (select count(*) from public.referrals r where r.source = 'ethos_online' and r.created_at > now() - interval '10 minutes') >= 100 then
    raise exception 'The form is busy. Try again in a few minutes.' using errcode = '53300';
  end if;

  v_key := public.dedupe_key(v_pat ->> 'firstName', v_pat ->> 'lastName', v_pat ->> 'mobile', public.try_date(v_pat ->> 'dob'));
  v_dupe := exists (select 1 from public.referrals r where r.dedupe_key = v_key and r.received_at > now() - interval '90 days');

  v_comments := nullif(concat_ws(E'\n',
    nullif(btrim(v_pref ->> 'comments'), ''),
    case when v_urgent is not null then 'Urgent: ' || v_urgent end,
    case when v_guardian is not null then 'Guardian: ' || v_guardian end,
    case when v_dupe then 'Possible duplicate of an existing referral. Check before contacting.' end), '');

  -- A referrer who is clearly in the Referrer Master is linked at once and silently. Anyone else is kept as the typed
  -- details, for staff to match or add from the referral.
  v_match := case when jsonb_typeof(v_ref) = 'object'
                  then public.match_referrer(v_ref ->> 'firstName', v_ref ->> 'lastName', v_ref ->> 'email', v_ref ->> 'phone', v_ref ->> 'practiceName') end;

  v_clean := public.referral_clean_input(jsonb_build_object(
    'source', 'ethos_online',
    'receivedAt', v_received,
    'submissionType', case when p ->> 'submitter' = 'practice' then 'referring_patient' else 'new_appointment' end,
    'patientFirstName', v_pat ->> 'firstName',
    'patientLastName', v_pat ->> 'lastName',
    'dob', v_pat ->> 'dob',
    'phone', v_pat ->> 'mobile',
    'contactPerson', v_guardian,
    'email', v_pat ->> 'email',
    'address', nullif(btrim(concat_ws(' ', nullif(concat_ws(', ', nullif(btrim(v_pat ->> 'street'), ''), nullif(btrim(v_pat ->> 'suburb'), '')), ''), nullif(btrim(v_pat ->> 'postcode'), ''))), ''),
    'preferredClinicId', case when v_nearest then null else v_clinic end,
    'preferredClinicIsNearest', v_nearest,
    'preferredOrthodontistId', case when v_next then null else v_ortho end,
    'preferredOrthodontistIsNextAvailable', v_next,
    'referrerId', v_match,
    'referrerText', case when jsonb_typeof(v_ref) = 'object'
                         then jsonb_build_object('name', v_ref_name, 'address', v_ref_address, 'phone', v_ref ->> 'phone', 'email', v_ref ->> 'email') end,
    'comments', v_comments,
    'flags', jsonb_build_object('urgent', v_urgent is not null, 'languageSupport', v_language is not null,
                                'femaleOrthoRequested', coalesce((v_pref ->> 'femaleOrthodontist')::boolean, false))) ||
    jsonb_build_object('urgentReason', v_urgent, 'languageNote', v_language));

  v_row := public.insert_referral(v_clean, 'new', 0, null, null, null, v_comments);
  insert into public.audit_log (actor_id, actor_name, action, entity_type, entity_id, summary)
  values (null, 'Public form', 'create', 'referral', v_row.id::text,
          'Referral ' || v_row.reference_number || ' received from the public form' || case when v_dupe then ', flagged as a possible duplicate' else '' end ||
          case when v_match is not null then ', linked to referrer ' || v_match else '' end);

  return jsonb_build_object('id', v_row.id, 'reference', v_row.reference_number);
end;
$$;

create or replace function api.referral_set_language(p_id uuid, p_language text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_language text := nullif(left(btrim(coalesce(p_language, '')), 60), '');
  v_row public.referrals;
begin
  perform public.require_permission('referral.edit');
  update public.referrals set flag_language_support = v_language is not null, language_note = v_language
  where id = p_id
  returning * into v_row;
  if not found then
    raise exception 'That referral could not be found.' using errcode = 'P0002';
  end if;
  perform public.write_audit('update', 'referral', p_id::text,
    case when v_language is null then 'Language support cleared' else 'Language support set: ' || v_language end);
  return public.referral_json(v_row);
end;
$$;

revoke all on function api.referral_set_language(uuid, text) from public, anon;
grant execute on function api.referral_set_language(uuid, text) to authenticated;


create or replace function api.queue_page(p_query jsonb default '{}'::jsonb)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_group text := coalesce(nullif(p_query ->> 'group', ''), 'all');
  v_step integer;
  v_owner uuid := public.try_uuid(nullif(p_query ->> 'ownerId', ''));
  v_raw text := nullif(btrim(left(coalesce(p_query ->> 'search', ''), 100)), '');
  v_name text := case when v_raw ~ '\d' then null else nullif(public.normalise_name(v_raw), '') end;
  v_npat text := case when v_name is null then null else '%' || public.like_escape(v_name) || '%' end;
  v_rpat text := case when v_raw is null then null else '%' || public.like_escape(v_raw) || '%' end;
  v_digits text := nullif(public.digits_only(v_raw), '');
  v_ppat text := case when length(coalesce(v_digits, '')) >= 4 then '%' || v_digits || '%' else null end;
  v_age text[] := public.filter_list(p_query, 'ageGroups', 'ageGroup');
  v_clinic uuid[];
  v_recv date := public.try_date(nullif(p_query ->> 'receivedOn', ''));
  v_month text := nullif(p_query ->> 'receivedMonth', '');
  v_mfrom date;
  v_mto date;
  v_ortho uuid[];
  v_source text[] := public.filter_list(p_query, 'sources', 'source');
  v_urgent boolean := coalesce(p_query ->> 'urgentOnly', '') = 'true';
  v_as_of timestamptz := coalesce(public.try_timestamptz(nullif(p_query ->> 'asOf', '')), now());
  v_cutover date;
  v_filters boolean;
  v_sort text := nullif(p_query ->> 'sort', '');
  v_dir text := case when coalesce((p_query ->> 'desc')::boolean, false) then 'desc' else 'asc' end;
  v_limit integer := public.clamp_limit(nullif(p_query ->> 'limit', '')::integer);
  v_offset integer := greatest(0, coalesce(nullif(p_query ->> 'offset', '')::integer, 0));
  v_order text;
  v_result jsonb;
begin
  perform public.require_permission('referral.view');

  if v_group <> all (array['all', 'urgent', 'overdue', 'today', 'replies', 'sms_failed', 'to_call', 'upcoming', 'backlog']) then
    raise exception 'Unknown queue tab.' using errcode = '22023';
  end if;
  if nullif(p_query ->> 'step', '') is not null then
    if (p_query ->> 'step') !~ '^[0-3]$' then
      raise exception 'The cadence step is 0 to 3.' using errcode = '22023';
    end if;
    v_step := (p_query ->> 'step')::integer;
  end if;
  if nullif(p_query ->> 'ownerId', '') is not null and v_owner is null then
    raise exception 'Choose an owner from the list.' using errcode = '22023';
  end if;
  if nullif(p_query ->> 'asOf', '') is not null and public.try_timestamptz(nullif(p_query ->> 'asOf', '')) is null then
    raise exception 'Enter the queue time as a date and time.' using errcode = '22023';
  end if;

  if exists (select 1 from unnest(coalesce(v_age, '{}')) x where x <> all (array['A', 'Y', 'C', 'none'])) then
    raise exception 'Choose a type from the list.' using errcode = '22023';
  end if;
  if exists (select 1 from unnest(coalesce(public.filter_list(p_query, 'clinicIds', 'clinicId'), '{}')) x where public.try_uuid(x) is null) then
    raise exception 'Choose a practice from the list.' using errcode = '22023';
  end if;
  v_clinic := (select array_agg(public.try_uuid(x)) from unnest(public.filter_list(p_query, 'clinicIds', 'clinicId')) x);
  if nullif(p_query ->> 'receivedOn', '') is not null and v_recv is null then
    raise exception 'Enter the received date as YYYY-MM-DD.' using errcode = '22023';
  end if;
  if v_month is not null then
    if v_month !~ '^\d{4}-(0[1-9]|1[0-2])$' then
      raise exception 'Enter the received month as YYYY-MM.' using errcode = '22023';
    end if;
    v_mfrom := (v_month || '-01')::date;
    v_mto := (v_mfrom + interval '1 month - 1 day')::date;
  end if;
  if exists (select 1 from unnest(coalesce(public.filter_list(p_query, 'orthodontistIds', 'orthodontistId'), '{}')) x where public.try_uuid(x) is null) then
    raise exception 'Choose an orthodontist from the list.' using errcode = '22023';
  end if;
  v_ortho := (select array_agg(public.try_uuid(x)) from unnest(public.filter_list(p_query, 'orthodontistIds', 'orthodontistId')) x);

  if exists (select 1 from unnest(coalesce(v_source, '{}')) x where x <> all (enum_range(null::public.referral_source)::text[])) then
    raise exception 'Choose a source from the list.' using errcode = '22023';
  end if;

  v_order := case
    when v_sort is null then null
    when v_sort = 'patient' then 'lower((s.ref_row).patient_last_name || '' '' || (s.ref_row).patient_first_name) @ nulls last'
    when v_sort = 'type' then '(s.ref_row).age_group::text @ nulls last'
    when v_sort = 'loc' then 'lower(s.clinic_code) @ nulls last'
    when v_sort = 'referrer' then 'lower(s.referrer_name) @ nulls last'
    when v_sort = 'source' then '(s.ref_row).source::text @ nulls last'
    when v_sort = 'received' then '(s.ref_row).received_at @ nulls last'
    when v_sort = 'sms' then '(case when s.text_status is null then ''Not sent'' when s.text_status = ''failed'' then ''SMS failed'' when s.text_status = ''delivered'' then ''SMS delivered'' else ''Sent'' end) @'
    when v_sort = 'progress' then '(s.ref_row).current_step @ nulls last'
    when v_sort = 'next' then 's.due_at @ nulls last'
    when v_sort = 'due' then 's.due_at @ nulls last'
    when v_sort = 'owner' then 'lower(s.owner_initials) @ nulls last'
    else 'unknown'
  end;
  if v_order = 'unknown' then
    raise exception 'Unknown sort field.' using errcode = '22023';
  end if;
  v_order := coalesce(replace(v_order, '@', v_dir),
    '(s.kind = ''upcoming''), array_position(array[''urgent'', ''to_call'', ''sms_book'', ''ready'', ''sms_failed'', ''sms_reply'', ''verify'', ''coax_due'', ''call_day1'', ''call_day14'', ''call_final'', ''backlog''], s.bucket), s.overdue desc, s.due_at nulls last');

  select queue_cutover_date into v_cutover from public.app_settings where id = 'default';
  v_filters := v_step is not null or v_owner is not null or v_raw is not null or v_age is not null or v_clinic is not null or v_recv is not null or v_month is not null or v_ortho is not null or v_source is not null or v_urgent;

  execute format($q$
    with items as (select * from public.queue_items($1, $2)),
    rowset as (
      select i.key, i.kind, i.bucket, i.reason, i.action, i.due_at, i.overdue, i.step, i.referral_id,
             r as ref_row,
             coalesce(nullif(btrim(rf.first_name || ' ' || rf.last_name), ''), nullif(btrim(r.referrer_text ->> 'name'), '')) as referrer_name,
             rf.name_search as rf_name_search, public.normalise_name(r.referrer_text ->> 'name') as rf_text_name,
             pr.name as practice_name, c.name as clinic_name, c.code as clinic_code, o.full_name as ortho_name,
             sa.initials as assigned_initials, lt.text_json, lt.text_status,
             coalesce(r.assigned_to, lc.staff_id) as owner_id, os.initials as owner_initials
      from items i
      left join public.referrals r on r.id = i.referral_id
      left join public.referrers rf on rf.id = r.referrer_id
      left join public.practices pr on pr.id = rf.practice_id
      left join public.clinics c on c.id = r.preferred_clinic_id
      left join public.orthodontists o on o.id = r.preferred_orthodontist_id
      left join public.staff sa on sa.id = r.assigned_to
      left join lateral (
        select public.sms_json(m) as text_json, m.status::text as text_status
        from public.sms_messages m where m.referral_id = r.id and m.direction = 'outbound'
        order by m.created_at desc limit 1) lt on true
      left join lateral (
        select ca.staff_id from public.contact_attempts ca where ca.referral_id = r.id order by ca.at desc limit 1) lc on true
      left join public.staff os on os.id = coalesce(r.assigned_to, lc.staff_id)
    ),
    ranked as (
      select s.*,
             case when s.kind in ('item', 'upcoming') and s.referral_id is not null then
               row_number() over (
                 partition by s.referral_id, (s.kind in ('item', 'upcoming'))
                 order by case when s.kind = 'upcoming' then 7
                               when s.bucket in ('coax_due', 'call_day1', 'call_day14', 'call_final') then 1
                               when s.bucket = 'urgent' then 2 when s.bucket in ('sms_book', 'sms_reply') then 3
                               when s.bucket = 'ready' then 4 when s.bucket = 'verify' then 5 else 6 end, s.key)
             end as rk
      from rowset s
    ),
    flagged as (
      select s.*,
             (s.kind in ('item', 'upcoming') and (s.referral_id is null or s.rk = 1)) as g_all,
             (s.kind = 'item' and s.bucket = 'urgent') as g_urgent,
             (s.kind = 'item' and s.overdue) as g_overdue,
             (s.kind = 'item' and not s.overdue and s.due_at is not null and s.bucket in ('coax_due', 'call_day1', 'call_day14', 'call_final')) as g_today,
             (s.kind = 'item' and s.bucket in ('sms_book', 'sms_reply')) as g_replies,
             (s.kind = 'item' and s.bucket = 'sms_failed') as g_sms_failed,
             (s.kind = 'to_call') as g_to_call,
             (s.kind = 'upcoming') as g_upcoming,
             (s.kind = 'backlog') as g_backlog,
             ($5::uuid is null or s.owner_id = $5) as owner_ok,
             (($6::text is null and $7::text is null and $11::text is null)
              or (s.referral_id is not null
                  and (($6::text is not null and ((s.ref_row).name_search like $6 or s.rf_name_search like $6 or s.rf_text_name like $6))
                       or ($7::text is not null and (s.ref_row).reference_number ilike $7)
                       or ($11::text is not null and (s.ref_row).phone like $11)))) as search_ok,
             (($12::text[] is null or (s.referral_id is not null
                  and (('none' = any ($12) and (s.ref_row).age_group is null) or (s.ref_row).age_group::text = any ($12))))
              and ($13::uuid[] is null or (s.referral_id is not null and (s.ref_row).preferred_clinic_id = any ($13)))
              and ($14::date is null or (s.referral_id is not null and public.brisbane_day((s.ref_row).received_at) = $14))
              and ($15::date is null or (s.referral_id is not null and public.brisbane_day((s.ref_row).received_at) between $15 and $16))
              and ($17::uuid[] is null or (s.referral_id is not null and (s.ref_row).preferred_orthodontist_id = any ($17)))
              and ($18::text[] is null or (s.referral_id is not null and (s.ref_row).source::text = any ($18)))
              and (not $19::boolean or (s.referral_id is not null and (s.ref_row).flag_urgent))) as attr_ok,
             ($4::integer is null or s.step = $4) as step_ok
      from ranked s
    ),
    sel as (
      select f.*,
             case $3 when 'all' then f.g_all when 'urgent' then f.g_urgent when 'overdue' then f.g_overdue
                     when 'today' then f.g_today when 'replies' then f.g_replies when 'sms_failed' then f.g_sms_failed
                     when 'to_call' then f.g_to_call when 'upcoming' then f.g_upcoming else f.g_backlog end as in_group
      from flagged f
    )
    select jsonb_build_object(
      'items', coalesce((
        select jsonb_agg(z.item order by z.rn)
        from (
          select q.rn,
                 jsonb_build_object(
                   'key', q.key, 'bucket', q.bucket, 'reason', q.reason, 'action', q.action, 'dueAt', q.due_at,
                   'overdue', q.overdue, 'step', q.step,
                   'referral', case when q.referral_id is null then null
                                    else public.referral_json(q.ref_row) || jsonb_build_object(
                                      'referrerName', q.referrer_name, 'practiceName', q.practice_name, 'clinicName', q.clinic_name,
                                      'orthodontistName', q.ortho_name, 'ownerInitials', q.assigned_initials) end,
                   'latestText', q.text_json, 'ownerId', q.owner_id, 'ownerInitials', q.owner_initials) as item
          from (
            select s.*, row_number() over (order by %s, s.key) as rn
            from sel s
            where s.in_group and s.owner_ok and s.search_ok and s.attr_ok and s.step_ok
          ) q
          where q.rn > $9 and q.rn <= $9 + $10
        ) z), '[]'::jsonb),
      'total', (select count(*) from sel s where s.in_group and s.owner_ok and s.search_ok and s.attr_ok and s.step_ok),
      'offset', $9,
      'limit', $10,
      'counts', (select jsonb_build_object(
          'all', count(*) filter (where f.g_all and (not $8 or (f.owner_ok and f.search_ok and f.attr_ok and f.step_ok))),
          'urgent', count(*) filter (where f.g_urgent and (not $8 or (f.owner_ok and f.search_ok and f.attr_ok and f.step_ok))),
          'overdue', count(*) filter (where f.g_overdue and (not $8 or (f.owner_ok and f.search_ok and f.attr_ok and f.step_ok))),
          'today', count(*) filter (where f.g_today and (not $8 or (f.owner_ok and f.search_ok and f.attr_ok and f.step_ok))),
          'replies', count(*) filter (where f.g_replies and (not $8 or (f.owner_ok and f.search_ok and f.attr_ok and f.step_ok))),
          'sms_failed', count(*) filter (where f.g_sms_failed and (not $8 or (f.owner_ok and f.search_ok and f.attr_ok and f.step_ok))),
          'to_call', count(*) filter (where f.g_to_call and (not $8 or (f.owner_ok and f.search_ok and f.attr_ok and f.step_ok))),
          'upcoming', count(*) filter (where f.g_upcoming and (not $8 or (f.owner_ok and f.search_ok and f.attr_ok and f.step_ok))),
          'backlog', count(*) filter (where f.g_backlog and (not $8 or (f.owner_ok and f.search_ok and f.attr_ok and f.step_ok))),
          'open', (select count(*) from public.referrals x where x.closed_reason is null and not public.status_is_closed(x.status)))
        from flagged f),
      'stageCounts', (select jsonb_build_object(
          'all', count(*) filter (where s.in_group and s.owner_ok and s.search_ok and s.attr_ok),
          '0', count(*) filter (where s.in_group and s.owner_ok and s.search_ok and s.attr_ok and s.step = 0),
          '1', count(*) filter (where s.in_group and s.owner_ok and s.search_ok and s.attr_ok and s.step = 1),
          '2', count(*) filter (where s.in_group and s.owner_ok and s.search_ok and s.attr_ok and s.step = 2),
          '3', count(*) filter (where s.in_group and s.owner_ok and s.search_ok and s.attr_ok and s.step = 3))
        from sel s),
      'ownerCounts', (select coalesce(jsonb_object_agg(g.k, g.n), '{}'::jsonb)
        from (
          select coalesce(s.owner_id::text, 'none') as k, count(*) as n
          from sel s
          where s.in_group and s.search_ok and s.attr_ok and s.step_ok
          group by 1) g),
      'nextDue', (select jsonb_build_object('day', to_char(d.due_day, 'Dy FMDD Mon'), 'count', d.n)
        from (
          select public.brisbane_day(x.next_action_at) as due_day, count(*) as n
          from public.referrals x
          where x.closed_reason is null and not public.status_is_closed(x.status) and x.next_action_at is not null
            and public.brisbane_day(x.next_action_at) > public.brisbane_day($1)
          group by 1 order by 1 limit 1) d)
    )
  $q$, v_order)
  into v_result
  using v_as_of, v_cutover, v_group, v_step, v_owner, v_npat, v_rpat, v_filters, v_offset, v_limit, v_ppat, v_age, v_clinic, v_recv, v_mfrom, v_mto, v_ortho, v_source, v_urgent;

  return v_result;
end;
$$;
