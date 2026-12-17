-- phase3k_clinics_orthodontists_master.test.sql: the website branches and orthodontists are master data (migration 0025).
-- Self contained and rolled back. Fixture referral id ...e101.
select pg_temp.as_owner();

select pg_temp.check_true((select count(*) from public.clinics where code in ('BP','CAR','CLAY','CLE','FH','LOG','NL','RED','TWG','COO','UMG','TSV','NOO')) = 13, '1.1 the 13 website branches are loaded');
select pg_temp.check_true((select count(*) from public.orthodontists where short_code in ('KSF','MAT','SP','AC','KB','CO','CO''S','OR','TL','MN','JD','NM','KC','KT','ZS','KKL')) = 15, '1.2 the 15 website orthodontists are loaded (Catherine O''Shea may be CO or CO''S)');
select pg_temp.check_true(not exists (select 1 from public.clinics where name ilike '%nearest%'), '1.3 "Nearest to patient" is a flag, not a clinic row');
select pg_temp.check_true(not exists (select 1 from public.orthodontists where full_name ilike '%next available%'), '1.4 "Next available" is a flag, not an orthodontist row');
select pg_temp.check_true((select count(*) from public.clinics where active) >= 13, '1.5 the loaded branches are active, so the public form offers them');

-- The link step is plain SQL over import rows. Prove the match rule on a fixture: case blind clinic code, spaces ignored for orthodontists.
insert into public.import_batches (id, file_name) values ('00000000-0000-0000-0000-00000000e100', 'fixture.xlsx');
insert into public.referrals (id, patient_first_name, patient_last_name, source, submission_type, received_at, dedupe_key, reference_number)
values ('00000000-0000-0000-0000-00000000e101', 'Fix', 'Ture', 'other', 'referring_patient', now(), 'fixture-e101', 'REF-FIX-E101');
insert into public.import_rows (batch_id, sheet, row_number, row_hash, dedupe_key, result, message, referral_id)
values ('00000000-0000-0000-0000-00000000e100', 'Sheet', 1, 'hash-e101', 'fixture-e101', 'new',
        'Clinic code "umg" is not in the clinic list. Left blank. Orthodontist code "K S F" is not in the orthodontist list. Left blank.',
        '00000000-0000-0000-0000-00000000e101');
select pg_temp.check_true(
  (select upper(c.code) from public.clinics c where upper(c.code) = upper(btrim((regexp_match(ir.message, 'Clinic code "([^"]*)"'))[1]))) = 'UMG'
  and (select o.short_code from public.orthodontists o where upper(replace(o.short_code, ' ', '')) = upper(replace(btrim((regexp_match(ir.message, 'Orthodontist code "([^"]*)"'))[1]), ' ', ''))) = 'KSF',
  '2.1 a lower case clinic code and a spaced orthodontist code resolve to the loaded rows')
from public.import_rows ir where ir.referral_id = '00000000-0000-0000-0000-00000000e101';

-- ---------------------------------------------------------------------------
-- The short "New patient appointment request" (migration 0026)
-- ---------------------------------------------------------------------------
create or replace function pg_temp.req(p_clinic text, p_email text, p_comments text, p_submitter text default 'patient') returns jsonb
language sql as $$
  select jsonb_build_object(
    'version', 1, 'submitter', p_submitter,
    'patient', jsonb_build_object('firstName', 'Short', 'lastName', 'Request', 'dob', null, 'guardianName', null, 'mobile', '0412345678',
                                  'email', p_email, 'street', null, 'suburb', null, 'postcode', ''),
    'preferences', jsonb_build_object('clinicId', p_clinic, 'orthodontistId', 'next_available', 'interpreterLanguage', null,
                                      'femaleOrthodontist', false, 'urgentReason', null, 'comments', p_comments),
    'referrer', null, 'attachments', '[]'::jsonb, 'consent', true)
$$;

