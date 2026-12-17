-- phase2c_referrals.test.sql
-- Referrals, the contact log with the cadence rules, and attachments (migration 0008).
-- Self contained, rolled back, safe on a populated database. See scripts/db-test.mjs.
-- Fixture ids end in e1 to e3 and f3. Every fixture name carries "Zzquill" so it never clashes with real data.

create temp table if not exists t_ids (k text primary key, v text);
grant all on t_ids to public;

-- A referral input with the fields every test needs. Extra keys override the base.
create function pg_temp.ref_input(p_first text, p_last text, p_extra jsonb default '{}'::jsonb) returns jsonb language sql as $$
  select jsonb_build_object('source', 'email', 'receivedAt', '2030-03-10T01:00:00Z', 'patientFirstName', p_first, 'patientLastName', p_last) || p_extra
$$;
grant execute on function pg_temp.ref_input(text, text, jsonb) to public;

-- ---------------------------------------------------------------------------
-- Setup (as the table owner)
-- ---------------------------------------------------------------------------
do $$
begin
  if not (select bootstrap_completed from public.app_settings where id = 'default') then
    insert into auth.users (id, email, raw_user_meta_data)
    values ('00000000-0000-0000-0000-0000000000f3', 'founder4@fixture.test', '{"full_name":"Fixture Founder Four"}');
  end if;
end $$;

insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-0000000000e1', 'zzquill.manager@ethosorthodontics.com.au', '{"full_name":"Zzquill Manager"}'),
  ('00000000-0000-0000-0000-0000000000e2', 'zzquill.agent@ethosorthodontics.com.au', '{"full_name":"Zzquill Agent"}'),
  ('00000000-0000-0000-0000-0000000000e3', 'zzquill.off@ethosorthodontics.com.au', '{"full_name":"Zzquill Off"}');
update public.profiles set role_key = 'manager' where auth_user_id = '00000000-0000-0000-0000-0000000000e1';
update public.profiles set role_key = 'agent' where auth_user_id in ('00000000-0000-0000-0000-0000000000e2', '00000000-0000-0000-0000-0000000000e3');
update public.profiles set status = 'deactivated' where auth_user_id = '00000000-0000-0000-0000-0000000000e3';

-- Earlier test files change the cadence inside this same transaction, so start from the shipped defaults.
update public.cadence_steps set offset_amount = 0, offset_unit = 'day' where step = 0;
update public.cadence_steps set offset_amount = 1, offset_unit = 'day' where step = 1;
update public.cadence_steps set offset_amount = 14, offset_unit = 'day' where step = 2;
update public.cadence_steps set offset_amount = 3, offset_unit = 'month' where step = 3;
update public.app_settings set close_unsuccessful_after_final = true, notify_referrer_on_unsuccessful = true where id = 'default';

insert into public.clinics (code, name) values ('ZQC', 'Zzquill Clinic');
insert into public.orthodontists (short_code, full_name) values ('ZQO', 'Zzquill Ortho');
insert into public.referrers (id, first_name, last_name, type, segment) values ('R9999001', 'Rita', 'Zzquillref', 'GP', 'Core');
insert into t_ids select 'q_clinic', id::text from public.clinics where code = 'ZQC';
insert into t_ids select 'q_ortho', id::text from public.orthodontists where short_code = 'ZQO';

-- ---------------------------------------------------------------------------
-- 19. Who may call what
-- ---------------------------------------------------------------------------
select pg_temp.as_anon();
select pg_temp.expect_error($$select api.referrals_list()$$, '42501', '19.1 anon cannot list referrals');
select pg_temp.expect_error($$select api.referral_get(gen_random_uuid())$$, '42501', '19.2 anon cannot read a referral');
select pg_temp.expect_error($$select api.referral_create('{}'::jsonb)$$, '42501', '19.3 anon cannot create a referral');
select pg_temp.expect_error($$select api.contact_log('{}'::jsonb)$$, '42501', '19.4 anon cannot log a contact');
select pg_temp.expect_error($$select api.referrals_export_csv()$$, '42501', '19.5 anon cannot export');
select pg_temp.as_owner();
-- CSV export is its own permission (0070). These suites export as a manager or an agent, so grant it for the run.
insert into public.role_permissions (role_key, permission_key) values ('manager', 'referral.export'), ('agent', 'referral.export') on conflict do nothing;

select pg_temp.as_user('00000000-0000-0000-0000-0000000000e3');
select pg_temp.expect_error($$select api.referrals_list()$$, '42501', '19.6 a deactivated user lists no referrals');
select pg_temp.expect_error($$select api.referral_create('{}'::jsonb)$$, '42501', '19.7 a deactivated user creates nothing');
select pg_temp.expect_error($$select api.contacts_list_all()$$, '42501', '19.8 a deactivated user reads no contacts');
select pg_temp.expect_error($$select api.attachments_list(gen_random_uuid())$$, '42501', '19.9 a deactivated user reads no attachments');
select pg_temp.as_owner();

-- ---------------------------------------------------------------------------
-- 20. Rules in the helper functions (as the table owner)
-- ---------------------------------------------------------------------------
select pg_temp.check_true(
  public.derive_age_group(date '2008-03-10', timestamptz '2026-03-10 00:00:00+10') = 'A'
  and public.derive_age_group(date '2008-03-11', timestamptz '2026-03-10 00:00:00+10') = 'Y'
  and public.derive_age_group(date '2014-03-10', timestamptz '2026-03-10 00:00:00+10') = 'Y'
  and public.derive_age_group(date '2014-03-11', timestamptz '2026-03-10 00:00:00+10') = 'C'
  and public.derive_age_group(null, now()) is null,
  '20.1 the age group changes on the 18th and 12th birthday, and is null with no date of birth');
select pg_temp.check_true(
  public.dedupe_key('Jane', 'Smith-Jones', '+61 412 345 678', date '2010-01-05') = 'smithjones|jane|412345678|2010-01-05'
  and public.dedupe_key('Jane', 'Smith', null, null) = 'smith|jane|',
  '20.2 the dedupe key is last name, first name, last 9 phone digits and the date of birth when known');
select pg_temp.check_true(
  public.step_due_at(timestamptz '2026-01-31 10:00:00+10', 1) = timestamptz '2026-02-01 10:00:00+10'
  and public.step_due_at(timestamptz '2026-01-31 10:00:00+10', 3) = timestamptz '2026-04-30 10:00:00+10'
  and public.step_due_at(timestamptz '2026-01-31 10:00:00+10', 0) = timestamptz '2026-01-31 10:00:00+10',
  '20.3 cadence steps are due 0 days, 1 day and 3 calendar months (clamped to month end) after receipt');
select pg_temp.check_true(
  public.next_action_for('new', null, 1, timestamptz '2026-01-31 10:00:00+10') = timestamptz '2026-02-01 10:00:00+10'
  and public.next_action_for('booked', 'booked', 4, now()) is null
  and public.next_action_for('contacting', null, 4, now()) is null
  and public.next_action_for('unsuccessful', 'returned', 2, now()) is null
  and public.next_action_for('to_call_us', null, 2, timestamptz '2026-01-31 10:00:00+10') is not null,
  '20.4 a closed or finished referral has no next action, and to call us stays open');
