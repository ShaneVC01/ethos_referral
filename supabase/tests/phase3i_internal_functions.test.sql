-- phase3i_internal_functions.test.sql
-- The internal functions behind the public form and the text functions (migration 0022). Self contained and rolled back.
-- Fixture clinic ZZP, orthodontist ZZPO, patient surname "Zzpublic", mobile numbers 04000007xx.

create temp table if not exists t_ids (k text primary key, v text);
grant all on t_ids to public;
create temp table t_pub (k text primary key, j jsonb);
grant all on t_pub to public;

insert into public.clinics (code, name) values ('ZZP', 'Zzpublic Clinic');
insert into public.orthodontists (short_code, full_name) values ('ZZPO', 'Zzpublic Ortho');
insert into t_ids select 'p_clinic', id::text from public.clinics where code = 'ZZP';
insert into t_ids select 'p_ortho', id::text from public.orthodontists where short_code = 'ZZPO';
-- Texting is off by default. These tests turn it on and off inside the transaction.
update public.app_settings set messaging_enabled = false where id = 'default';

create function pg_temp.pubform(p_first text, p_mobile text, p_extra jsonb default '{}'::jsonb) returns jsonb language sql stable as $$
  select jsonb_build_object(
    'version', 1, 'submitter', 'patient',
    'patient', jsonb_build_object('firstName', p_first, 'lastName', 'Zzpublic', 'dob', '2012-05-06', 'guardianName', 'Zz Parent', 'mobile', p_mobile,
                                  'email', 'pub@example.test', 'street', '1 Test St', 'suburb', 'Testville', 'postcode', '4000'),
    'preferences', jsonb_build_object('clinicId', (select v from t_ids where k = 'p_clinic'), 'orthodontistId', 'next_available',
                                      'interpreterLanguage', null, 'femaleOrthodontist', true, 'urgentReason', 'Pain', 'comments', 'Please ring after 3pm'),
    'referrer', jsonb_build_object('practiceName', 'Zzpublic Dental', 'phone', '0700000000', 'email', 'x@example.test', 'address', '2 Test St Testville'),
    'attachments', '[]'::jsonb, 'consent', true) || p_extra
$$;
grant execute on function pg_temp.pubform(text, text, jsonb) to public;

-- 100. The choices the form offers
insert into t_pub select 'choices', internal.public_form_choices();
select pg_temp.check_true((select (j -> 'clinics') @> jsonb_build_array(jsonb_build_object('id', (select v from t_ids where k = 'p_clinic'), 'name', 'Zzpublic Clinic')) from t_pub where k = 'choices'),
  '100.1 the form offers an active clinic');
update public.clinics set active = false where code = 'ZZP';
select pg_temp.check_true((select not ((internal.public_form_choices() -> 'clinics') @> jsonb_build_array(jsonb_build_object('id', (select v from t_ids where k = 'p_clinic'), 'name', 'Zzpublic Clinic')))),
  '100.2 an inactive clinic is not offered');
update public.clinics set active = true where code = 'ZZP';
select pg_temp.check_true((select (j -> 'orthodontists') @> jsonb_build_array(jsonb_build_object('id', (select v from t_ids where k = 'p_ortho'), 'name', 'Zzpublic Ortho')) from t_pub where k = 'choices'),
  '100.3 the form offers an active orthodontist');

-- 101. Who may run them
select pg_temp.check_true(not has_function_privilege('anon', 'internal.public_referral_create(jsonb)', 'execute'), '101.1 anon cannot run the public create');
select pg_temp.check_true(not has_function_privilege('authenticated', 'internal.public_referral_create(jsonb)', 'execute'), '101.2 a signed in user cannot run the public create');
select pg_temp.check_true(has_function_privilege('service_role', 'internal.public_referral_create(jsonb)', 'execute'), '101.3 the service role can run the public create');

