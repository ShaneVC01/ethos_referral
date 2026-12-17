-- 0022_internal_edge_functions.sql
-- The functions the Edge Functions call. They live in schema internal, which only service_role can use (0003), so the
-- browser can never run them. Each one does all of its own checking: the Edge Function is the front door (Turnstile, file
-- checks, webhook signature), and these are the only place the data changes.
--
--   internal.public_form_choices()                      the clinics and orthodontists the public form offers
--   internal.public_referral_create(jsonb)              one referral from the public form, with Coax #1 queued when texting is on
--   internal.public_referral_attach(uuid, jsonb, int)   attachment rows for files the function uploaded
--   internal.sms_take_for_send(uuid)                    claims one queued text for sending, or says why not
--   internal.sms_record_result(uuid, bool, text, text)  the answer from Coax for one send
--   internal.sms_delivery(text, text, text)             a Coax delivery status
--   internal.sms_inbound(text, text)                    a reply from a patient or parent
--
-- The old cadence-scheduler function is gone. The queue works out what is due when it is read, staff log each call, and the
-- final call closes the referral on the server (apply_contact_log), so nothing needs to run on a timer and nothing closes a
-- referral without a logged call.

-- ---------------------------------------------------------------------------
-- What the public form offers. Active clinics, and orthodontists who are active and have started.
-- ---------------------------------------------------------------------------
create or replace function internal.public_form_choices()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'clinics', coalesce((select jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name) order by c.name) from public.clinics c where c.active), '[]'::jsonb),
    'orthodontists', coalesce((select jsonb_agg(jsonb_build_object('id', o.id, 'name', o.full_name) order by o.full_name)
                               from public.orthodontists o
                               where o.active and (o.start_date is null or o.start_date <= public.brisbane_day(now()))), '[]'::jsonb));
$$;

-- ---------------------------------------------------------------------------
-- One referral from the public form. Input is the form payload (the Edge Function has already checked its shape and the
-- Turnstile token). Everything is checked again here. Returns { id, reference, messageId }, never patient data.
-- messageId is the queued Coax #1 text, or null when texting is off.
-- ---------------------------------------------------------------------------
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

  v_clean := public.referral_clean_input(jsonb_build_object(
    'source', 'ethos_online',
    'submissionType', case when p ->> 'submitter' = 'practice' then 'referring_patient' else 'new_appointment' end,
    'patientFirstName', v_pat ->> 'firstName',
    'patientLastName', v_pat ->> 'lastName',
    'dob', v_pat ->> 'dob',
    'phone', v_pat ->> 'mobile',
    'contactPerson', v_guardian,
    'email', v_pat ->> 'email',
    'address', concat(v_pat ->> 'street', ', ', v_pat ->> 'suburb', ' ', v_pat ->> 'postcode'),
    'preferredClinicId', case when v_nearest then null else v_clinic end,
    'preferredClinicIsNearest', v_nearest,
    'preferredOrthodontistId', case when v_next then null else v_ortho end,
    'preferredOrthodontistIsNextAvailable', v_next,
    'referrerText', case when jsonb_typeof(v_ref) = 'object'
                         then jsonb_build_object('name', v_ref ->> 'practiceName', 'address', v_ref ->> 'address', 'phone', v_ref ->> 'phone', 'email', v_ref ->> 'email') end,
    'comments', v_comments,
    'flags', jsonb_build_object('urgent', v_urgent is not null, 'languageSupport', v_language is not null,
                                'femaleOrthoRequested', coalesce((v_pref ->> 'femaleOrthodontist')::boolean, false))) ||
    jsonb_build_object('urgentReason', v_urgent));

  v_row := public.insert_referral(v_clean, 'new', 0, null, null, null, v_comments);
  -- Coax #1 goes out at receipt when texting is on. With texting off this returns null and nothing is queued.
  v_message := public.queue_cadence_sms(v_row.id, 0);

  insert into public.audit_log (actor_id, actor_name, action, entity_type, entity_id, summary)
  values (null, 'Public form', 'create', 'referral', v_row.id::text,
          'Referral ' || v_row.reference_number || ' received from the public form' || case when v_dupe then ', flagged as a possible duplicate' else '' end);

  return jsonb_build_object('id', v_row.id, 'reference', v_row.reference_number, 'messageId', v_message);