select pg_temp.expect_error($$select internal.public_referral_create(pg_temp.req('nearest', 'a@b.co', 'Hello'))$$, '22023', '3.1 a new patient request must name a branch, never "nearest"');
select pg_temp.expect_error($$select internal.public_referral_create(pg_temp.req((select id::text from public.clinics where code = 'NL'), null, 'Hello'))$$, '22023', '3.2 a new patient request needs an email');
select pg_temp.expect_error($$select internal.public_referral_create(pg_temp.req((select id::text from public.clinics where code = 'NL'), 'a@b.co', '  '))$$, '22023', '3.3 a new patient request needs a message');

create temp table t_short as select internal.public_referral_create(pg_temp.req((select id::text from public.clinics where code = 'NL'), 'a@b.co', 'I would like a first appointment.')) as r;
select pg_temp.check_true(
  (select r.dob is null and r.address is null and r.email = 'a@b.co' and r.comments like 'I would like%' and r.submission_type = 'new_appointment'
          and r.preferred_orthodontist_is_next_available and r.preferred_clinic_id = (select id from public.clinics where code = 'NL')
   from public.referrals r where r.id = ((select r from t_short) ->> 'id')::uuid),
  '3.4 a short request saves with no date of birth or address, the chosen branch and next available');

-- ---------------------------------------------------------------------------
-- "Referring a patient": the date of the referral and required comments (migration 0027)
-- ---------------------------------------------------------------------------
create or replace function pg_temp.prac(p_date text, p_comments text) returns jsonb
language sql as $$
  select jsonb_build_object(
    'version', 1, 'submitter', 'practice', 'referralDate', p_date,
    'patient', jsonb_build_object('firstName', 'Dated', 'lastName', 'Referral', 'dob', '2012-05-06', 'guardianName', 'Parent Person', 'mobile', '0412345679',
                                  'email', null, 'street', '1 Test St', 'suburb', 'Testville', 'postcode', ''),
    'preferences', jsonb_build_object('clinicId', 'nearest', 'orthodontistId', (select id::text from public.orthodontists where short_code = 'AC'),
                                      'interpreterLanguage', null, 'femaleOrthodontist', false, 'urgentReason', null, 'comments', p_comments),
    'referrer', jsonb_build_object('firstName', 'Re', 'lastName', 'Ferrer', 'practiceName', null, 'phone', '0700000000', 'email', 'r@example.test', 'street', '2 Test St', 'suburb', 'Testville'),
    'attachments', '[]'::jsonb, 'consent', true)
$$;

select pg_temp.expect_error($$select internal.public_referral_create(pg_temp.prac(to_char(public.brisbane_day(now()), 'YYYY-MM-DD'), ' '))$$, '22023', '4.1 a referral from a practice needs its comments');
select pg_temp.expect_error($$select internal.public_referral_create(pg_temp.prac(to_char(public.brisbane_day(now()) + 1, 'YYYY-MM-DD'), 'Braces'))$$, '22023', '4.2 a referral dated tomorrow is refused');
select pg_temp.expect_error($$select internal.public_referral_create(pg_temp.prac(to_char(public.brisbane_day(now()) - 400, 'YYYY-MM-DD'), 'Braces'))$$, '22023', '4.3 a referral dated more than a year ago is refused');

create temp table t_dated as select
  internal.public_referral_create(pg_temp.prac(to_char(public.brisbane_day(now()) - 10, 'YYYY-MM-DD'), 'Crowding, please assess.')) as past,
  internal.public_referral_create(pg_temp.prac(to_char(public.brisbane_day(now()), 'YYYY-MM-DD'), 'Crowding, please assess.')) as today;
select pg_temp.check_true(
  (select public.brisbane_day(r.received_at) = public.brisbane_day(now()) - 10 from public.referrals r where r.id = ((select past from t_dated) ->> 'id')::uuid),
  '4.4 an earlier referral date sets the day the referral was received');
select pg_temp.check_true(
  (select r.received_at > now() - interval '1 minute' from public.referrals r where r.id = ((select today from t_dated) ->> 'id')::uuid),
  '4.5 a referral dated today keeps the real time of receipt');
