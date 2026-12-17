-- phase3m_public_referrer_match.test.sql: the public form links a referrer who clearly is in the Referrer Master (migration 0030).
-- Self contained and rolled back. Referrer ids R9000001 and up are fixtures.
select pg_temp.as_owner();
insert into public.practices (id, name, postcode, phone) values ('00000000-0000-0000-0000-0000000a0001', 'Zedtown Dental', '4000', '0731234567');
insert into public.referrers (id, first_name, last_name, email, phone, practice_id) values
  ('R9000001', 'Zelda', 'Quillfeather', 'zelda@zedtown.test', '0731234567', '00000000-0000-0000-0000-0000000a0001'),
  ('R9000002', 'Maxwell', 'Brightwater', 'max@one.test', null, null),
  ('R9000003', 'Maxwell', 'Brightwater', 'max@two.test', '0799990000', null),
  ('R9000004', 'Stephen', 'Oakhurst', 'steve@oak.test', null, null),
  ('R9000005', 'Stephen', 'Oakhurst', 'other@oak.test', null, null);

select pg_temp.check_true(public.match_referrer('Zelda', 'Quillfeather', null, null, null) = 'R9000001', '1.1 one exact name links');
select pg_temp.check_true(public.match_referrer('zelda', 'QUILL-feather', null, null, null) = 'R9000001', '1.2 case and punctuation are ignored');
select pg_temp.check_true(public.match_referrer('Maxwell', 'Brightwater', null, null, null) is null, '1.3 two referrers with one name and nothing to tell them apart: no link');
select pg_temp.check_true(public.match_referrer('Maxwell', 'Brightwater', 'MAX@two.test', null, null) = 'R9000003', '1.4 the email picks one of two same names');
select pg_temp.check_true(public.match_referrer('Maxwell', 'Brightwater', null, '07 9999 0000', null) = 'R9000003', '1.5 the phone picks one of two same names');
select pg_temp.check_true(public.match_referrer('Zel', 'Quillfeather', null, null, null) is null, '1.6 a first name that only starts the same is not enough on its own');
select pg_temp.check_true(public.match_referrer('Zel', 'Quillfeather', null, '0731234567', null) = 'R9000001', '1.7 a short first name plus the practice phone links');
select pg_temp.check_true(public.match_referrer('Z', 'Quillfeather', null, null, 'Zedtown Dental Clinic') = 'R9000001', '1.8 an initial plus the practice name links');
select pg_temp.check_true(public.match_referrer('Steve', 'Oakhurst', null, null, null) is null, '1.9 Steve is not matched to one of two Stephens without a confirmation');
select pg_temp.check_true(public.match_referrer('Zelda', 'Quilfeather', 'zelda@zedtown.test', null, null) = 'R9000001', '1.10 a misspelt surname with the same email links');
select pg_temp.check_true(public.match_referrer('Nobody', 'Atall', null, null, null) is null, '1.11 an unknown name gives no link');
select pg_temp.check_true(public.match_referrer('', '', 'zelda@zedtown.test', null, null) is null, '1.12 no name gives no link');

-- End to end through the public form function.
create or replace function pg_temp.ref_payload(p_first text, p_last text, p_email text, p_patient text) returns jsonb
language sql as $$
  select jsonb_build_object(
    'version', 1, 'submitter', 'practice', 'referralDate', to_char(now() at time zone 'Australia/Brisbane', 'YYYY-MM-DD'),
    'patient', jsonb_build_object('firstName', 'Link', 'lastName', p_patient, 'dob', '2015-05-05', 'guardianName', null, 'mobile', '0412345678',
                                  'email', null, 'street', '1 Test St', 'suburb', 'Zedtown', 'postcode', '4000'),
    'preferences', jsonb_build_object('clinicId', 'nearest', 'orthodontistId', 'next_available', 'interpreterLanguage', null,
                                      'femaleOrthodontist', false, 'urgentReason', null, 'comments', 'Please assess.'),
    'referrer', jsonb_build_object('firstName', p_first, 'lastName', p_last, 'practiceName', 'Zedtown Dental', 'phone', '0731234567',
                                   'email', p_email, 'street', '2 Test St', 'suburb', 'Zedtown'),
    'attachments', '[]'::jsonb, 'consent', true)
$$;
select internal.public_referral_create(pg_temp.ref_payload('Zelda', 'Quillfeather', 'zelda@zedtown.test', 'Linkedpt'));
select pg_temp.check_true((select referrer_id = 'R9000001' and jsonb_typeof(referrer_text) is distinct from 'object' from public.referrals where patient_last_name = 'Linkedpt'),
  '2.1 a clear match links the referral and keeps no typed text');
select internal.public_referral_create(pg_temp.ref_payload('Brand', 'Newperson', 'new@person.test', 'Unlinkedpt'));
select pg_temp.check_true((select referrer_id is null and referrer_text ->> 'name' = 'Brand Newperson' from public.referrals where patient_last_name = 'Unlinkedpt'),
  '2.2 no clear match keeps the typed details and no link');
