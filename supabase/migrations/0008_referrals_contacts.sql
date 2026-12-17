-- 0008_referrals_contacts.sql
-- Phase 2c: referrals (list, record, summary, export, duplicates, create, edit, status, urgent, age group,
-- booked at reception), the contact log with the cadence rules, and attachments.
--
-- Every api function is SECURITY DEFINER, sets an empty search_path and checks its permission first with
-- public.require_permission(). Reads use the same permission as the table's row level security policy
-- (referral.view). Lists page on the server (100 by default, never more than 1,000) and return
-- { items, total, offset, limit }. Nothing is filtered, sorted or counted in the browser.
--
-- Shapes are camelCase and match src/domain/entities.ts. Audit rows hold plain language summaries only:
-- field names, never old or new values and never file names.
--
-- Left for Phase 3: sending texts. public.queue_cadence_sms() is a documented stub here. Phase 3 replaces that
-- one function and every caller (contact log, batch, scheduler) starts sending without another change.

-- ---------------------------------------------------------------------------
-- Small helpers (internal, not callable by the browser)
-- ---------------------------------------------------------------------------
create or replace function public.try_date(p_text text)
returns date
language plpgsql
immutable
set search_path = ''
as $$
begin
  if p_text !~ '^\d{4}-\d{2}-\d{2}$' then return null; end if;
  return p_text::date;
exception when others then
  return null;
end;
$$;

create or replace function public.try_timestamptz(p_text text)
returns timestamptz
language plpgsql
stable
set search_path = ''
as $$
begin
  return p_text::timestamptz;
exception when others then
  return null;
end;
$$;

-- The clinic calendar day (Brisbane has no daylight saving) for a moment in time.
create or replace function public.brisbane_day(p_ts timestamptz)
returns date
language sql
stable
set search_path = ''
as $$ select (p_ts at time zone 'Australia/Brisbane')::date $$;

-- Statuses that stop the cadence. to_call_us stays open: the patient said they will call.
create or replace function public.status_is_closed(p_status public.referral_status)
returns boolean
language sql
immutable
set search_path = ''
as $$ select p_status in ('booked', 'do_not_contact', 'unsuccessful', 'declined') $$;

-- When a cadence step is due, measured from the day the referral was received. Offsets come from cadence_steps.
create or replace function public.step_due_at(p_received timestamptz, p_step integer)
returns timestamptz
language sql
stable
set search_path = ''
as $$
  select coalesce((
    select ((p_received at time zone 'Australia/Brisbane')
            + case c.offset_unit when 'month' then make_interval(months => c.offset_amount)
                                 else make_interval(days => c.offset_amount) end
           ) at time zone 'Australia/Brisbane'
    from public.cadence_steps c where c.step = p_step
  ), p_received)
$$;

-- nextActionAt: null when the referral is closed or the cadence is finished.
create or replace function public.next_action_for(
  p_status public.referral_status, p_closed public.closed_reason, p_step integer, p_received timestamptz)
returns timestamptz
language sql
stable
set search_path = ''
as $$
  select case
    when p_closed is not null or public.status_is_closed(p_status) or p_step >= 4 then null
    else public.step_due_at(p_received, p_step)
  end
$$;

-- Age group from date of birth on the day the referral was received. A is 18 and over, Y 12 to 17, C under 12.
-- ASSUMPTION: the thresholds are not confirmed by the clinical team. Change here only (and in src/domain/helpers.ts).
create or replace function public.derive_age_group(p_dob date, p_at timestamptz)
returns public.age_group
language sql
stable
set search_path = ''
as $$
  select case
    when p_dob is null then null
    when extract(year from age(public.brisbane_day(p_at), p_dob)) >= 18 then 'A'::public.age_group
    when extract(year from age(public.brisbane_day(p_at), p_dob)) >= 12 then 'Y'::public.age_group
    else 'C'::public.age_group
  end
$$;

-- Mirrors dedupeKey() in src/domain/helpers.ts: last name, first name, last 9 phone digits, and the date of birth when known.
create or replace function public.dedupe_key(p_first text, p_last text, p_phone text, p_dob date)
returns text
language sql
immutable
set search_path = ''
as $$
  select public.normalise_name(p_last) || '|' || public.normalise_name(p_first) || '|'
         || coalesce(right(public.digits_only(p_phone), 9), '')
         || case when p_dob is null then '' else '|' || p_dob::text end
$$;

create or replace function public.csv_cell(p_value text)
returns text
language sql
immutable
set search_path = ''
as $$
  select case when p_value ~ '[",\r\n]' then '"' || replace(p_value, '"', '""') || '"' else coalesce(p_value, '') end
$$;

-- ---------------------------------------------------------------------------
-- Search columns and indexes for the patient list and the duplicate check
-- ---------------------------------------------------------------------------
alter table public.referrals
  add column name_search text generated always as (public.normalise_name(patient_first_name || ' ' || patient_last_name)) stored;

create index referrals_name_search_trgm on public.referrals using gin (name_search extensions.gin_trgm_ops);
create index referrals_phone9 on public.referrals ((right(public.digits_only(phone), 9))) where phone is not null;
create index referrals_last_name_key on public.referrals ((split_part(dedupe_key, '|', 1)));

-- ---------------------------------------------------------------------------
-- JSON builders
-- ---------------------------------------------------------------------------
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
    'urgentReason', r.urgent_reason, 'edgePatientId', r.edge_patient_id, 'bookedAt', r.booked_at, 'status', r.status,
    'currentStep', r.current_step, 'nextActionAt', r.next_action_at, 'assignedTo', r.assigned_to,
    'refReturnedAt', r.ref_returned_at, 'closedReason', r.closed_reason, 'closedAt', r.closed_at,
    'dedupeKey', r.dedupe_key,
    'importRef', case when r.import_batch_id is null then null
                      else jsonb_build_object('batchId', r.import_batch_id, 'sheet', coalesce(r.import_sheet, ''), 'row', coalesce(r.import_row, 0)) end,
    'createdAt', r.created_at, 'createdBy', r.created_by, 'updatedAt', r.updated_at)
$$;

create or replace function public.contact_json(c public.contact_attempts)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object(
    'id', c.id, 'referralId', c.referral_id, 'step', c.step, 'channel', c.channel, 'outcome', c.outcome,
    'staffId', c.staff_id, 'at', c.at, 'notes', c.notes, 'smsMessageId', c.sms_message_id)
$$;

create or replace function public.attachment_json(a public.attachments)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object(
    'id', a.id, 'referralId', a.referral_id, 'storagePath', a.storage_path, 'fileName', a.file_name,
    'sizeBytes', a.size_bytes, 'mimeType', a.mime_type, 'uploadedAt', a.uploaded_at, 'uploadedBy', a.uploaded_by)