end;
$$;

-- ---------------------------------------------------------------------------
-- Attachments the Edge Function uploaded to <referral id>/<uuid>. p_files: [{ path, fileName, sizeBytes, mimeType }].
-- Only objects that really exist under this referral's folder are recorded. p_missing is how many files failed to upload:
-- it leaves a plain note on the referral so staff know to ask for them again.
-- ---------------------------------------------------------------------------
create or replace function internal.public_referral_attach(p_referral uuid, p_files jsonb, p_missing integer default 0)
returns integer
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  f jsonb;
  v_path text;
  v_count integer := 0;
begin
  if not exists (select 1 from public.referrals r where r.id = p_referral and r.source = 'ethos_online') then
    raise exception 'That referral could not be found.' using errcode = 'P0002';
  end if;
  for f in select * from jsonb_array_elements(coalesce(p_files, '[]'::jsonb)) loop
    v_path := f ->> 'path';
    continue when v_path is null or v_path !~ ('^' || p_referral::text || '/[0-9a-fA-F-]{36}$');
    continue when (f ->> 'mimeType') <> all (array['application/pdf', 'image/jpeg', 'image/png']);
    continue when coalesce((f ->> 'sizeBytes')::bigint, 0) not between 1 and 2097152;
    continue when not exists (select 1 from storage.objects o where o.bucket_id = 'referral-attachments' and o.name = v_path);
    insert into public.attachments (referral_id, storage_path, file_name, size_bytes, mime_type, uploaded_by)
    values (p_referral, v_path, left(btrim(coalesce(f ->> 'fileName', 'attachment')), 255), (f ->> 'sizeBytes')::bigint, f ->> 'mimeType', null);
    v_count := v_count + 1;
  end loop;
  if coalesce(p_missing, 0) > 0 then
    update public.referrals
    set comments = concat_ws(E'\n', comments, p_missing || ' attachment' || case when p_missing = 1 then '' else 's' end || ' could not be uploaded with the form. Ask the sender to send again.')
    where id = p_referral;
  end if;
  return v_count;
end;
$$;

-- ---------------------------------------------------------------------------
-- Texts. coax-send claims a queued text here, sends it, then reports the answer with sms_record_result.
-- Returns { skipped, reason } when nothing should be sent, or { send: true, to, body } when it should.
-- ---------------------------------------------------------------------------
create or replace function internal.sms_take_for_send(p_message uuid)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  m public.sms_messages;
  v_to text;
begin
  select * into m from public.sms_messages where id = p_message for update;
  if not found then
    return jsonb_build_object('skipped', true, 'reason', 'not_found');
  end if;
  if m.direction <> 'outbound' or m.status not in ('queued', 'failed') then
    return jsonb_build_object('skipped', true, 'reason', 'already_' || m.status::text);
  end if;
  if not public.messaging_enabled() then
    return jsonb_build_object('skipped', true, 'reason', 'texting_off');
  end if;
  v_to := public.digits_only(m.to_phone);
  if v_to is null or v_to !~ '^04\d{8}$' then
    update public.sms_messages set status = 'failed', error = 'Invalid mobile number', needs_review = true where id = p_message;
    insert into public.audit_log (actor_id, actor_name, action, entity_type, entity_id, summary)
    values (null, 'Coax', 'sms_failed', 'sms_message', p_message::text, 'Text failed: invalid mobile number');
    return jsonb_build_object('skipped', true, 'reason', 'invalid_mobile');
  end if;
  return jsonb_build_object('send', true, 'to', v_to, 'body', m.body);
end;
$$;