-- 102. A referral from the public form
insert into t_pub select 'created', internal.public_referral_create(pg_temp.pubform('Pub1', '0400000701'));
select pg_temp.check_true((select (j ->> 'reference') like 'REF-%' and (j -> 'messageId') = 'null'::jsonb from t_pub where k = 'created'), '102.1 it returns a reference and queues no text while texting is off');
select pg_temp.check_true(exists (select 1 from public.referrals r where r.id = (select (j ->> 'id')::uuid from t_pub where k = 'created')
    and r.source = 'ethos_online' and r.status = 'new' and r.current_step = 0 and r.next_action_at is not null
    and r.preferred_clinic_id = (select v::uuid from t_ids where k = 'p_clinic') and r.preferred_orthodontist_is_next_available
    and r.flag_urgent and r.flag_female_ortho_requested and r.phone = '0400000701' and r.age_group = 'Y'
    and r.referrer_text ->> 'name' = 'Zzpublic Dental' and r.comments like '%Guardian: Zz Parent%' and r.comments like '%Urgent: Pain%'),
  '102.2 the referral is stored as a new ethos_online referral with the choices, flags and referrer');
select pg_temp.check_true(exists (select 1 from public.audit_log a where a.entity_id = (select j ->> 'id' from t_pub where k = 'created') and a.actor_name = 'Public form' and a.summary not like '%Zzpublic%'),
  '102.3 an audit row is written for the Public form without the patient name');
insert into t_pub select 'again', internal.public_referral_create(pg_temp.pubform('Pub1', '0400000701'));
select pg_temp.check_true(exists (select 1 from public.referrals r where r.id = (select (j ->> 'id')::uuid from t_pub where k = 'again') and r.comments like '%Possible duplicate%'),
  '102.4 the same patient again within 90 days is kept and flagged as a possible duplicate');
select pg_temp.expect_error($$select internal.public_referral_create(pg_temp.pubform('Pub2', '0400000702', '{"consent": false}'))$$, '22023', '102.5 no consent is refused');
select pg_temp.expect_error($$select internal.public_referral_create(pg_temp.pubform('Pub3', '12345'))$$, '22023', '102.6 a bad mobile is refused');
select pg_temp.expect_error($$select internal.public_referral_create(jsonb_set(pg_temp.pubform('Pub4', '0400000704'), '{preferences,clinicId}', '"clin_bp"'))$$, '22023', '102.7 a clinic that is not in the list is refused');

-- 102b. The one page form (migration 0024): the referrer is a person at a practice, and the postcode may be empty
insert into t_pub select 'person', internal.public_referral_create(
  jsonb_set(jsonb_set(pg_temp.pubform('Pub5', '0400000705', '{"submitter": "practice"}'), '{patient,postcode}', '""'),
    '{referrer}', jsonb_build_object('firstName', 'Zzjane', 'lastName', 'Zzsmith', 'practiceName', 'Zzpublic Dental', 'phone', '0700000000', 'email', 'x@example.test', 'street', '2 Test St', 'suburb', 'Testville')));
select pg_temp.check_true(exists (select 1 from public.referrals r where r.id = (select (j ->> 'id')::uuid from t_pub where k = 'person')
    and r.referrer_text ->> 'name' = 'Zzjane Zzsmith' and r.referrer_text ->> 'address' = 'Zzpublic Dental, 2 Test St, Testville'
    and r.address = '1 Test St, Testville' and r.submission_type = 'referring_patient'),
  '102.8 the referrer is stored as a person with the practice and street in the address, and an empty postcode leaves no trailing space');
insert into t_pub select 'noname', internal.public_referral_create(
  jsonb_set(pg_temp.pubform('Pub6', '0400000706', '{"submitter": "practice"}'), '{referrer}',
    jsonb_build_object('firstName', 'Zzjo', 'lastName', 'Zzlee', 'practiceName', null, 'phone', '0700000000', 'email', 'x@example.test', 'street', '3 Test St', 'suburb', 'Testville')));
select pg_temp.check_true(exists (select 1 from public.referrals r where r.id = (select (j ->> 'id')::uuid from t_pub where k = 'noname')
    and r.referrer_text ->> 'name' = 'Zzjo Zzlee' and r.referrer_text ->> 'address' = '3 Test St, Testville'),
  '102.9 a referrer with no practice name has just the street and suburb as the address');