$$;

-- ---------------------------------------------------------------------------
-- Filters and sorting shared by the list, the summary and the export (and by batch actions in Phase 3)
-- ---------------------------------------------------------------------------
-- Turns the browser's filter object into one checked, normalised object. Every value is validated here, so the
-- query text below only ever reads $1. Keys that are not set are left out.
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
    'dueBefore', v_due));
end;
$$;

-- The WHERE clause for the filters above. Aliases: r referrals, rf referrers. It reads only $1 (the normalised object),
-- so the planner folds every test into a constant.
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
    and (($1 ->> 'dueBefore') is null or r.next_action_at < ($1 ->> 'dueBefore')::timestamptz)
  $f$
$w$;

-- ORDER BY list for the list and the export. Aliases: r referrals, rf referrers, c clinics, o orthodontists, s staff.
-- Fixed allow list: the fragment is chosen here and never built from client text.
create or replace function public.referral_order(p jsonb)
returns text
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_sort text := coalesce(nullif(p ->> 'sort', ''), 'receivedAt');
  v_dir text := case when coalesce((p ->> 'desc')::boolean, true) then 'desc' else 'asc' end;
  v_order text;
begin
  v_order := case v_sort
    when 'receivedAt' then 'r.received_at @'
    when 'patient' then 'lower(r.patient_last_name || '' '' || r.patient_first_name) @'
    when 'ageGroup' then 'r.age_group::text @ nulls last'
    when 'clinic' then 'lower(c.name) @ nulls last'
    when 'orthodontist' then 'lower(o.full_name) @ nulls last'
    when 'referrer' then 'lower(coalesce(nullif(btrim(rf.first_name || '' '' || rf.last_name), ''''), nullif(btrim(r.referrer_text ->> ''name''), ''''))) @ nulls last'
    when 'source' then 'r.source::text @'
    when 'status' then 'r.status::text @'
    when 'currentStep' then 'r.current_step @'
    when 'nextActionAt' then 'r.next_action_at @ nulls last'
    when 'assignedTo' then 'lower(s.initials) @ nulls last'
    when 'reference' then 'r.reference_number @'
    when 'closedAt' then 'r.closed_at @ nulls last'
    else null
  end;
  if v_order is null then
    raise exception 'Unknown sort field.' using errcode = '22023';
  end if;
  return replace(v_order, '@', v_dir);
end;
$$;

-- ---------------------------------------------------------------------------
-- The text queue (stub until Phase 3)
-- ---------------------------------------------------------------------------
-- Phase 3 replaces this with the real thing: render the cadence template for the step, queue the text and return its id.
-- Until then nothing is queued, so nothing is sent. Callers: contact log (steps 1 to 3), batch actions, the scheduler.
create or replace function public.queue_cadence_sms(p_referral uuid, p_step integer)
returns uuid
language sql
volatile
security definer
set search_path = ''
as $$ select null::uuid $$;

-- ---------------------------------------------------------------------------
-- Cores shared by the api functions (and by batch actions in Phase 3)
-- ---------------------------------------------------------------------------
-- Logs one contact attempt and runs the cadence rules: if the step logged is the referral's current step it completes
-- and the cadence moves on. A no contact outcome on the final step closes the referral as unsuccessful (when the
-- settings say so) and raises a notice for the referrer.
create or replace function public.apply_contact_log(
  p_referral uuid,
  p_step integer,
  p_channel public.contact_channel,
  p_outcome public.contact_outcome,
  p_at timestamptz,
  p_notes text,
  p_sms uuid,
  p_send_sms boolean
)
returns public.contact_attempts
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  r public.referrals;
  v_att public.contact_attempts;
  v_settings public.app_settings;
begin
  select * into r from public.referrals where id = p_referral for update;
  if not found then
    raise exception 'That referral could not be found.' using errcode = 'P0002';
  end if;
  if r.closed_reason is not null or public.status_is_closed(r.status) then
    raise exception 'This referral is closed. Reopen it before logging a contact.' using errcode = '22023';
  end if;

  insert into public.contact_attempts (referral_id, step, channel, outcome, staff_id, at, notes, sms_message_id)
  values (p_referral, p_step, p_channel, p_outcome, public.current_staff_id(), coalesce(p_at, now()), nullif(btrim(p_notes), ''), p_sms)
  returning * into v_att;

  if r.status = 'new' then
    r.status := 'contacting';
  end if;
  if p_step = r.current_step and r.current_step < 4 then
    r.current_step := r.current_step + 1;
    -- Day 1, Day 14 and final calls that left a message also send that step's text, unless the person skipped it.
    if p_step >= 1 and p_outcome in ('lm_coax_sent', 'coax_sent') and coalesce(p_send_sms, true) then
      perform public.queue_cadence_sms(r.id, p_step);
    end if;
    select * into v_settings from public.app_settings where id = 'default';
    if p_step = 3 and p_outcome in ('lm_coax_sent', 'coax_sent', 'emailed') and v_settings.close_unsuccessful_after_final then
      r.status := 'unsuccessful';
      r.closed_reason := 'unsuccessful';
      r.closed_at := now();
      if v_settings.notify_referrer_on_unsuccessful and r.referrer_id is not null then
        perform public.create_notice(r.referrer_id, r.id, 'unsuccessful_contact', null, null);
      end if;
    end if;
  end if;

  update public.referrals set
    status = r.status, current_step = r.current_step, closed_reason = r.closed_reason, closed_at = r.closed_at,
    next_action_at = public.next_action_for(r.status, r.closed_reason, r.current_step, r.received_at)
  where id = r.id;

  perform public.write_audit('contact_logged', 'contact_attempt', v_att.id::text,
    'Contact logged: ' || p_outcome::text || ' (' || p_channel::text || ', step ' || p_step || ')');
  return v_att;
end;
$$;

-- Changes a referral's status with the rules the dialogs show. Closing needs the right details, reopening needs a
-- reason, booking needs the Edge patient id. Raises a notice for the referrer when asked.
create or replace function public.apply_status_change(
  p_referral uuid,
  p_status public.referral_status,
  p_reason text,
  p_edge text,
  p_booked_at timestamptz,
  p_return boolean,
  p_notify boolean
)
returns public.referrals
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  r public.referrals;
  v_prev public.referral_status;
  v_reason text := btrim(coalesce(p_reason, ''));
  v_reopening boolean;
  v_now timestamptz := now();