create or replace function internal.sms_record_result(p_message uuid, p_ok boolean, p_coax_id text, p_error text)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
begin
  if p_ok then
    update public.sms_messages set status = 'sent', coax_id = p_coax_id, error = null, needs_review = false where id = p_message and direction = 'outbound';
    insert into public.audit_log (actor_id, actor_name, action, entity_type, entity_id, summary) values (null, 'Coax', 'sms_sent', 'sms_message', p_message::text, 'Text sent');
  else
    update public.sms_messages set status = 'failed', error = left(coalesce(p_error, 'Text could not be sent'), 200), needs_review = true where id = p_message and direction = 'outbound';
    insert into public.audit_log (actor_id, actor_name, action, entity_type, entity_id, summary)
    values (null, 'Coax', 'sms_failed', 'sms_message', p_message::text, 'Text failed: ' || left(coalesce(p_error, 'Text could not be sent'), 200));
  end if;
end;
$$;

-- A Coax delivery status. Returns the status written, or 'unknown' when no text carries that Coax id.
create or replace function internal.sms_delivery(p_coax_id text, p_status text, p_error text)
returns text
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_id uuid;
begin
  select id into v_id from public.sms_messages where coax_id = p_coax_id;
  if v_id is null then
    return 'unknown';
  end if;
  if p_status = 'delivered' then
    update public.sms_messages set status = 'delivered', error = null, needs_review = false where id = v_id;
    return 'delivered';
  end if;
  update public.sms_messages set status = 'failed', error = left(coalesce(nullif(btrim(p_error), ''), 'Delivery failed'), 200), needs_review = true where id = v_id;
  insert into public.audit_log (actor_id, actor_name, action, entity_type, entity_id, summary)
  values (null, 'Coax', 'sms_failed', 'sms_message', v_id::text, 'Text failed: ' || left(coalesce(nullif(btrim(p_error), ''), 'Delivery failed'), 200));
  return 'failed';
end;
$$;

-- A reply. It is matched to the newest referral with the same mobile (last nine digits), never by name. A reply that asks to
-- book, or that matches no referral, is flagged for the Inbox.
create or replace function internal.sms_inbound(p_from text, p_body text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_phone text := public.digits_only(p_from);
  v_last9 text := right(coalesce(v_phone, ''), 9);
  v_referral uuid;
  v_out uuid;
  v_review boolean;
  v_id uuid;
begin
  if length(v_last9) = 9 then
    select r.id into v_referral from public.referrals r where r.phone like '%' || v_last9 order by r.received_at desc limit 1;
  end if;
  if v_referral is not null then
    select m.id into v_out from public.sms_messages m where m.referral_id = v_referral and m.direction = 'outbound' order by m.created_at desc limit 1;
  end if;
  v_review := public.is_booking_request(p_body) or v_referral is null;
  insert into public.sms_messages (referral_id, direction, body, from_phone, status, in_reply_to_id, needs_review)
  values (v_referral, 'inbound', left(coalesce(p_body, ''), 1600), v_phone, 'received', v_out, v_review)
  returning id into v_id;
  insert into public.audit_log (actor_id, actor_name, action, entity_type, entity_id, summary)
  values (null, 'Coax', 'sms_received', 'sms_message', v_id::text,
          case when v_referral is null then 'Reply received, not matched to a referral'
               when public.is_booking_request(p_body) then 'Reply received, asks to book' else 'Reply received' end);
  return jsonb_build_object('matched', v_referral is not null, 'needsReview', v_review);
end;
$$;

revoke all on function
  internal.public_form_choices(), internal.public_referral_create(jsonb), internal.public_referral_attach(uuid, jsonb, integer),
  internal.sms_take_for_send(uuid), internal.sms_record_result(uuid, boolean, text, text), internal.sms_delivery(text, text, text),
  internal.sms_inbound(text, text)
  from public, anon, authenticated;
grant execute on function
  internal.public_form_choices(), internal.public_referral_create(jsonb), internal.public_referral_attach(uuid, jsonb, integer),
  internal.sms_take_for_send(uuid), internal.sms_record_result(uuid, boolean, text, text), internal.sms_delivery(text, text, text),
  internal.sms_inbound(text, text)
  to service_role;