select pg_temp.check_true(
  public.csv_cell('a,b') = '"a,b"' and public.csv_cell('say "hi"') = '"say ""hi"""' and public.csv_cell(null) = '' and public.csv_cell('plain') = 'plain',
  '20.5 CSV cells are quoted when they hold a comma or a quote');

-- ---------------------------------------------------------------------------
-- 21. Create
-- ---------------------------------------------------------------------------
select pg_temp.as_user('00000000-0000-0000-0000-0000000000e2');

insert into t_ids select 'a_ava', api.referral_create(pg_temp.ref_input(' Ava ', 'Zzquill', jsonb_build_object(
  'phone', '0412 345 678', 'dob', '2000-01-01', 'preferredClinicId', (select v from t_ids where k = 'q_clinic'),
  'preferredOrthodontistId', (select v from t_ids where k = 'q_ortho'), 'referrerId', 'R9999001', 'address', '1 Test St',
  'flags', jsonb_build_object('existingPatient', true)))) ->> 'id';
select pg_temp.check_true((select v from t_ids where k = 'a_ava') is not null, '21.1 an agent creates a referral');
select pg_temp.check_true(
  (api.referral_get((select v from t_ids where k = 'a_ava')::uuid) ->> 'referenceNumber') ~ '^REF-\d{4}-\d{6}$'
  and (api.referral_get((select v from t_ids where k = 'a_ava')::uuid) ->> 'patientFirstName') = 'Ava'
  and (api.referral_get((select v from t_ids where k = 'a_ava')::uuid) ->> 'phone') = '0412345678'
  and (api.referral_get((select v from t_ids where k = 'a_ava')::uuid) ->> 'status') = 'new'
  and (api.referral_get((select v from t_ids where k = 'a_ava')::uuid) ->> 'currentStep') = '0'
  and (api.referral_get((select v from t_ids where k = 'a_ava')::uuid) ->> 'ageGroup') = 'A'
  and (api.referral_get((select v from t_ids where k = 'a_ava')::uuid) ->> 'ageGroupOverridden') = 'false'
  and (api.referral_get((select v from t_ids where k = 'a_ava')::uuid) ->> 'dedupeKey') = 'zzquill|ava|412345678|2000-01-01'
  and (api.referral_get((select v from t_ids where k = 'a_ava')::uuid) -> 'flags' ->> 'existingPatient') = 'true',
  '21.2 the server sets the reference, status, step, age group and dedupe key and tidies the name and phone');
select pg_temp.check_true(
  (api.referral_get((select v from t_ids where k = 'a_ava')::uuid) ->> 'nextActionAt')::timestamptz = timestamptz '2030-03-10T01:00:00Z'
  and (api.referral_get((select v from t_ids where k = 'a_ava')::uuid) ->> 'createdBy')::uuid
      = (select id from public.profiles where auth_user_id = '00000000-0000-0000-0000-0000000000e2'),
  '21.3 a new referral is due at once and the creator is taken from the session');
select pg_temp.check_true(api.referral_get(gen_random_uuid()) is null, '21.4 an unknown referral comes back as null');

select pg_temp.expect_error($$select api.referral_create(pg_temp.ref_input('', 'Zzquill'))$$, '22023', '21.5 a referral needs a first name');
select pg_temp.expect_error($$select api.referral_create(pg_temp.ref_input('Ann', ' '))$$, '22023', '21.6 a referral needs a last name');
select pg_temp.expect_error($$select api.referral_create(pg_temp.ref_input('Ann', 'Zzquill', '{"dob":"31/12/2000"}'))$$, '22023', '21.7 the date of birth must be YYYY-MM-DD');
select pg_temp.expect_error($$select api.referral_create(pg_temp.ref_input('Ann', 'Zzquill', jsonb_build_object('dob', (current_date + 5)::text)))$$, '22023', '21.8 the date of birth cannot be in the future');
select pg_temp.expect_error($$select api.referral_create(pg_temp.ref_input('Ann', 'Zzquill', '{"source":"carrier_pigeon"}'))$$, '22023', '21.9 an unknown source is refused');
select pg_temp.expect_error($$select api.referral_create(pg_temp.ref_input('Ann', 'Zzquill', jsonb_build_object('preferredClinicId', gen_random_uuid())))$$, '22023', '21.10 an unknown clinic is refused');
select pg_temp.expect_error($$select api.referral_create(pg_temp.ref_input('Ann', 'Zzquill', '{"preferredClinicId":"abc"}'))$$, '22023', '21.11 a clinic id that is not a uuid is refused, not trusted');
select pg_temp.expect_error($$select api.referral_create(pg_temp.ref_input('Ann', 'Zzquill', '{"referrerId":"R0"}'))$$, '22023', '21.12 an unknown referrer is refused');
select pg_temp.expect_error($$select api.referral_create(pg_temp.ref_input('Ann', 'Zzquill', '{"status":"booked"}'))$$, '22023', '21.13 a new referral cannot start closed');
select pg_temp.expect_error($$select api.referral_create(pg_temp.ref_input('Ann', 'Zzquill', '{"ageGroup":"Z"}'))$$, '22023', '21.14 the age group is A, Y or C');
select pg_temp.expect_error($$select api.referral_create(pg_temp.ref_input('Ann', 'Zzquill', '{"receivedAt":"yesterday-ish"}'))$$, '22023', '21.15 the received date must be a date');
select pg_temp.expect_error($$select api.referral_create('[]'::jsonb)$$, '22023', '21.16 the referral must be an object');

-- Typed referrer, nearest clinic, an override and a lenient phone.
insert into t_ids select 'a_cal', api.referral_create(pg_temp.ref_input('Cal', 'Zzquill', jsonb_build_object(
  'receivedAt', '2030-03-14T01:00:00Z', 'phone', '12', 'dob', '2010-06-01', 'ageGroup', 'A', 'address', ' 1 Test  St ',
  'preferredClinicIsNearest', true, 'referrerText', jsonb_build_object('name', ' Dr Typed ', 'phone', '0711111111')))) ->> 'id';
select pg_temp.check_true(
  (api.referral_get((select v from t_ids where k = 'a_cal')::uuid) -> 'referrerText' ->> 'name') = 'Dr Typed'
  and (api.referral_get((select v from t_ids where k = 'a_cal')::uuid) -> 'referrerText' -> 'address') = 'null'::jsonb
  and (api.referral_get((select v from t_ids where k = 'a_cal')::uuid) ->> 'referrerId') is null
  and (api.referral_get((select v from t_ids where k = 'a_cal')::uuid) ->> 'preferredClinicIsNearest') = 'true',
  '21.17 a typed referrer is kept with all four keys and nearest clinic is kept when no clinic is chosen');
select pg_temp.check_true(
  (api.referral_get((select v from t_ids where k = 'a_cal')::uuid) ->> 'ageGroup') = 'A'
  and (api.referral_get((select v from t_ids where k = 'a_cal')::uuid) ->> 'ageGroupOverridden') = 'true'
  and (api.referral_get((select v from t_ids where k = 'a_cal')::uuid) ->> 'phone') = '12',
  '21.18 an age group sent with the referral is an override, and a short phone is kept rather than refused');