-- 103. Attachments
insert into storage.objects (bucket_id, name) values ('referral-attachments', (select (j ->> 'id') from t_pub where k = 'created') || '/11111111-1111-1111-1111-111111111111');
select pg_temp.check_true(
  internal.public_referral_attach((select (j ->> 'id')::uuid from t_pub where k = 'created'),
    jsonb_build_array(
      jsonb_build_object('path', (select (j ->> 'id') from t_pub where k = 'created') || '/11111111-1111-1111-1111-111111111111', 'fileName', 'scan.pdf', 'sizeBytes', 1000, 'mimeType', 'application/pdf'),
      jsonb_build_object('path', (select (j ->> 'id') from t_pub where k = 'created') || '/22222222-2222-2222-2222-222222222222', 'fileName', 'gone.pdf', 'sizeBytes', 1000, 'mimeType', 'application/pdf'),
      jsonb_build_object('path', 'elsewhere/11111111-1111-1111-1111-111111111111', 'fileName', 'other.pdf', 'sizeBytes', 1000, 'mimeType', 'application/pdf')), 2) = 1,
  '103.1 only the file that exists under this referral is recorded');
select pg_temp.check_true(exists (select 1 from public.referrals r where r.id = (select (j ->> 'id')::uuid from t_pub where k = 'created') and r.comments like '%2 attachments could not be uploaded%'),
  '103.2 files that failed to upload leave a note on the referral');

-- 104. Texts
insert into public.sms_messages (referral_id, direction, template_key, body, to_phone, status)
select (j ->> 'id')::uuid, 'outbound', null, 'Hello', '0400000701', 'queued' from t_pub where k = 'created';
insert into public.sms_messages (referral_id, direction, template_key, body, to_phone, status)
select (j ->> 'id')::uuid, 'outbound', null, 'Hello', '123', 'queued' from t_pub where k = 'created';
insert into t_ids select 'sms_ok', id::text from public.sms_messages where to_phone = '0400000701' and direction = 'outbound' and status = 'queued' limit 1;
insert into t_ids select 'sms_bad', id::text from public.sms_messages where to_phone = '123' and direction = 'outbound' limit 1;
select pg_temp.check_true((internal.sms_take_for_send((select v::uuid from t_ids where k = 'sms_ok')) ->> 'reason') = 'texting_off', '104.1 nothing is claimed for sending while texting is off');
update public.app_settings set messaging_enabled = true where id = 'default';
-- A send needs a confirmed Coax location for the clinic (migration 0034). Without one the text fails, see phase3o.
insert into public.coax_locations (coax_location_id, name, clinic_id) values ('zz-loc-1', 'Zzpublic Location', (select v::uuid from t_ids where k = 'p_clinic'));
select pg_temp.check_true((internal.sms_take_for_send((select v::uuid from t_ids where k = 'sms_ok')) ->> 'send') = 'true', '104.2 with texting on a queued text is claimed');
insert into t_pub select 'bad', internal.sms_take_for_send((select v::uuid from t_ids where k = 'sms_bad'));
select pg_temp.check_true((select j ->> 'reason' from t_pub where k = 'bad') = 'invalid_mobile'
  and exists (select 1 from public.sms_messages where id = (select v::uuid from t_ids where k = 'sms_bad') and status = 'failed' and needs_review), '104.3 an invalid mobile fails and goes to the Inbox');
select internal.sms_record_result((select v::uuid from t_ids where k = 'sms_ok'), true, 'coax-zz-1', null);
select pg_temp.check_true(exists (select 1 from public.sms_messages where id = (select v::uuid from t_ids where k = 'sms_ok') and status = 'sent' and coax_id = 'coax-zz-1'), '104.4 a good send is recorded');
select pg_temp.check_true(internal.sms_delivery('coax-zz-1', 'delivered', null) = 'delivered' and internal.sms_delivery('coax-nobody', 'delivered', null) = 'unknown', '104.5 a delivery status updates the text, and an unknown id is ignored');
select internal.sms_delivery('coax-zz-1', 'failed', 'Handset off');
select pg_temp.check_true(exists (select 1 from public.sms_messages where coax_id = 'coax-zz-1' and status = 'failed' and error = 'Handset off' and needs_review), '104.6 a failed delivery goes to the Inbox with its reason');
insert into t_pub select 'reply', internal.sms_inbound('0400 000 701', 'Yes please book me in');
select pg_temp.check_true((select j ->> 'needsReview' from t_pub where k = 'reply') = 'true'
  and exists (select 1 from public.sms_messages m where m.direction = 'inbound' and m.from_phone = '0400000701' and m.referral_id is not null and m.needs_review), '104.7 a reply that asks to book is matched by mobile and flagged');
select pg_temp.check_true((internal.sms_inbound('0499999999', 'hello') ->> 'matched') = 'false', '104.8 a reply from an unknown mobile is kept unmatched');
update public.app_settings set messaging_enabled = false where id = 'default';