begin
  select * into r from public.referrals where id = p_referral for update;
  if not found then
    raise exception 'That referral could not be found.' using errcode = 'P0002';
  end if;
  v_prev := r.status;
  -- Reopening a closed referral needs a reason. It goes on the audit trail and shows in the timeline.
  v_reopening := (r.closed_reason is not null or public.status_is_closed(v_prev))
                 and not public.status_is_closed(p_status) and not coalesce(p_return, false);
  if v_reopening and v_reason = '' then
    raise exception 'Add a reason for reopening this referral.' using errcode = '22023';
  end if;

  if p_status = 'booked' then
    if btrim(coalesce(p_edge, '')) = '' then
      raise exception 'Enter the Edge patient ID before marking this referral booked.' using errcode = '22023';
    end if;
    r.edge_patient_id := btrim(p_edge);
    r.booked_at := coalesce(p_booked_at, v_now);
    r.status := 'booked';
    r.closed_reason := 'booked';
    r.closed_at := v_now;
  elsif p_status in ('do_not_contact', 'declined') then
    if v_reason = '' then
      raise exception 'Add a reason before closing this referral.' using errcode = '22023';
    end if;
    r.status := p_status;
    r.closed_reason := p_status::text::public.closed_reason;
    r.closed_at := v_now;
  elsif p_status = 'unsuccessful' then
    r.status := 'unsuccessful';
    r.closed_reason := 'unsuccessful';
    r.closed_at := v_now;
  else
    r.status := p_status;
    r.closed_reason := null;
    r.closed_at := null;
  end if;

  if coalesce(p_return, false) then
    if v_reason = '' then
      raise exception 'Add a reason before returning this referral to the referrer.' using errcode = '22023';
    end if;
    r.closed_reason := 'returned';
    r.ref_returned_at := v_now;
    r.closed_at := coalesce(r.closed_at, v_now);
  end if;

  update public.referrals set
    status = r.status, closed_reason = r.closed_reason, closed_at = r.closed_at, edge_patient_id = r.edge_patient_id,
    booked_at = r.booked_at, ref_returned_at = r.ref_returned_at,
    next_action_at = public.next_action_for(r.status, r.closed_reason, r.current_step, r.received_at)
  where id = r.id
  returning * into r;

  if r.referrer_id is not null then
    if coalesce(p_return, false) then
      perform public.create_notice(r.referrer_id, r.id, 'referral_returned', null, v_reason);
    elsif coalesce(p_notify, false) and p_status in ('declined', 'do_not_contact') then
      perform public.create_notice(r.referrer_id, r.id, 'referral_returned', null, v_reason);
    elsif coalesce(p_notify, false) and p_status = 'unsuccessful' then
      perform public.create_notice(r.referrer_id, r.id, 'unsuccessful_contact', null, nullif(v_reason, ''));
    end if;
  end if;

  perform public.write_audit('status_change', 'referral', r.id::text,
    case when v_reopening then 'Reopened from ' || v_prev::text || ': ' || v_reason
         else 'Status changed from ' || v_prev::text || ' to ' || r.status::text
              || case when v_reason <> '' then ': ' || v_reason else '' end end);
  return r;
end;
$$;

-- Checks and tidies the fields of a new referral. Phone and email are stored as typed (digits for the phone) and
-- not refused, because a referral must never be lost over a badly typed number. Names, dates and links are checked.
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
    'existingPatient', coalesce((v_flags ->> 'existingPatient')::boolean, false),
    'sibling', coalesce((v_flags ->> 'sibling')::boolean, false),
    'hcf', coalesce((v_flags ->> 'hcf')::boolean, false),
    'languageSupport', coalesce((v_flags ->> 'languageSupport')::boolean, false),
    'femaleOrthoRequested', coalesce((v_flags ->> 'femaleOrthoRequested')::boolean, false));
end;
$$;

-- Inserts a referral from cleaned input. The reference number, dedupe key, age group and next action are worked out here.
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
    flag_existing_patient, flag_sibling, flag_hcf, flag_language_support, flag_female_ortho_requested,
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
    (p_clean ->> 'languageSupport')::boolean, (p_clean ->> 'femaleOrthoRequested')::boolean,
    p_status, p_step, p_edge, p_booked_at, p_closed_reason, case when p_closed_reason is null then null else now() end,
    public.next_action_for(p_status, p_closed_reason, p_step, v_received),
    public.dedupe_key(p_clean ->> 'patientFirstName', p_clean ->> 'patientLastName', p_clean ->> 'phone', v_dob),
    public.current_staff_id())
  returning * into v_row;
  return v_row;
end;
$$;

-- Changing the cadence changes when open referrals are next due, so the stored due times are worked out again.
create or replace function public.recalc_next_actions()
returns trigger
language plpgsql
volatile
security definer
set search_path = ''
as $$
begin
  update public.referrals r
  set next_action_at = public.next_action_for(r.status, r.closed_reason, r.current_step, r.received_at)
  where r.closed_reason is null and not public.status_is_closed(r.status) and r.current_step < 4
    and r.next_action_at is distinct from public.next_action_for(r.status, r.closed_reason, r.current_step, r.received_at);
  return null;
end;
$$;

create trigger cadence_steps_recalc
  after insert or update or delete on public.cadence_steps
  for each statement execute function public.recalc_next_actions();

-- ---------------------------------------------------------------------------
-- Referrals: reads
-- ---------------------------------------------------------------------------
-- Query: { search, statuses[], currentStep, clinicId, orthodontistId, source, referrerId, receivedFrom, receivedTo,
--          dueBefore, assignedTo, flag, onlyOpen, sort, desc, offset, limit }
-- Sort fields: receivedAt | patient | ageGroup | clinic | orthodontist | referrer | source | status | currentStep |
--              nextActionAt | assignedTo | reference | closedAt. Newest received first by default.
create or replace function api.referrals_list(p_query jsonb default '{}'::jsonb)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_args jsonb;
  v_order text;
  v_limit integer := public.clamp_limit(nullif(p_query ->> 'limit', '')::integer);
  v_offset integer := greatest(0, coalesce(nullif(p_query ->> 'offset', '')::integer, 0));
  v_result jsonb;