insert into t_ids select 'a_ben', api.referral_create(pg_temp.ref_input('Ben', 'Zzquill', jsonb_build_object(
  'receivedAt', '2030-03-12T01:00:00Z', 'phone', '+61 412 345 678', 'status', 'to_call_us'))) ->> 'id';
insert into t_ids select 'a_eve', api.referral_create(pg_temp.ref_input('Eve', 'Zzquill', jsonb_build_object(
  'receivedAt', '2030-03-16T01:00:00Z', 'address', '1 test st', 'preferredClinicId', (select v from t_ids where k = 'q_clinic'),
  'flags', jsonb_build_object('urgent', true), 'urgentReason', 'Pain'))) ->> 'id';
select pg_temp.check_true(
  (api.referral_get((select v from t_ids where k = 'a_ben')::uuid) ->> 'phone') = '0412345678'
  and (api.referral_get((select v from t_ids where k = 'a_ben')::uuid) ->> 'status') = 'to_call_us'
  and (api.referral_get((select v from t_ids where k = 'a_eve')::uuid) -> 'flags' ->> 'urgent') = 'true'
  and (api.referral_get((select v from t_ids where k = 'a_eve')::uuid) ->> 'urgentReason') = 'Pain',
  '21.19 +61 numbers become 0 numbers, the to call us start is allowed and an urgent start keeps its reason');
select pg_temp.as_owner();
select pg_temp.check_true(
  (select count(*) from public.audit_log where entity_type = 'referral' and entity_id = (select v from t_ids where k = 'a_ava')
     and action = 'create' and summary = 'Referral ' || (select reference_number from public.referrals where id = (select v from t_ids where k = 'a_ava')::uuid) || ' created') = 1,
  '21.20 creation is in the audit log with the reference and no patient name');
select pg_temp.check_true((select count(*) from public.sms_messages where referral_id = (select v from t_ids where k = 'a_ava')::uuid) = 0,
  '21.21 creating a referral queues no text yet (the cadence sends the first text in Phase 3)');

-- ---------------------------------------------------------------------------
-- 22. Edit details
-- ---------------------------------------------------------------------------
select pg_temp.as_user('00000000-0000-0000-0000-0000000000e2');
select pg_temp.expect_error(format($f$select api.referral_update_details(%L::uuid, '{"patientFirstName":""}'::jsonb)$f$, (select v from t_ids where k = 'a_ava')), '22023', '22.1 the first name cannot be blanked');
select pg_temp.expect_error(format($f$select api.referral_update_details(%L::uuid, '{"phone":"123"}'::jsonb)$f$, (select v from t_ids where k = 'a_ava')), '22023', '22.2 an edit to a bad phone is refused');
select pg_temp.expect_error(format($f$select api.referral_update_details(%L::uuid, '{"email":"nope"}'::jsonb)$f$, (select v from t_ids where k = 'a_ava')), '22023', '22.3 an edit to a bad email is refused');
select pg_temp.expect_error(format($f$select api.referral_update_details(%L::uuid, '{"dob":"2000-13-45"}'::jsonb)$f$, (select v from t_ids where k = 'a_ava')), '22023', '22.4 an impossible date of birth is refused');
select pg_temp.expect_error(format($f$select api.referral_update_details(%L::uuid, '{"referrerId":"R0"}'::jsonb)$f$, (select v from t_ids where k = 'a_ava')), '22023', '22.5 an unknown referrer is refused');
select pg_temp.expect_error(format($f$select api.referral_update_details(%L::uuid, '[]'::jsonb)$f$, (select v from t_ids where k = 'a_ava')), '22023', '22.6 the patch must be an object');
select pg_temp.expect_error($$select api.referral_update_details(gen_random_uuid(), '{"comments":"x"}'::jsonb)$$, 'P0002', '22.7 editing an unknown referral says so');

select api.referral_update_details((select v from t_ids where k = 'a_ava')::uuid,
  '{"phone":"0498 765 432","comments":" Wants mornings ","flags":{"sibling":true,"existingPatient":false}}'::jsonb);
select pg_temp.check_true(
  (api.referral_get((select v from t_ids where k = 'a_ava')::uuid) ->> 'phone') = '0498765432'
  and (api.referral_get((select v from t_ids where k = 'a_ava')::uuid) ->> 'comments') = 'Wants mornings'
  and (api.referral_get((select v from t_ids where k = 'a_ava')::uuid) -> 'flags' ->> 'sibling') = 'true'
  and (api.referral_get((select v from t_ids where k = 'a_ava')::uuid) -> 'flags' ->> 'existingPatient') = 'false'
  and (api.referral_get((select v from t_ids where k = 'a_ava')::uuid) ->> 'dedupeKey') = 'zzquill|ava|498765432|2000-01-01',
  '22.8 an edit saves the fields and flags and the dedupe key follows the new phone');
select pg_temp.as_owner();
select pg_temp.check_true(
  (select count(*) from public.audit_log where entity_type = 'referral' and entity_id = (select v from t_ids where k = 'a_ava')
     and action = 'update' and summary = 'Patient details updated: Phone, Comments, Flag: Existing patient, Flag: Sibling') = 1,
  '22.9 the audit row names the fields and flags, never the values');

select pg_temp.as_user('00000000-0000-0000-0000-0000000000e2');
select api.referral_update_details((select v from t_ids where k = 'a_ava')::uuid, '{"phone":"0498765432"}'::jsonb);
select pg_temp.as_owner();
select pg_temp.check_true(
  (select count(*) from public.audit_log where entity_type = 'referral' and entity_id = (select v from t_ids where k = 'a_ava') and action = 'update') = 1,
  '22.10 an edit that changes nothing writes no audit row');

-- Clinic, referrer and date of birth side effects.
select pg_temp.as_user('00000000-0000-0000-0000-0000000000e2');
select api.referral_update_details((select v from t_ids where k = 'a_cal')::uuid,
  jsonb_build_object('preferredClinicId', (select v from t_ids where k = 'q_clinic'), 'referrerId', 'R9999001'));
select pg_temp.check_true(
  (api.referral_get((select v from t_ids where k = 'a_cal')::uuid) ->> 'preferredClinicIsNearest') = 'false'
  and (api.referral_get((select v from t_ids where k = 'a_cal')::uuid) -> 'referrerText') = 'null'::jsonb
  and (api.referral_get((select v from t_ids where k = 'a_cal')::uuid) ->> 'referrerId') = 'R9999001',
  '22.11 choosing a clinic clears nearest, and choosing a referrer clears the typed one');
select api.referral_update_details((select v from t_ids where k = 'a_cal')::uuid, '{"dob":"2020-01-01"}'::jsonb);
select pg_temp.check_true((api.referral_get((select v from t_ids where k = 'a_cal')::uuid) ->> 'ageGroup') = 'A',
  '22.12 a changed date of birth does not touch an overridden age group');
select api.referral_update_details((select v from t_ids where k = 'a_ava')::uuid, '{"dob":"2020-01-01"}'::jsonb);
select pg_temp.check_true((api.referral_get((select v from t_ids where k = 'a_ava')::uuid) ->> 'ageGroup') = 'C',
  '22.13 a changed date of birth recalculates a derived age group');
