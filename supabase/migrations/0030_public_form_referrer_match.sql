-- 0030_public_form_referrer_match.sql
-- A referral from the public form is linked to the Referrer Master when the person who sent it clearly is one of the
-- referrers. The form shows nothing about this. When there is no clear match the typed details are saved as before and staff
-- link or add the referrer from the referral.
--
-- match_referrer returns one referrer id, or null. It prefers a wrong "no match" to a wrong link:
--   1. Same last name and first name. One referrer: linked. Several: narrowed by email, phone or practice, and linked only
--      when that leaves one.
--   2. Same last name and a first name that starts the same way (Steve and Stephen, or an initial): linked only when one
--      referrer fits and the email, phone or practice also agrees.
--   3. A different or misspelt name but the same email address as exactly one referrer, with a similar last name: linked.
-- Names are compared without accents, case or punctuation (normalise_name). Behavioural change, no schema change.

create or replace function public.match_referrer(p_first text, p_last text, p_email text, p_phone text, p_practice text)
returns text
language plpgsql
stable
set search_path = ''
as $$
declare
  v_first text := public.normalise_name(p_first);
  v_last text := public.normalise_name(p_last);
  v_email text := lower(btrim(coalesce(p_email, '')));
  v_phone text := right(regexp_replace(coalesce(p_phone, ''), '[^0-9]', '', 'g'), 9);
  v_practice text := lower(btrim(coalesce(p_practice, '')));
begin
  if v_last = '' then return null; end if;

  return (
    with c as (
      select f.id,
             case
               when public.normalise_name(f.last_name) = v_last and public.normalise_name(f.first_name) = v_first then 1
               when public.normalise_name(f.last_name) = v_last and v_first <> '' and public.normalise_name(f.first_name) <> ''
                    and (starts_with(public.normalise_name(f.first_name), v_first) or starts_with(v_first, public.normalise_name(f.first_name))) then 2
               when v_email <> '' and lower(btrim(coalesce(f.email, ''))) = v_email
                    and extensions.similarity(public.normalise_name(f.last_name), v_last) >= 0.5 then 3
             end as tier,
             (v_email <> '' and lower(btrim(coalesce(f.email, ''))) = v_email)
             or (length(v_phone) = 9 and (right(regexp_replace(coalesce(f.phone, ''), '[^0-9]', '', 'g'), 9) = v_phone
                                           or right(regexp_replace(coalesce(pr.phone, ''), '[^0-9]', '', 'g'), 9) = v_phone))
             or (v_practice <> '' and pr.name is not null and extensions.similarity(lower(pr.name), v_practice) >= 0.5) as confirmed
      from public.referrers f
      left join public.practices pr on pr.id = f.practice_id
      where f.active
    )
    select case
      when (select count(*) from c where tier = 1) = 1 then (select id from c where tier = 1)
      when (select count(*) from c where tier = 1) > 1 then (select case when count(*) = 1 then min(id) end from c where tier = 1 and confirmed)
      when (select count(*) from c where tier = 2) = 1 then (select id from c where tier = 2 and confirmed)
      when (select count(*) from c where tier = 2) > 1 then (select case when count(*) = 1 then min(id) end from c where tier = 2 and confirmed)
      when (select count(*) from c where tier = 3) = 1 then (select id from c where tier = 3)
    end
  );
end;
$$;
revoke all on function public.match_referrer(text, text, text, text, text) from public, anon, authenticated;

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
  v_message uuid;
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
    jsonb_build_object('urgentReason', v_urgent));

  v_row := public.insert_referral(v_clean, 'new', 0, null, null, null, v_comments);
  -- Coax #1 goes out at receipt when texting is on. With texting off this returns null and nothing is queued.
  v_message := public.queue_cadence_sms(v_row.id, 0);

  insert into public.audit_log (actor_id, actor_name, action, entity_type, entity_id, summary)
  values (null, 'Public form', 'create', 'referral', v_row.id::text,
          'Referral ' || v_row.reference_number || ' received from the public form' || case when v_dupe then ', flagged as a possible duplicate' else '' end ||
          case when v_match is not null then ', linked to referrer ' || v_match else '' end);

  return jsonb_build_object('id', v_row.id, 'reference', v_row.reference_number, 'messageId', v_message);
end;
$$;

revoke all on function internal.public_referral_create(jsonb) from public, anon, authenticated;
grant execute on function internal.public_referral_create(jsonb) to service_role;