begin
  perform public.require_permission('referral.view');
  v_args := public.referral_filter_args(p_query);
  v_order := public.referral_order(p_query);

  execute format($q$
    select jsonb_build_object(
      'items', coalesce(jsonb_agg(z.item order by z.rn), '[]'::jsonb),
      'total', coalesce(max(z.total), 0),
      'offset', $2,
      'limit', $3
    )
    from (
      select q.rn, q.total,
             public.referral_json(q.r) || jsonb_build_object(
               'referrerName', q.referrer_name, 'practiceName', q.practice_name, 'clinicName', q.clinic_name,
               'orthodontistName', q.ortho_name, 'ownerInitials', q.owner_initials) as item
      from (
        select r,
               coalesce(nullif(btrim(rf.first_name || ' ' || rf.last_name), ''), nullif(btrim(r.referrer_text ->> 'name'), '')) as referrer_name,
               pr.name as practice_name, c.name as clinic_name, o.full_name as ortho_name, s.initials as owner_initials,
               count(*) over () as total,
               row_number() over (order by %s, r.id) as rn
        from public.referrals r
        left join public.referrers rf on rf.id = r.referrer_id
        left join public.practices pr on pr.id = rf.practice_id
        left join public.clinics c on c.id = r.preferred_clinic_id
        left join public.orthodontists o on o.id = r.preferred_orthodontist_id
        left join public.staff s on s.id = r.assigned_to
        where %s
      ) q
      where q.rn > $2 and q.rn <= $2 + $3
    ) z
  $q$, v_order, public.referral_where())
  into v_result
  using v_args, v_offset, v_limit;

  return v_result;
end;
$$;

-- Exact counts over the same filters as the list. Query: the list filters plus asOf (the demo clock, default now).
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

  return v_result;
end;
$$;

-- CSV text for every row matching the filters, in the sort order. Refused above 20,000 rows.
create or replace function api.referrals_export_csv(p_query jsonb default '{}'::jsonb)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_args jsonb;
  v_order text;
  v_as_of date := public.brisbane_day(coalesce(public.try_timestamptz(nullif(p_query ->> 'asOf', '')), now()));
  v_count bigint;
  v_csv text;
begin
  perform public.require_permission('referral.view');
  v_args := public.referral_filter_args(p_query);
  v_order := public.referral_order(p_query);

  execute format('select count(*) from public.referrals r left join public.referrers rf on rf.id = r.referrer_id where %s', public.referral_where())
  into v_count using v_args;
  if v_count > 20000 then
    raise exception 'That is % rows. Narrow the filters to export 20,000 or fewer.', v_count using errcode = '22023';
  end if;

  execute format($q$
    select concat_ws(E'\r\n',
      'Reference,Received,First name,Last name,Date of birth,Age group,Phone,Clinic,Orthodontist,Source,Status,Cadence step,Next action due,Assigned to,Edge patient ID,Booked on',
      string_agg(concat_ws(',',
        public.csv_cell(r.reference_number),
        public.csv_cell(to_char(public.brisbane_day(r.received_at), 'DD/MM/YYYY')),
        public.csv_cell(r.patient_first_name),
        public.csv_cell(r.patient_last_name),
        public.csv_cell(to_char(r.dob, 'DD/MM/YYYY')),
        public.csv_cell(r.age_group::text),
        public.csv_cell(public.digits_only(r.phone)),
        public.csv_cell(c.name),
        public.csv_cell(o.full_name),
        public.csv_cell(case r.source
          when 'ethos_online' then 'Ethos website' when 'email' then 'Email' when 'phone' then 'Phone'
          when 'handwritten_scan' then 'Handwritten scan' when 'practice_template' then 'Practice template'
          when 'mediref' then 'Mediref' when 'wetransfer' then 'WeTransfer' when 'sendinc' then 'Sendinc'
          when 'kiteworks' then 'Kiteworks' when 'patient_referral' then 'Patient referral' else 'Other' end),
        public.csv_cell(case r.status
          when 'new' then 'New' when 'contacting' then 'Contacting' when 'to_call_us' then 'To call us'
          when 'booked' then 'Booked' when 'do_not_contact' then 'Do not contact' when 'unsuccessful' then 'Unsuccessful'
          else 'Declined' end),
        r.current_step::text,
        public.csv_cell(case
          when r.next_action_at is null or r.closed_reason is not null or public.status_is_closed(r.status) or r.current_step >= 4 then ''
          else cs.label || case when public.brisbane_day(r.next_action_at) < $2 then ' overdue, was due ' else ' due ' end
               || to_char(public.brisbane_day(r.next_action_at), 'Dy FMDD Mon') end),
        public.csv_cell(s.name),
        public.csv_cell(r.edge_patient_id),
        public.csv_cell(to_char(public.brisbane_day(r.booked_at), 'DD/MM/YYYY'))
      ), E'\r\n' order by %s, r.id))
    from public.referrals r
    left join public.referrers rf on rf.id = r.referrer_id
    left join public.clinics c on c.id = r.preferred_clinic_id
    left join public.orthodontists o on o.id = r.preferred_orthodontist_id
    left join public.staff s on s.id = r.assigned_to
    left join public.cadence_steps cs on cs.step = r.current_step
    where %s
  $q$, v_order, public.referral_where())
  into v_csv
  using v_args, v_as_of;

  return v_csv;
end;
$$;