select api.referral_update_details((select v from t_ids where k = 'a_ava')::uuid, '{"dob":null,"email":null}'::jsonb);
select pg_temp.check_true(
  (api.referral_get((select v from t_ids where k = 'a_ava')::uuid) -> 'dob') = 'null'::jsonb
  and (api.referral_get((select v from t_ids where k = 'a_ava')::uuid) ->> 'dedupeKey') = 'zzquill|ava|498765432',
  '22.14 a field can be cleared and the dedupe key drops the date of birth');
select pg_temp.as_owner();

-- ---------------------------------------------------------------------------
-- 23. Status
-- ---------------------------------------------------------------------------
select pg_temp.as_user('00000000-0000-0000-0000-0000000000e2');
select pg_temp.check_true(
  (api.referral_change_status((select v from t_ids where k = 'a_ava')::uuid, '{"status":"contacting"}'::jsonb) ->> 'status') = 'contacting',
  '23.1 a referral moves to contacting');
select pg_temp.expect_error(format($f$select api.referral_change_status(%L::uuid, '{"status":"booked","bookedAt":"2030-03-01T01:00:00Z"}'::jsonb)$f$, (select v from t_ids where k = 'a_ava')), '22023', '23.2 a booking date before the referral was received is refused');
select pg_temp.expect_error(format($f$select api.referral_change_status(%L::uuid, '{"status":"declined"}'::jsonb)$f$, (select v from t_ids where k = 'a_ava')), '22023', '23.3 declining needs a reason');
select pg_temp.expect_error(format($f$select api.referral_change_status(%L::uuid, '{"status":"do_not_contact"}'::jsonb)$f$, (select v from t_ids where k = 'a_ava')), '22023', '23.4 do not contact needs a reason');
select pg_temp.expect_error(format($f$select api.referral_change_status(%L::uuid, '{"status":"nonsense"}'::jsonb)$f$, (select v from t_ids where k = 'a_ava')), '22023', '23.5 an unknown status is refused');
select pg_temp.expect_error($$select api.referral_change_status(gen_random_uuid(), '{"status":"contacting"}'::jsonb)$$, 'P0002', '23.6 changing an unknown referral says so');

select api.referral_change_status((select v from t_ids where k = 'a_ava')::uuid, '{"status":"booked","bookedAt":"2030-03-20T01:00:00Z"}'::jsonb);
select pg_temp.check_true(
  (api.referral_get((select v from t_ids where k = 'a_ava')::uuid) ->> 'status') = 'booked'
  and (api.referral_get((select v from t_ids where k = 'a_ava')::uuid) ->> 'closedReason') = 'booked'
  and (api.referral_get((select v from t_ids where k = 'a_ava')::uuid) -> 'edgePatientId') = 'null'::jsonb
  and ((api.referral_get((select v from t_ids where k = 'a_ava')::uuid) ->> 'bookedAt')::timestamptz at time zone 'Australia/Brisbane')::date = date '2030-03-20'
  and (api.referral_get((select v from t_ids where k = 'a_ava')::uuid) ->> 'closedAt') is not null
  and (api.referral_get((select v from t_ids where k = 'a_ava')::uuid) -> 'nextActionAt') = 'null'::jsonb,
  '23.7 booking needs no Edge id, keeps the chosen booking date, closes the referral and clears the next action');
select pg_temp.expect_error(format($f$select api.referral_change_status(%L::uuid, '{"status":"contacting"}'::jsonb)$f$, (select v from t_ids where k = 'a_ava')), '22023', '23.8 reopening needs a reason');
select pg_temp.check_true(
  (api.referral_change_status((select v from t_ids where k = 'a_ava')::uuid, '{"status":"contacting","reason":"Booked in error"}'::jsonb) ->> 'closedReason') is null,
  '23.9 reopening with a reason clears the close');
select pg_temp.check_true(
  (api.referral_get((select v from t_ids where k = 'a_ava')::uuid) ->> 'nextActionAt') is not null,
  '23.10 a reopened referral is due again');

-- Closing with a notice to the referrer (Ava has the referrer R9999001).
select api.referral_change_status((select v from t_ids where k = 'a_ava')::uuid, '{"status":"declined","reason":"Moved away","notifyReferrer":true}'::jsonb);
select pg_temp.check_true(
  (api.referral_get((select v from t_ids where k = 'a_ava')::uuid) ->> 'closedReason') = 'declined'
  and (select count(*) from jsonb_array_elements(api.notices_list(jsonb_build_object('referralId', (select v from t_ids where k = 'a_ava')))) n
       where n ->> 'kind' = 'referral_returned' and n ->> 'note' = 'Moved away') = 1,
  '23.11 declining with notify raises a referral returned notice carrying the reason');

-- Return to referrer, from a fresh referral.
select api.referral_change_status((select v from t_ids where k = 'a_ava')::uuid, '{"status":"contacting","reason":"Back again"}'::jsonb);
select pg_temp.expect_error(format($f$select api.referral_change_status(%L::uuid, '{"status":"unsuccessful","returnToReferrer":true}'::jsonb)$f$, (select v from t_ids where k = 'a_ava')), '22023', '23.12 returning to the referrer needs a reason');
select api.referral_change_status((select v from t_ids where k = 'a_ava')::uuid, '{"status":"unsuccessful","reason":"Wrong clinic","returnToReferrer":true}'::jsonb);
select pg_temp.check_true(
  (api.referral_get((select v from t_ids where k = 'a_ava')::uuid) ->> 'closedReason') = 'returned'
  and (api.referral_get((select v from t_ids where k = 'a_ava')::uuid) ->> 'refReturnedAt') is not null
  and (api.referral_get((select v from t_ids where k = 'a_ava')::uuid) ->> 'status') = 'unsuccessful',
  '23.13 returning to the referrer closes as returned and stamps the time');
select pg_temp.check_true(
  (select count(*) from jsonb_array_elements(api.notices_list(jsonb_build_object('referralId', (select v from t_ids where k = 'a_ava')))) n
   where n ->> 'kind' = 'referral_returned') = 2,
  '23.14 returning to the referrer raised another referral returned notice');

-- Unsuccessful with notify, and a referral with no referrer (nothing to notify).
select api.referral_change_status((select v from t_ids where k = 'a_eve')::uuid, '{"status":"unsuccessful","notifyReferrer":true}'::jsonb);
select pg_temp.check_true(
  (api.referral_get((select v from t_ids where k = 'a_eve')::uuid) ->> 'closedReason') = 'unsuccessful'
  and jsonb_array_length(api.notices_list(jsonb_build_object('referralId', (select v from t_ids where k = 'a_eve')))) = 0,
  '23.15 closing a referral with no referrer from the master raises no notice and does not fail');
select pg_temp.as_owner();
select pg_temp.check_true(
  exists (select 1 from public.audit_log where entity_type = 'referral' and entity_id = (select v from t_ids where k = 'a_ava')
          and summary = 'Status changed from contacting to booked, booking made on 20/03/2030'),
  '23.15b the audit entry notes a booking date other than the day the status changed');
select pg_temp.check_true(
  (select count(*) from public.audit_log where entity_type = 'referral' and entity_id = (select v from t_ids where k = 'a_ava') and action = 'status_change'
     and summary in ('Status changed from new to contacting', 'Reopened from booked: Booked in error', 'Status changed from contacting to declined: Moved away')) = 3,
  '23.16 status changes are in the audit log in plain language');

-- ---------------------------------------------------------------------------
-- 24. Urgent and age group
-- ---------------------------------------------------------------------------
select pg_temp.as_user('00000000-0000-0000-0000-0000000000e2');
select pg_temp.expect_error(format($f$select api.referral_set_urgent(%L::uuid, true, '  ')$f$, (select v from t_ids where k = 'a_ben')), '22023', '24.1 marking urgent needs a reason');
select pg_temp.expect_error(format($f$select api.referral_set_urgent(%L::uuid, false, '')$f$, (select v from t_ids where k = 'a_ben')), '22023', '24.2 clearing urgent needs a reason');
select pg_temp.expect_error($$select api.referral_set_urgent(gen_random_uuid(), true, 'x')$$, 'P0002', '24.3 urgent on an unknown referral says so');
select api.referral_set_urgent((select v from t_ids where k = 'a_ben')::uuid, true, ' Swelling ');
select pg_temp.check_true(
  (api.referral_get((select v from t_ids where k = 'a_ben')::uuid) -> 'flags' ->> 'urgent') = 'true'
  and (api.referral_get((select v from t_ids where k = 'a_ben')::uuid) ->> 'urgentReason') = 'Swelling',
  '24.4 urgent is set with its reason');
select api.referral_set_urgent((select v from t_ids where k = 'a_ben')::uuid, false, 'Seen');
select pg_temp.check_true(
  (api.referral_get((select v from t_ids where k = 'a_ben')::uuid) -> 'flags' ->> 'urgent') = 'false'
  and (api.referral_get((select v from t_ids where k = 'a_ben')::uuid) -> 'urgentReason') = 'null'::jsonb,
  '24.5 clearing urgent clears the stored reason');
select pg_temp.expect_error(format($f$select api.referral_set_age_group(%L::uuid, 'Q')$f$, (select v from t_ids where k = 'a_ben')), '22023', '24.6 the age group is A, Y or C');
select api.referral_set_age_group((select v from t_ids where k = 'a_ben')::uuid, 'Y');
select pg_temp.check_true(
  (api.referral_get((select v from t_ids where k = 'a_ben')::uuid) ->> 'ageGroup') = 'Y'
  and (api.referral_get((select v from t_ids where k = 'a_ben')::uuid) ->> 'ageGroupOverridden') = 'true',
  '24.7 an age group override is saved and marked');
select api.referral_set_age_group((select v from t_ids where k = 'a_ben')::uuid, null);
select pg_temp.check_true(
  (api.referral_get((select v from t_ids where k = 'a_ben')::uuid) ->> 'ageGroupOverridden') = 'false',
  '24.8 clearing the override goes back to the derived value');
select pg_temp.as_owner();

-- ---------------------------------------------------------------------------
-- 25. Contact log and the cadence rules
-- ---------------------------------------------------------------------------
select pg_temp.as_user('00000000-0000-0000-0000-0000000000e2');
insert into t_ids select 'c_one', api.referral_create(pg_temp.ref_input('Cora', 'Zzquillcad', '{"referrerId":"R9999001","phone":"0412000111"}')) ->> 'id';
select pg_temp.expect_error($$select api.contact_log(jsonb_build_object('referralId', gen_random_uuid(), 'step', 0, 'channel', 'sms', 'outcome', 'coax_sent'))$$, 'P0002', '25.1 a contact for an unknown referral says so');
select pg_temp.expect_error(format($f$select api.contact_log(jsonb_build_object('referralId', %L, 'step', 9, 'channel', 'sms', 'outcome', 'coax_sent'))$f$, (select v from t_ids where k = 'c_one')), '22023', '25.2 the step must be 0 to 3');
select pg_temp.expect_error(format($f$select api.contact_log(jsonb_build_object('referralId', %L, 'step', 0, 'channel', 'fax', 'outcome', 'coax_sent'))$f$, (select v from t_ids where k = 'c_one')), '22023', '25.3 an unknown channel is refused');
select pg_temp.expect_error(format($f$select api.contact_log(jsonb_build_object('referralId', %L, 'step', 0, 'channel', 'sms', 'outcome', 'shrugged'))$f$, (select v from t_ids where k = 'c_one')), '22023', '25.4 an unknown outcome is refused');
select pg_temp.expect_error(format($f$select api.contact_log(jsonb_build_object('referralId', %L, 'step', 0, 'channel', 'sms', 'outcome', 'coax_sent', 'at', 'noon-ish'))$f$, (select v from t_ids where k = 'c_one')), '22023', '25.5 the contact time must be a date and time');

select api.contact_log(jsonb_build_object('referralId', (select v from t_ids where k = 'c_one'), 'step', 0, 'channel', 'sms', 'outcome', 'coax_sent', 'notes', ' first text ', 'at', '2030-03-10T02:00:00Z'));
select pg_temp.check_true(
  (api.contacts_list((select v from t_ids where k = 'c_one')::uuid) -> 0 ->> 'step') = '0'
  and (api.referral_get((select v from t_ids where k = 'c_one')::uuid) ->> 'currentStep') = '1'
  and (api.referral_get((select v from t_ids where k = 'c_one')::uuid) ->> 'status') = 'contacting',
  '25.6 logging the current step completes it, moves the cadence on and a new referral becomes contacting');
select pg_temp.check_true(
  (api.referral_get((select v from t_ids where k = 'c_one')::uuid) ->> 'nextActionAt')::timestamptz = timestamptz '2030-03-11T01:00:00Z',
  '25.7 the next action is the next step due time (Day 1)');
select api.contact_log(jsonb_build_object('referralId', (select v from t_ids where k = 'c_one'), 'step', 0, 'channel', 'call', 'outcome', 'spoke_pt_parent', 'at', '2030-03-10T03:00:00Z'));
select pg_temp.check_true((api.referral_get((select v from t_ids where k = 'c_one')::uuid) ->> 'currentStep') = '1',
  '25.8 logging a step that is not the current step does not move the cadence');
select api.contact_log(jsonb_build_object('referralId', (select v from t_ids where k = 'c_one'), 'step', 1, 'channel', 'call', 'outcome', 'lm_coax_sent', 'at', '2030-03-11T02:00:00Z'));
select api.contact_log(jsonb_build_object('referralId', (select v from t_ids where k = 'c_one'), 'step', 2, 'channel', 'call', 'outcome', 'lm_coax_sent', 'at', '2030-03-24T02:00:00Z'));
select pg_temp.check_true((api.referral_get((select v from t_ids where k = 'c_one')::uuid) ->> 'currentStep') = '3'
  and (api.referral_get((select v from t_ids where k = 'c_one')::uuid) ->> 'status') = 'contacting',
  '25.9 steps 1 and 2 move the cadence to the final step and leave the referral open');
select pg_temp.check_true(jsonb_array_length(api.contacts_list((select v from t_ids where k = 'c_one')::uuid)) = 4
  and (api.contacts_list((select v from t_ids where k = 'c_one')::uuid) -> 0 ->> 'step') = '2',
  '25.10 the contact list holds every attempt, newest first');