create or replace function api.referral_get(p_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_row public.referrals;
begin
  perform public.require_permission('referral.view');
  select * into v_row from public.referrals where id = p_id;
  if not found then
    return null;
  end if;
  return public.referral_json(v_row);
end;
$$;

-- Other referrals that may be the same patient or a sibling: the same phone (last 9 digits), or the same surname and
-- address. Shown as a marker, never merged. At most 100, newest first.
create or replace function api.referral_possible_duplicates(p_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  t public.referrals;
  v_phone9 text;
  v_surname text;
  v_address text;
begin
  perform public.require_permission('referral.view');
  select * into t from public.referrals where id = p_id;
  if not found then
    raise exception 'That referral could not be found.' using errcode = 'P0002';
  end if;
  v_phone9 := right(public.digits_only(t.phone), 9);
  v_surname := public.normalise_name(t.patient_last_name);
  v_address := public.normalise_name(t.address);

  return coalesce((
    select jsonb_agg(public.referral_json(q.r) || jsonb_build_object(
             'referrerName', q.referrer_name, 'practiceName', q.practice_name, 'clinicName', q.clinic_name,
             'orthodontistName', q.ortho_name, 'ownerInitials', q.owner_initials) order by q.rn)
    from (
      select r,
             coalesce(nullif(btrim(rf.first_name || ' ' || rf.last_name), ''), nullif(btrim(r.referrer_text ->> 'name'), '')) as referrer_name,
             pr.name as practice_name, c.name as clinic_name, o.full_name as ortho_name, s.initials as owner_initials,
             row_number() over (order by r.received_at desc, r.id) as rn
      from public.referrals r
      left join public.referrers rf on rf.id = r.referrer_id
      left join public.practices pr on pr.id = rf.practice_id
      left join public.clinics c on c.id = r.preferred_clinic_id
      left join public.orthodontists o on o.id = r.preferred_orthodontist_id
      left join public.staff s on s.id = r.assigned_to
      where r.id <> t.id
        and ((v_phone9 is not null and r.phone is not null and right(public.digits_only(r.phone), 9) = v_phone9)
             or (v_surname <> '' and split_part(r.dedupe_key, '|', 1) = v_surname
                 and v_address <> '' and public.normalise_name(r.address) = v_address))
      order by rn
      limit 100
    ) q
  ), '[]'::jsonb);
end;
$$;

-- Referrals in the app for one referrer, newest first, capped at 1,000.
create or replace function api.referrer_referrals(p_referrer text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public.require_permission('referral.view');
  return coalesce((
    select jsonb_agg(public.referral_json(q.r) order by q.rn)
    from (
      select r, row_number() over (order by r.received_at desc, r.id) as rn
      from public.referrals r
      where r.referrer_id = p_referrer
      order by rn
      limit 1000
    ) q
  ), '[]'::jsonb);
end;
$$;

-- ---------------------------------------------------------------------------
-- Contacts: reads
-- ---------------------------------------------------------------------------
create or replace function api.contacts_list(p_referral uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public.require_permission('referral.view');
  return coalesce((
    select jsonb_agg(public.contact_json(q.c) order by q.rn)
    from (
      select c, row_number() over (order by c.at desc, c.id) as rn
      from public.contact_attempts c
      where c.referral_id = p_referral
      order by rn
      limit 1000
    ) q
  ), '[]'::jsonb);
end;
$$;

-- The latest 1,000 attempts across all referrals. The dashboard gets its numbers from dashboard_metrics (Phase 4),
-- so nothing should page through this.
create or replace function api.contacts_list_all()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public.require_permission('referral.view');
  return coalesce((
    select jsonb_agg(public.contact_json(q.c) order by q.rn)
    from (
      select c, row_number() over (order by c.at desc, c.id) as rn
      from public.contact_attempts c
      order by rn
      limit 1000
    ) q
  ), '[]'::jsonb);
end;
$$;

create or replace function api.attachments_list(p_referral uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public.require_permission('referral.view');
  return coalesce((
    select jsonb_agg(public.attachment_json(q.a) order by q.rn)
    from (
      select a, row_number() over (order by a.uploaded_at, a.id) as rn
      from public.attachments a
      where a.referral_id = p_referral
      order by rn
      limit 1000
    ) q
  ), '[]'::jsonb);
end;
$$;

-- ---------------------------------------------------------------------------
-- Referrals: writes
-- ---------------------------------------------------------------------------
-- Input: the NewReferral fields. The server sets the reference number, dedupe key, age group, due time and creator.
-- It starts at step 0. The first text goes out with the cadence (Phase 3), not from here.
create or replace function api.referral_create(p_input jsonb)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_clean jsonb;
  v_status text := coalesce(nullif(p_input ->> 'status', ''), 'new');
  v_row public.referrals;
begin
  perform public.require_permission('referral.create');
  if v_status <> all (array['new', 'contacting', 'to_call_us']) then
    raise exception 'A new referral starts as New, Contacting or To call us.' using errcode = '22023';
  end if;
  v_clean := public.referral_clean_input(coalesce(p_input, '{}'::jsonb));
  v_row := public.insert_referral(v_clean, v_status::public.referral_status, 0, null, null, null, null);
  perform public.write_audit('create', 'referral', v_row.id::text, 'Referral ' || v_row.reference_number || ' created');
  return public.referral_json(v_row);
end;
$$;

-- A consult already booked when the referral arrived. It closes as booked, never enters the queue and gets no texts.
-- Booking: { edgePatientId, appointmentDate, bookedBy, differentOrthodontist, thankYouNotice }
create or replace function api.referral_create_booked(p_input jsonb, p_booking jsonb)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_clean jsonb;
  v_edge text := btrim(coalesce(p_booking ->> 'edgePatientId', ''));
  v_date date := public.try_date(nullif(btrim(p_booking ->> 'appointmentDate'), ''));
  v_by text := btrim(coalesce(p_booking ->> 'bookedBy', ''));
  v_different boolean := coalesce((p_booking ->> 'differentOrthodontist')::boolean, false);
  v_clinic text;
  v_ortho text;
  v_comments text;
  v_row public.referrals;
  v_detail text;
begin
  perform public.require_permission('referral.create');
  v_clean := public.referral_clean_input(coalesce(p_input, '{}'::jsonb));
  if v_edge = '' then raise exception 'Enter the Edge patient ID before saving as booked.' using errcode = '22023'; end if;
  if v_date is null then raise exception 'Choose the appointment date.' using errcode = '22023'; end if;
  if v_by = '' then raise exception 'Say who booked the consult, for example the call centre.' using errcode = '22023'; end if;
  if v_clean ->> 'preferredClinicId' is null then
    raise exception 'Choose the clinic the consult is booked at.' using errcode = '22023';
  end if;
  if v_clean ->> 'preferredOrthodontistId' is null then
    raise exception 'Choose the orthodontist the consult is booked with.' using errcode = '22023';
  end if;
  select name into v_clinic from public.clinics where id = public.try_uuid(v_clean ->> 'preferredClinicId');
  select full_name into v_ortho from public.orthodontists where id = public.try_uuid(v_clean ->> 'preferredOrthodontistId');

  v_comments := v_clean ->> 'comments';
  if v_different then
    v_comments := case when v_comments is null then '' else v_comments || ' ' end
                  || 'Consult booked with a different orthodontist than referred.';
  end if;

  v_row := public.insert_referral(v_clean, 'booked', 4, v_edge, (v_date::text || ' 09:00')::timestamp at time zone 'Australia/Brisbane',
                                  'booked', v_comments);
  perform public.write_audit('create', 'referral', v_row.id::text, 'Booked at receipt: Edge ID ' || v_edge || ', booked by ' || v_by);

  if coalesce((p_booking ->> 'thankYouNotice')::boolean, false) and v_row.referrer_id is not null then
    v_detail := 'The consult is booked for ' || to_char(v_date, 'FMDD Mon YYYY') || ' at ' || coalesce(v_clinic, 'the clinic')
                || ' with ' || coalesce(v_ortho, 'the orthodontist') || '.'
                || case when v_different then ' This is with a different orthodontist from the one referred.' else '' end;
    perform public.create_notice(v_row.referrer_id, v_row.id, 'thank_you', null, v_detail);
  end if;
  return public.referral_json(v_row);
end;
$$;

-- Inline edit of patient and referral details. Only what is sent changes. Each field is checked as it is edited.
-- Patch: patientFirstName, patientLastName, dob, phone, contactPerson, email, address, preferredClinicId,
--        preferredOrthodontistId, referrerId, comments, flags { existingPatient, sibling, hcf, languageSupport, femaleOrthoRequested }
create or replace function api.referral_update_details(p_id uuid, p_patch jsonb)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  r public.referrals;
  v_patch jsonb := coalesce(p_patch, '{}'::jsonb);
  v_flags jsonb;
  v_first text;
  v_last text;
  v_dob date;
  v_phone text;
  v_email text;
  v_clinic uuid;
  v_ortho uuid;
  v_referrer text;
  v_contact text;
  v_address text;
  v_comments text;
  v_labels text[] := '{}';
  v_flag_keys constant text[] := array['existingPatient', 'sibling', 'hcf', 'languageSupport', 'femaleOrthoRequested'];
  v_flag_names constant text[] := array['Existing patient', 'Sibling', 'HCF, do not call', 'Language support', 'Female orthodontist requested'];
  v_new_flag boolean;
  v_cur_flag boolean;
  v_new_flags boolean[];
  i integer;
begin
  perform public.require_permission('referral.edit');
  if jsonb_typeof(v_patch) <> 'object' then
    raise exception 'Send the fields to change as an object.' using errcode = '22023';
  end if;
  select * into r from public.referrals where id = p_id for update;
  if not found then
    raise exception 'That referral could not be found.' using errcode = 'P0002';
  end if;

  v_first := case when v_patch ? 'patientFirstName' then btrim(coalesce(v_patch ->> 'patientFirstName', '')) else r.patient_first_name end;
  v_last := case when v_patch ? 'patientLastName' then btrim(coalesce(v_patch ->> 'patientLastName', '')) else r.patient_last_name end;
  if v_patch ? 'patientFirstName' and v_first = '' then raise exception 'Enter the first name.' using errcode = '22023'; end if;
  if v_patch ? 'patientLastName' and v_last = '' then raise exception 'Enter the last name.' using errcode = '22023'; end if;

  v_dob := r.dob;
  if v_patch ? 'dob' then
    v_dob := public.try_date(nullif(btrim(v_patch ->> 'dob'), ''));
    if nullif(btrim(v_patch ->> 'dob'), '') is not null and v_dob is null then
      raise exception 'Enter the date of birth as DD/MM/YYYY.' using errcode = '22023';
    end if;
    if v_dob > public.brisbane_day(now()) then
      raise exception 'The date of birth cannot be in the future.' using errcode = '22023';
    end if;
  end if;

  v_phone := r.phone;
  if v_patch ? 'phone' then
    v_phone := nullif(btrim(v_patch ->> 'phone'), '');
    if v_phone is not null and not public.is_au_phone(v_phone) then
      raise exception 'Enter a valid Australian phone number, for example 0412 345 678.' using errcode = '22023';
    end if;
    v_phone := public.digits_only(v_phone);
  end if;

  v_email := case when v_patch ? 'email' then nullif(btrim(v_patch ->> 'email'), '') else r.email end;
  if v_patch ? 'email' and v_email is not null and not public.is_email(v_email) then
    raise exception 'Enter an email address like name@example.com.' using errcode = '22023';
  end if;

  v_clinic := r.preferred_clinic_id;
  if v_patch ? 'preferredClinicId' then
    v_clinic := public.try_uuid(nullif(btrim(v_patch ->> 'preferredClinicId'), ''));
    if nullif(btrim(v_patch ->> 'preferredClinicId'), '') is not null
       and not exists (select 1 from public.clinics where id = v_clinic) then
      raise exception 'Choose a clinic from the list.' using errcode = '22023';
    end if;
  end if;
  v_ortho := r.preferred_orthodontist_id;
  if v_patch ? 'preferredOrthodontistId' then
    v_ortho := public.try_uuid(nullif(btrim(v_patch ->> 'preferredOrthodontistId'), ''));
    if nullif(btrim(v_patch ->> 'preferredOrthodontistId'), '') is not null
       and not exists (select 1 from public.orthodontists where id = v_ortho) then
      raise exception 'Choose an orthodontist from the list.' using errcode = '22023';
    end if;
  end if;
  v_referrer := r.referrer_id;
  if v_patch ? 'referrerId' then
    v_referrer := nullif(btrim(v_patch ->> 'referrerId'), '');
    if v_referrer is not null and not exists (select 1 from public.referrers where id = v_referrer) then
      raise exception 'That referrer is not in the Referrer Master. Search for them again.' using errcode = '22023';
    end if;
  end if;
  v_contact := case when v_patch ? 'contactPerson' then nullif(btrim(v_patch ->> 'contactPerson'), '') else r.contact_person end;
  v_address := case when v_patch ? 'address' then nullif(btrim(v_patch ->> 'address'), '') else r.address end;
  v_comments := case when v_patch ? 'comments' then nullif(btrim(v_patch ->> 'comments'), '') else r.comments end;

  -- Which fields changed, in the order the screen shows them.
  if v_first is distinct from r.patient_first_name then v_labels := array_append(v_labels, 'First name'); end if;
  if v_last is distinct from r.patient_last_name then v_labels := array_append(v_labels, 'Last name'); end if;
  if v_dob is distinct from r.dob then v_labels := array_append(v_labels, 'Date of birth'); end if;
  if v_phone is distinct from r.phone then v_labels := array_append(v_labels, 'Phone'); end if;
  if v_contact is distinct from r.contact_person then v_labels := array_append(v_labels, 'Contact person'); end if;
  if v_email is distinct from r.email then v_labels := array_append(v_labels, 'Email'); end if;
  if v_address is distinct from r.address then v_labels := array_append(v_labels, 'Address'); end if;
  if v_clinic is distinct from r.preferred_clinic_id then v_labels := array_append(v_labels, 'Preferred clinic'); end if;
  if v_ortho is distinct from r.preferred_orthodontist_id then v_labels := array_append(v_labels, 'Preferred orthodontist'); end if;
  if v_referrer is distinct from r.referrer_id then v_labels := array_append(v_labels, 'Referrer'); end if;
  if v_comments is distinct from r.comments then v_labels := array_append(v_labels, 'Comments'); end if;

  v_flags := case when jsonb_typeof(v_patch -> 'flags') = 'object' then v_patch -> 'flags' else '{}'::jsonb end;
  v_new_flags := array[r.flag_existing_patient, r.flag_sibling, r.flag_hcf, r.flag_language_support, r.flag_female_ortho_requested];
  for i in 1 .. array_length(v_flag_keys, 1) loop
    if v_flags ? v_flag_keys[i] and jsonb_typeof(v_flags -> v_flag_keys[i]) = 'boolean' then
      v_new_flag := (v_flags ->> v_flag_keys[i])::boolean;
      v_cur_flag := v_new_flags[i];
      if v_new_flag <> v_cur_flag then
        v_labels := array_append(v_labels, 'Flag: ' || v_flag_names[i]);
        v_new_flags[i] := v_new_flag;
      end if;
    end if;
  end loop;

  if cardinality(v_labels) = 0 then
    return public.referral_json(r);
  end if;

  update public.referrals set
    patient_first_name = v_first, patient_last_name = v_last, dob = v_dob, phone = v_phone, contact_person = v_contact,
    email = v_email, address = v_address, preferred_clinic_id = v_clinic, preferred_orthodontist_id = v_ortho,
    referrer_id = v_referrer, comments = v_comments,
    flag_existing_patient = v_new_flags[1], flag_sibling = v_new_flags[2], flag_hcf = v_new_flags[3],
    flag_language_support = v_new_flags[4], flag_female_ortho_requested = v_new_flags[5],
    -- A chosen clinic or orthodontist replaces "nearest" or "next available". A chosen referrer replaces the typed one.
    preferred_clinic_is_nearest = case when v_clinic is distinct from r.preferred_clinic_id then false else r.preferred_clinic_is_nearest end,
    preferred_orthodontist_is_next_available = case when v_ortho is distinct from r.preferred_orthodontist_id then false else r.preferred_orthodontist_is_next_available end,
    referrer_text = case when v_referrer is distinct from r.referrer_id and v_referrer is not null then null else r.referrer_text end,
    age_group = case when v_dob is distinct from r.dob and not r.age_group_overridden then public.derive_age_group(v_dob, r.received_at) else r.age_group end,
    dedupe_key = public.dedupe_key(v_first, v_last, v_phone, v_dob)
  where id = p_id
  returning * into r;

  perform public.write_audit('update', 'referral', p_id::text, 'Patient details updated: ' || array_to_string(v_labels, ', '));
  return public.referral_json(r);
end;
$$;

-- Input: { status, reason, edgePatientId, bookedAt, returnToReferrer, notifyReferrer }
create or replace function api.referral_change_status(p_id uuid, p_input jsonb)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_in jsonb := coalesce(p_input, '{}'::jsonb);
  v_status text := v_in ->> 'status';
  v_booked timestamptz := public.try_timestamptz(nullif(v_in ->> 'bookedAt', ''));
  v_row public.referrals;
begin
  perform public.require_permission('referral.edit');
  if v_status is null or v_status <> all (enum_range(null::public.referral_status)::text[]) then
    raise exception 'Choose a status.' using errcode = '22023';
  end if;
  if nullif(v_in ->> 'bookedAt', '') is not null and v_booked is null then
    raise exception 'Enter the booking time as a date and time.' using errcode = '22023';
  end if;
  v_row := public.apply_status_change(
    p_id, v_status::public.referral_status, v_in ->> 'reason', v_in ->> 'edgePatientId', v_booked,
    coalesce((v_in ->> 'returnToReferrer')::boolean, false), coalesce((v_in ->> 'notifyReferrer')::boolean, false));
  return public.referral_json(v_row);
end;
$$;

-- Sets or clears the urgent flag. A reason is needed both ways.
create or replace function api.referral_set_urgent(p_id uuid, p_urgent boolean, p_reason text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_reason text := btrim(coalesce(p_reason, ''));
  v_row public.referrals;
begin
  perform public.require_permission('referral.edit');
  if p_urgent is null then
    raise exception 'Choose whether this referral is urgent.' using errcode = '22023';
  end if;
  if v_reason = '' then
    raise exception '%', case when p_urgent then 'Add a reason for marking this referral urgent.'
                              else 'Add a reason for clearing the urgent flag.' end using errcode = '22023';
  end if;
  update public.referrals set flag_urgent = p_urgent, urgent_reason = case when p_urgent then v_reason else null end
  where id = p_id
  returning * into v_row;
  if not found then
    raise exception 'That referral could not be found.' using errcode = 'P0002';
  end if;
  perform public.write_audit('update', 'referral', p_id::text,
    case when p_urgent then 'Marked urgent: ' else 'Urgent flag cleared: ' end || v_reason);
  return public.referral_json(v_row);
end;
$$;

-- Overrides the derived age group. Null goes back to the derived value.
create or replace function api.referral_set_age_group(p_id uuid, p_age text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_row public.referrals;
begin
  perform public.require_permission('referral.edit');
  if p_age is not null and p_age <> all (array['A', 'Y', 'C']) then
    raise exception 'The age group is A, Y or C.' using errcode = '22023';
  end if;
  update public.referrals set
    age_group = coalesce(p_age::public.age_group, public.derive_age_group(dob, received_at)),
    age_group_overridden = p_age is not null
  where id = p_id
  returning * into v_row;
  if not found then
    raise exception 'That referral could not be found.' using errcode = 'P0002';
  end if;
  perform public.write_audit('update', 'referral', p_id::text,
    case when p_age is not null then 'Age group set to ' || p_age else 'Age group reset to derived value' end);
  return public.referral_json(v_row);
end;
$$;

-- ---------------------------------------------------------------------------
-- Contact log
-- ---------------------------------------------------------------------------
-- Input: { referralId, step, channel, outcome, at, notes, smsMessageId, sendSms }
create or replace function api.contact_log(p_input jsonb)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_in jsonb := coalesce(p_input, '{}'::jsonb);
  v_referral uuid := public.try_uuid(v_in ->> 'referralId');
  v_step integer;
  v_at timestamptz := public.try_timestamptz(nullif(v_in ->> 'at', ''));
  v_sms uuid := public.try_uuid(nullif(v_in ->> 'smsMessageId', ''));
  v_att public.contact_attempts;
begin
  perform public.require_permission('contact.log');
  if jsonb_typeof(v_in) <> 'object' then
    raise exception 'Send the contact as an object.' using errcode = '22023';
  end if;
  if not exists (select 1 from public.referrals where id = v_referral) then
    raise exception 'That referral could not be found.' using errcode = 'P0002';
  end if;
  if (v_in ->> 'step') is null or (v_in ->> 'step') !~ '^[0-3]$' then
    raise exception 'Choose the cadence step.' using errcode = '22023';
  end if;
  v_step := (v_in ->> 'step')::integer;
  if (v_in ->> 'channel') is null or (v_in ->> 'channel') <> all (enum_range(null::public.contact_channel)::text[]) then
    raise exception 'Choose how the contact was made.' using errcode = '22023';
  end if;
  if (v_in ->> 'outcome') is null or (v_in ->> 'outcome') <> all (enum_range(null::public.contact_outcome)::text[]) then
    raise exception 'Choose the outcome.' using errcode = '22023';
  end if;
  if nullif(v_in ->> 'at', '') is not null and v_at is null then
    raise exception 'Enter the contact time as a date and time.' using errcode = '22023';
  end if;
  if length(coalesce(v_in ->> 'notes', '')) > 2000 then
    raise exception 'Keep the notes under 2,000 characters.' using errcode = '22023';
  end if;
  if v_sms is not null and not exists (select 1 from public.sms_messages where id = v_sms) then
    raise exception 'That text message could not be found.' using errcode = 'P0002';
  end if;

  v_att := public.apply_contact_log(
    v_referral, v_step, (v_in ->> 'channel')::public.contact_channel, (v_in ->> 'outcome')::public.contact_outcome,
    v_at, v_in ->> 'notes', v_sms, coalesce((v_in ->> 'sendSms')::boolean, true));
  return public.contact_json(v_att);
end;
$$;

-- ---------------------------------------------------------------------------
-- Attachments. The browser uploads the file to Storage first (bucket referral-attachments, path <referral id>/<uuid>),
-- then calls attachment_add to record it. The record is refused unless the object really is there.
-- ---------------------------------------------------------------------------
-- File: { fileName, sizeBytes, mimeType, storagePath }
create or replace function api.attachment_add(p_referral uuid, p_file jsonb)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_name text := btrim(coalesce(p_file ->> 'fileName', ''));
  v_path text := coalesce(p_file ->> 'storagePath', '');
  v_mime text := coalesce(p_file ->> 'mimeType', '');
  v_size bigint;
  v_row public.attachments;
begin
  perform public.require_permission('attachment.manage');
  if jsonb_typeof(p_file) <> 'object' then
    raise exception 'Send the file details as an object.' using errcode = '22023';
  end if;
  if not exists (select 1 from public.referrals where id = p_referral) then
    raise exception 'That referral could not be found.' using errcode = 'P0002';
  end if;
  if v_name = '' or length(v_name) > 255 then
    raise exception 'The file needs a name of 255 characters or fewer.' using errcode = '22023';
  end if;
  if (p_file ->> 'sizeBytes') is null or (p_file ->> 'sizeBytes') !~ '^\d{1,10}$' then
    raise exception 'The file size is missing.' using errcode = '22023';
  end if;
  v_size := (p_file ->> 'sizeBytes')::bigint;
  if v_size > 2097152 then
    raise exception 'Files must be 2 MB or smaller.' using errcode = '22023';
  end if;
  if v_mime <> all (array['application/pdf', 'image/jpeg', 'image/png']) then
    raise exception 'Attach a PDF, JPEG or PNG file.' using errcode = '22023';
  end if;
  -- The path must sit under this referral's folder, so a record can never point at another referral's file.
  if v_path !~ ('^' || p_referral::text || '/[0-9a-fA-F-]{36}$') then
    raise exception 'The file was not uploaded to this referral.' using errcode = '22023';
  end if;
  if not exists (select 1 from storage.objects where bucket_id = 'referral-attachments' and name = v_path) then
    raise exception 'The file did not upload. Please try again.' using errcode = '22023';
  end if;

  insert into public.attachments (referral_id, storage_path, file_name, size_bytes, mime_type, uploaded_by)
  values (p_referral, v_path, v_name, v_size, v_mime, public.current_staff_id())
  returning * into v_row;
  perform public.write_audit('update', 'attachment', v_row.id::text, 'Attachment added');
  return public.attachment_json(v_row);
end;
$$;

-- Removes the record and returns its storage path, so the browser can delete the file from Storage.
create or replace function api.attachment_remove(p_id uuid)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_row public.attachments;
begin
  perform public.require_permission('attachment.manage');
  delete from public.attachments where id = p_id returning * into v_row;
  if not found then
    return null;
  end if;
  perform public.write_audit('update', 'attachment', p_id::text, 'Attachment removed');
  return jsonb_build_object('storagePath', v_row.storage_path);
end;
$$;

-- ---------------------------------------------------------------------------
-- Privileges. Helpers are internal. Only the api functions are for the browser.
-- ---------------------------------------------------------------------------
revoke all on function
  public.try_date(text), public.try_timestamptz(text), public.brisbane_day(timestamptz),
  public.status_is_closed(public.referral_status), public.step_due_at(timestamptz, integer),
  public.next_action_for(public.referral_status, public.closed_reason, integer, timestamptz),
  public.derive_age_group(date, timestamptz), public.dedupe_key(text, text, text, date), public.csv_cell(text),
  public.referral_json(public.referrals), public.contact_json(public.contact_attempts),
  public.attachment_json(public.attachments), public.referral_filter_args(jsonb), public.referral_where(),
  public.referral_order(jsonb), public.queue_cadence_sms(uuid, integer),
  public.apply_contact_log(uuid, integer, public.contact_channel, public.contact_outcome, timestamptz, text, uuid, boolean),
  public.apply_status_change(uuid, public.referral_status, text, text, timestamptz, boolean, boolean),
  public.referral_clean_input(jsonb),
  public.insert_referral(jsonb, public.referral_status, integer, text, timestamptz, public.closed_reason, text),
  public.recalc_next_actions()
  from public, anon, authenticated;

revoke all on function
  api.referrals_list(jsonb), api.referrals_summary(jsonb), api.referrals_export_csv(jsonb), api.referral_get(uuid),
  api.referral_possible_duplicates(uuid), api.referrer_referrals(text), api.contacts_list(uuid), api.contacts_list_all(),
  api.attachments_list(uuid), api.referral_create(jsonb), api.referral_create_booked(jsonb, jsonb),
  api.referral_update_details(uuid, jsonb), api.referral_change_status(uuid, jsonb), api.referral_set_urgent(uuid, boolean, text),
  api.referral_set_age_group(uuid, text), api.contact_log(jsonb), api.attachment_add(uuid, jsonb), api.attachment_remove(uuid)
  from public, anon;

grant execute on function
  api.referrals_list(jsonb), api.referrals_summary(jsonb), api.referrals_export_csv(jsonb), api.referral_get(uuid),
  api.referral_possible_duplicates(uuid), api.referrer_referrals(text), api.contacts_list(uuid), api.contacts_list_all(),
  api.attachments_list(uuid), api.referral_create(jsonb), api.referral_create_booked(jsonb, jsonb),
  api.referral_update_details(uuid, jsonb), api.referral_change_status(uuid, jsonb), api.referral_set_urgent(uuid, boolean, text),
  api.referral_set_age_group(uuid, text), api.contact_log(jsonb), api.attachment_add(uuid, jsonb), api.attachment_remove(uuid)
  to authenticated;