select api.contact_log(jsonb_build_object('referralId', (select v from t_ids where k = 'c_one'), 'step', 3, 'channel', 'call', 'outcome', 'coax_sent', 'sendSms', false));
select pg_temp.check_true(
  (api.referral_get((select v from t_ids where k = 'c_one')::uuid) ->> 'currentStep') = '4'
  and (api.referral_get((select v from t_ids where k = 'c_one')::uuid) ->> 'status') = 'unsuccessful'
  and (api.referral_get((select v from t_ids where k = 'c_one')::uuid) ->> 'closedReason') = 'unsuccessful'
  and (api.referral_get((select v from t_ids where k = 'c_one')::uuid) -> 'nextActionAt') = 'null'::jsonb,
  '25.11 a no contact outcome on the final step closes the referral as unsuccessful');
select pg_temp.check_true(
  (select count(*) from jsonb_array_elements(api.notices_list(jsonb_build_object('referralId', (select v from t_ids where k = 'c_one')))) n
   where n ->> 'kind' = 'unsuccessful_contact') = 1,
  '25.12 the final close raises an unsuccessful contact notice for the referrer');
select pg_temp.expect_error(format($f$select api.contact_log(jsonb_build_object('referralId', %L, 'step', 3, 'channel', 'call', 'outcome', 'coax_sent'))$f$, (select v from t_ids where k = 'c_one')), '22023',
  '25.13 a closed referral cannot take a contact until it is reopened');
select pg_temp.as_owner();

-- Any outcome on the final call (a booking aside) closes a Contacting referral as unsuccessful, and the settings can switch closing off.
select pg_temp.as_user('00000000-0000-0000-0000-0000000000e2');
insert into t_ids select 'c_two', api.referral_create(pg_temp.ref_input('Dan', 'Zzquillcad')) ->> 'id';
select pg_temp.as_owner();
update public.referrals set current_step = 3 where id = (select v from t_ids where k = 'c_two')::uuid;
select pg_temp.as_user('00000000-0000-0000-0000-0000000000e2');
select api.contact_log(jsonb_build_object('referralId', (select v from t_ids where k = 'c_two'), 'step', 3, 'channel', 'call', 'outcome', 'spoke_pt_parent'));
select pg_temp.check_true(
  (api.referral_get((select v from t_ids where k = 'c_two')::uuid) ->> 'currentStep') = '4'
  and (api.referral_get((select v from t_ids where k = 'c_two')::uuid) ->> 'closedReason') = 'unsuccessful',
  '25.14 reaching the patient on the final call still closes the referral as unsuccessful: the cadence is over and nothing was booked');
select pg_temp.as_owner();

update public.app_settings set close_unsuccessful_after_final = false where id = 'default';
select pg_temp.as_user('00000000-0000-0000-0000-0000000000e2');
insert into t_ids select 'c_three', api.referral_create(pg_temp.ref_input('Eli', 'Zzquillcad')) ->> 'id';
select pg_temp.as_owner();
update public.referrals set current_step = 3 where id = (select v from t_ids where k = 'c_three')::uuid;
select pg_temp.as_user('00000000-0000-0000-0000-0000000000e2');
select api.contact_log(jsonb_build_object('referralId', (select v from t_ids where k = 'c_three'), 'step', 3, 'channel', 'call', 'outcome', 'lm_coax_sent'));
select pg_temp.check_true((api.referral_get((select v from t_ids where k = 'c_three')::uuid) ->> 'closedReason') is null
  and (api.referral_get((select v from t_ids where k = 'c_three')::uuid) ->> 'currentStep') = '4',
  '25.15 with closing switched off in the settings the final no contact call leaves the referral open');
select pg_temp.check_true(jsonb_array_length(api.contacts_list_all()) >= 1, '25.16 the all contacts list returns attempts');
select pg_temp.as_owner();
select pg_temp.check_true(
  (select count(*) from public.audit_log where entity_type = 'contact_attempt' and action = 'contact_logged' and summary like 'Contact logged: coax_sent (sms, SMS)%' and at = now()) = 1,
  '25.17 a logged contact is in the audit log in plain language');
update public.app_settings set close_unsuccessful_after_final = true where id = 'default';

-- ---------------------------------------------------------------------------
-- 26. List, summary, export, duplicates
-- ---------------------------------------------------------------------------
select pg_temp.as_user('00000000-0000-0000-0000-0000000000e1');

select pg_temp.check_true((api.referrals_list('{"search":"zzquill"}'::jsonb) ->> 'total')::int >= 4, '26.1 the list searches the patient name');
select pg_temp.check_true((api.referrals_list('{"search":"ava zzquill"}'::jsonb) ->> 'total')::int = 1, '26.2 the list searches first and last name together');
select pg_temp.check_true((api.referrals_list('{"search":"zzquillref"}'::jsonb) ->> 'total')::int = 3, '26.3 the list searches the referrer name (three fixtures have that referrer)');
select pg_temp.check_true((api.referrals_list('{"search":"dr typed"}'::jsonb) ->> 'total')::int = 0, '26.4 a typed referrer that was replaced by a chosen one is no longer searched');
select pg_temp.check_true(
  (api.referrals_list(jsonb_build_object('search', (select reference_number from public.referrals where id = (select v from t_ids where k = 'a_ben')::uuid))) ->> 'total')::int = 1,
  '26.5 the list searches the reference number');
select pg_temp.check_true((api.referrals_list('{"search":"412 345 678"}'::jsonb) ->> 'total')::int >= 1
  and (api.referrals_list('{"search":"0412345678"}'::jsonb) ->> 'total')::int >= 1,
  '26.6 the list searches phone digits, however they are typed');
select pg_temp.check_true((api.referrals_list('{"search":"zzquill","statuses":["new","to_call_us"]}'::jsonb) ->> 'total')::int
  = (select count(*) from public.referrals where patient_last_name like 'Zzquill%' and status in ('new', 'to_call_us')),
  '26.7 the status filter works');
select pg_temp.check_true((api.referrals_list('{"search":"zzquill","statuses":[]}'::jsonb) ->> 'total')::int >= 4, '26.8 an empty status list means no status filter');
select pg_temp.check_true((api.referrals_list('{"search":"zzquillcad","currentStep":4}'::jsonb) ->> 'total')::int = 3, '26.9 the cadence step filter works');
select pg_temp.check_true(
  (api.referrals_list(jsonb_build_object('search', 'zzquill', 'clinicId', (select v from t_ids where k = 'q_clinic'))) ->> 'total')::int
    = (select count(*) from public.referrals where patient_last_name like 'Zzquill%' and preferred_clinic_id = (select v from t_ids where k = 'q_clinic')::uuid),
  '26.10 the clinic filter works');
select pg_temp.check_true((api.referrals_list('{"search":"zzquill","source":"email"}'::jsonb) ->> 'total')::int >= 4
  and (api.referrals_list('{"search":"zzquill","source":"phone"}'::jsonb) ->> 'total')::int = 0, '26.11 the source filter works');
select pg_temp.check_true((api.referrals_list('{"search":"zzquill","flag":"urgent"}'::jsonb) ->> 'total')::int = 1, '26.12 the flag filter works');
select pg_temp.check_true((api.referrals_list('{"search":"zzquill","receivedFrom":"2030-03-12","receivedTo":"2030-03-14"}'::jsonb) ->> 'total')::int = 2,
  '26.13 the received dates are inclusive days on the clinic calendar');
select pg_temp.check_true((api.referrals_list('{"search":"zzquill","receivedFrom":"2030-03-16","receivedTo":"2030-03-16"}'::jsonb) ->> 'total')::int = 1,
  '26.14 a single day range finds that day');
select pg_temp.check_true((api.referrals_list('{"search":"zzquillcad","onlyOpen":true}'::jsonb) ->> 'total')::int = 0, '26.15 only open means status New');
select pg_temp.check_true((api.referrals_list('{"search":"zzquill","dueBefore":"2030-03-13T00:00:00Z"}'::jsonb) ->> 'total')::int = 1, '26.16 the due before filter works (only Ben is due before 13 March)');
select pg_temp.check_true(
  (api.referrals_list(jsonb_build_object('search', 'zzquill', 'assignedTo', gen_random_uuid())) ->> 'total')::int = 0, '26.17 the owner filter works');
select pg_temp.check_true(
  exists (select 1 from jsonb_array_elements(api.referrals_list('{"search":"ava zzquill"}'::jsonb) -> 'items') x
          where x ->> 'referrerName' = 'Rita Zzquillref' and x ->> 'clinicName' = 'Zzquill Clinic' and x ->> 'orthodontistName' = 'Zzquill Ortho'),
  '26.18 list rows carry the joined referrer, clinic and orthodontist names');
select pg_temp.check_true(
  (api.referrals_list('{"search":"zzquill","sort":"receivedAt"}'::jsonb) -> 'items' -> 0 ->> 'patientFirstName') = 'Eve'
  and (api.referrals_list('{"search":"zzquill","sort":"receivedAt","desc":false}'::jsonb) -> 'items' -> 0 ->> 'receivedAt')::timestamptz = timestamptz '2030-03-10T01:00:00Z',
  '26.19 the list is newest first by default and sorts both ways');
select pg_temp.check_true(
  (select count(*) from unnest(array['receivedAt', 'patient', 'ageGroup', 'clinic', 'orthodontist', 'referrer', 'source', 'status',
                                     'currentStep', 'nextActionAt', 'assignedTo', 'reference', 'closedAt']) f
   where (api.referrals_list(jsonb_build_object('sort', f, 'search', 'zzquill')) ->> 'total')::int >= 4) = 13,
  '26.20 every sort field runs');
select pg_temp.expect_error($$select api.referrals_list('{"sort":"password"}'::jsonb)$$, '22023', '26.21 an unknown sort field is refused');
select pg_temp.expect_error($$select api.referrals_list('{"receivedFrom":"10/03/2030"}'::jsonb)$$, '22023', '26.22 a date that is not YYYY-MM-DD is refused');
select pg_temp.expect_error($$select api.referrals_list('{"statuses":["nope"]}'::jsonb)$$, '22023', '26.23 an unknown status filter is refused');
select pg_temp.expect_error($$select api.referrals_list('{"clinicId":"abc"}'::jsonb)$$, '22023', '26.24 a clinic filter that is not a uuid is refused');
select pg_temp.expect_error($$select api.referrals_list('{"flag":"mood"}'::jsonb)$$, '22023', '26.25 an unknown flag is refused');
select pg_temp.check_true(
  jsonb_array_length(api.referrals_list('{"search":"zzquill","limit":2}'::jsonb) -> 'items') = 2
  and (api.referrals_list('{"search":"zzquill","limit":2}'::jsonb) ->> 'total')::int >= 4
  and jsonb_array_length(api.referrals_list('{"search":"zzquill","limit":2,"offset":2}'::jsonb) -> 'items') >= 1,
  '26.26 a page holds the limit while the total counts every match, and the second page continues');
select pg_temp.check_true((api.referrals_list('{"limit":5000}'::jsonb) ->> 'limit')::int = 1000 and (api.referrals_list('{}'::jsonb) ->> 'limit')::int = 100,
  '26.27 the page is 100 by default and capped at 1,000');

-- summary
select pg_temp.check_true(
  (api.referrals_summary('{"search":"zzquill"}'::jsonb) ->> 'total')::int = (api.referrals_list('{"search":"zzquill"}'::jsonb) ->> 'total')::int
  and (api.referrals_summary('{"search":"zzquill"}'::jsonb) ->> 'toCall')::int = (select count(*) from public.referrals where patient_last_name like 'Zzquill%' and status = 'to_call_us')
  and (api.referrals_summary('{"search":"zzquill"}'::jsonb) ->> 'dnc')::int = 0,
  '26.28 the summary counts the same rows as the list');
select pg_temp.check_true(
  (api.referrals_summary('{"search":"zzquill","asOf":"2030-03-20T01:00:00Z"}'::jsonb) ->> 'overdue')::int = 2
  and (api.referrals_summary('{"search":"zzquill","asOf":"2030-03-10T01:00:00Z"}'::jsonb) ->> 'overdue')::int = 0,
  '26.29 overdue counts open referrals due before the as of day (Ben and Cal), and none the day they arrive');
select pg_temp.check_true(
  (api.referrals_summary('{"search":"zzquill"}'::jsonb) ->> 'active')::int
    = (select count(*) from public.referrals where patient_last_name like 'Zzquill%' and closed_reason is null and status not in ('booked', 'do_not_contact', 'unsuccessful', 'declined')),
  '26.30 active counts open referrals');

-- export
select pg_temp.check_true(
  split_part(api.referrals_export_csv('{"search":"ava zzquill"}'::jsonb), E'\r\n', 1)
    = 'Reference,Received,First name,Last name,Date of birth,Age group,Phone,Clinic,Orthodontist,Source,Status,Cadence step,Next action due,Assigned to,Edge patient ID,Booked on'
  and split_part(api.referrals_export_csv('{"search":"ava zzquill"}'::jsonb), E'\r\n', 2) like 'REF-%,10/03/2030,Ava,Zzquill,,%,0498765432,Zzquill Clinic,Zzquill Ortho,Email,Unsuccessful,%',
  '26.31 the export has the tracker header and one formatted row per referral');
select pg_temp.check_true(array_length(string_to_array(api.referrals_export_csv('{"search":"zzquill"}'::jsonb), E'\r\n'), 1)
  = 1 + (api.referrals_list('{"search":"zzquill"}'::jsonb) ->> 'total')::int, '26.32 the export holds every matching row, not a page');
select pg_temp.check_true(api.referrals_export_csv('{"search":"qqqqnomatchqqqq"}'::jsonb) like 'Reference,%' and
  position(E'\r\n' in api.referrals_export_csv('{"search":"qqqqnomatchqqqq"}'::jsonb)) = 0, '26.33 an export with no matches is the header alone');
select pg_temp.check_true(
  api.referrals_export_csv('{"search":"zzquillcad"}'::jsonb) like '%,Unsuccessful,4,%',
  '26.34 closed referrals show their status and step, with no next action');

-- duplicates: Ben takes Ava's phone, and Ava, Cal and Eve share an address
select api.referral_update_details((select v from t_ids where k = 'a_ben')::uuid, '{"phone":"0498 765 432"}'::jsonb);
select pg_temp.check_true(
  (select count(*) from jsonb_array_elements(api.referral_possible_duplicates((select v from t_ids where k = 'a_ben')::uuid)) x
   where x ->> 'patientFirstName' = 'Ava') = 1,
  '26.35 the same phone (last 9 digits, however typed) is a possible duplicate');
select pg_temp.check_true(
  (select count(*) from jsonb_array_elements(api.referral_possible_duplicates((select v from t_ids where k = 'a_eve')::uuid)) x
   where x ->> 'patientFirstName' in ('Ava', 'Cal')) = 2,
  '26.36 the same surname and address (case and spacing ignored) is a possible duplicate');
select pg_temp.check_true(
  jsonb_array_length(api.referral_possible_duplicates((select v from t_ids where k = 'c_one')::uuid)) = 0
  and not exists (select 1 from jsonb_array_elements(api.referral_possible_duplicates((select v from t_ids where k = 'a_ben')::uuid)) x where x ->> 'id' = (select v from t_ids where k = 'a_ben')),
  '26.37 a referral is never its own duplicate and an unrelated one has none');
select pg_temp.expect_error($$select api.referral_possible_duplicates(gen_random_uuid())$$, 'P0002', '26.38 duplicates for an unknown referral says so');
select pg_temp.check_true(jsonb_array_length(api.referrer_referrals('R9999001')) >= 2 and jsonb_array_length(api.referrer_referrals('R0')) = 0,
  '26.39 a referrer lists their referrals');
select pg_temp.as_owner();

-- ---------------------------------------------------------------------------
-- 27. Attachments
-- ---------------------------------------------------------------------------
insert into storage.objects (bucket_id, name) values
  ('referral-attachments', (select v from t_ids where k = 'a_ben') || '/' || '11111111-1111-1111-1111-111111111111'),
  ('referral-attachments', (select v from t_ids where k = 'a_ben') || '/' || '22222222-2222-2222-2222-222222222222');

select pg_temp.as_user('00000000-0000-0000-0000-0000000000e2');
insert into t_ids select 'f_one', api.attachment_add((select v from t_ids where k = 'a_ben')::uuid, jsonb_build_object(
  'fileName', ' scan.pdf ', 'sizeBytes', 1000, 'mimeType', 'application/pdf',
  'storagePath', (select v from t_ids where k = 'a_ben') || '/11111111-1111-1111-1111-111111111111')) ->> 'id';
select pg_temp.check_true((select v from t_ids where k = 'f_one') is not null, '27.1 an agent records an uploaded file');
select pg_temp.check_true(
  (api.attachments_list((select v from t_ids where k = 'a_ben')::uuid) -> 0 ->> 'fileName') = 'scan.pdf'
  and (api.attachments_list((select v from t_ids where k = 'a_ben')::uuid) -> 0 ->> 'uploadedBy')::uuid
      = (select id from public.profiles where auth_user_id = '00000000-0000-0000-0000-0000000000e2'),
  '27.2 the list shows the file and the uploader comes from the session');
select pg_temp.expect_error(format($f$select api.attachment_add(%L::uuid, jsonb_build_object('fileName', 'x.pdf', 'sizeBytes', 60000000, 'mimeType', 'application/pdf', 'storagePath', %L))$f$,
  (select v from t_ids where k = 'a_ben'), (select v from t_ids where k = 'a_ben') || '/22222222-2222-2222-2222-222222222222'), '22023', '27.3 a file over 50 MB is refused');
select pg_temp.expect_error(format($f$select api.attachment_add(%L::uuid, jsonb_build_object('fileName', 'x.exe', 'sizeBytes', 10, 'mimeType', 'application/x-msdownload', 'storagePath', %L))$f$,
  (select v from t_ids where k = 'a_ben'), (select v from t_ids where k = 'a_ben') || '/22222222-2222-2222-2222-222222222222'), '22023', '27.4 only PDF, JPEG and PNG are accepted');
select pg_temp.expect_error(format($f$select api.attachment_add(%L::uuid, jsonb_build_object('fileName', 'x.pdf', 'sizeBytes', 10, 'mimeType', 'application/pdf', 'storagePath', %L))$f$,
  (select v from t_ids where k = 'a_eve'), (select v from t_ids where k = 'a_ben') || '/22222222-2222-2222-2222-222222222222'), '22023', '27.5 a record cannot point at another referral''s file');
select pg_temp.expect_error(format($f$select api.attachment_add(%L::uuid, jsonb_build_object('fileName', 'x.pdf', 'sizeBytes', 10, 'mimeType', 'application/pdf', 'storagePath', %L))$f$,
  (select v from t_ids where k = 'a_ben'), (select v from t_ids where k = 'a_ben') || '/33333333-3333-3333-3333-333333333333'), '22023', '27.6 a record is refused when the file is not in Storage');
select pg_temp.expect_error($$select api.attachment_add(gen_random_uuid(), '{"fileName":"x","sizeBytes":1,"mimeType":"application/pdf","storagePath":"a/b"}'::jsonb)$$, 'P0002', '27.7 a file for an unknown referral says so');
select pg_temp.expect_error(format($f$select api.attachment_add(%L::uuid, '{"fileName":"","sizeBytes":1,"mimeType":"application/pdf"}'::jsonb)$f$, (select v from t_ids where k = 'a_ben')), '22023', '27.8 a file needs a name');

select pg_temp.check_true((api.attachment_remove((select v from t_ids where k = 'f_one')::uuid) ->> 'storagePath') like '%/11111111-1111-1111-1111-111111111111',
  '27.9 removing a file returns its storage path so the browser can delete the object');
select pg_temp.check_true(api.attachment_remove((select v from t_ids where k = 'f_one')::uuid) is null and api.attachment_remove(gen_random_uuid()) is null,
  '27.10 removing a file that is already gone is not an error');
select pg_temp.check_true(jsonb_array_length(api.attachments_list((select v from t_ids where k = 'a_ben')::uuid)) = 0, '27.11 the list is empty after the removal');
select pg_temp.as_owner();
select pg_temp.check_true(
  (select count(*) from public.audit_log where entity_type = 'attachment' and summary in ('Attachment added', 'Attachment removed') and at = now()) = 2
  and (select count(*) from public.audit_log where entity_type = 'attachment' and summary ilike '%scan%' and at = now()) = 0,
  '27.12 attachment audit rows never hold the file name');

-- ---------------------------------------------------------------------------
-- 28. Changing the cadence moves the due times of open referrals
-- ---------------------------------------------------------------------------
select pg_temp.check_true(
  (select next_action_at from public.referrals where id = (select v from t_ids where k = 'a_ben')::uuid) = timestamptz '2030-03-12T01:00:00Z',
  '28.1 an open referral at step 0 is due on the day it was received');
update public.cadence_steps set offset_amount = 2 where step = 0;
select pg_temp.check_true(
  (select next_action_at from public.referrals where id = (select v from t_ids where k = 'a_ben')::uuid) = timestamptz '2030-03-14T01:00:00Z',
  '28.2 changing a cadence step recalculates the due time of open referrals');
select pg_temp.check_true(
  (select next_action_at from public.referrals where id = (select v from t_ids where k = 'a_ava')::uuid) is null,
  '28.3 closed referrals stay without a next action');
