-- phase4i_language_urgent.test.sql
-- Language note and the queue's urgent only filter (migration 0067). Self contained. Fixture ids a0 to a1, patient surname Zzlang.

do $$
begin
  if not (select bootstrap_completed from public.app_settings where id = 'default') then
    insert into auth.users (id, email, raw_user_meta_data)
    values ('00000000-0000-0000-0000-0000000000a0', 'founder4i@fixture.test', '{"full_name":"Fixture Founder"}');
  end if;
end $$;

insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-0000000000a1', 'adm4i.fixture@ethosorthodontics.com.au', '{"full_name":"Adm FourI"}');
update public.profiles set role_key = 'admin' where auth_user_id = '00000000-0000-0000-0000-0000000000a1';

create temp table t_i (k text, v text);
grant all on t_i to public;

select pg_temp.as_user('00000000-0000-0000-0000-0000000000a1');
insert into t_i select 'plain', api.referral_create(jsonb_build_object('source', 'email', 'receivedAt', now()::text, 'patientFirstName', 'Plain', 'patientLastName', 'Zzlang', 'phone', '0412345601'))::jsonb ->> 'id';
insert into t_i select 'lang', api.referral_create(jsonb_build_object('source', 'email', 'receivedAt', now()::text, 'patientFirstName', 'Lang', 'patientLastName', 'Zzlang', 'phone', '0412345602',
  'flags', jsonb_build_object('languageSupport', true), 'languageNote', '  Vietnamese '))::jsonb ->> 'id';
insert into t_i select 'urgent', api.referral_create(jsonb_build_object('source', 'email', 'receivedAt', now()::text, 'patientFirstName', 'Urg', 'patientLastName', 'Zzlang', 'phone', '0412345603',
  'flags', jsonb_build_object('urgent', true), 'urgentReason', 'Pain'))::jsonb ->> 'id';

-- 1. The language is stored with the referral and trimmed. It is dropped when language support is not ticked.
select pg_temp.check_true((api.referral_get((select v from t_i where k = 'lang')::uuid) ->> 'languageNote') = 'Vietnamese', '1.1 a staff created referral keeps its language, trimmed');
select pg_temp.check_true((api.referral_get((select v from t_i where k = 'lang')::uuid) -> 'flags' ->> 'languageSupport')::boolean, '1.2 language support is ticked');
select pg_temp.check_true((api.referral_get((select v from t_i where k = 'plain')::uuid) ->> 'languageNote') is null, '1.3 no language when it was not asked for');
select pg_temp.check_true((api.referrals_list(jsonb_build_object('search', 'Zzlang', 'flag', 'languageSupport')) ->> 'total')::int = 1, '1.4 the language flag filter finds it');
select pg_temp.check_true((api.referrals_list(jsonb_build_object('search', 'Zzlang', 'flag', 'languageSupport')) -> 'items' -> 0 ->> 'languageNote') = 'Vietnamese', '1.5 the list returns the language too');

-- 2. Setting and clearing the language.
select api.referral_set_language((select v from t_i where k = 'plain')::uuid, 'Mandarin');
select pg_temp.check_true((api.referral_get((select v from t_i where k = 'plain')::uuid) ->> 'languageNote') = 'Mandarin', '2.1 set_language stores the language');
select pg_temp.check_true((api.referral_get((select v from t_i where k = 'plain')::uuid) -> 'flags' ->> 'languageSupport')::boolean, '2.2 and ticks language support');
select api.referral_set_language((select v from t_i where k = 'plain')::uuid, '   ');
select pg_temp.check_true((api.referral_get((select v from t_i where k = 'plain')::uuid) ->> 'languageNote') is null, '2.3 a blank language clears the note');
select pg_temp.check_true(not (api.referral_get((select v from t_i where k = 'plain')::uuid) -> 'flags' ->> 'languageSupport')::boolean, '2.4 and clears language support');
select pg_temp.as_owner();
select pg_temp.check_true(exists (select 1 from public.audit_log where entity_id = (select v from t_i where k = 'plain') and summary = 'Language support set: Mandarin'), '2.5 setting the language is audited');
select pg_temp.check_true(exists (select 1 from public.audit_log where entity_id = (select v from t_i where k = 'plain') and summary = 'Language support cleared'), '2.6 clearing it is audited');
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a1');
select pg_temp.expect_error($$select api.referral_set_language('00000000-0000-0000-0000-00000000dead'::uuid, 'Thai')$$, 'P0002', '2.7 an unknown referral is refused');

-- 3. Urgent only on the work queue.
select pg_temp.check_true((api.queue_page(jsonb_build_object('group', 'all', 'search', 'Zzlang', 'asOf', now()::text)) ->> 'total')::int = 3, '3.1 the queue shows all three without the filter');
select pg_temp.check_true((api.queue_page(jsonb_build_object('group', 'all', 'search', 'Zzlang', 'asOf', now()::text, 'urgentOnly', true)) ->> 'total')::int = 1, '3.2 urgentOnly shows the urgent one only');
select pg_temp.check_true((api.queue_page(jsonb_build_object('group', 'all', 'search', 'Zzlang', 'asOf', now()::text, 'urgentOnly', true)) -> 'items' -> 0 -> 'referral' ->> 'patientFirstName') = 'Urg', '3.3 and it is the urgent referral');
select pg_temp.check_true((api.queue_page(jsonb_build_object('group', 'all', 'search', 'Zzlang', 'asOf', now()::text, 'urgentOnly', false)) ->> 'total')::int = 3, '3.4 urgentOnly false is no filter');
select pg_temp.check_true((api.queue_page(jsonb_build_object('group', 'all', 'search', 'Zzlang', 'asOf', now()::text, 'urgentOnly', true)) -> 'counts' ->> 'all')::int = 1, '3.5 the tab counts follow the filter');

-- 4. The public form stores the language and the urgent reason.
select pg_temp.as_owner();
select internal.public_referral_create(jsonb_build_object(
  'version', 1, 'submitter', 'practice', 'referralDate', to_char(now() at time zone 'Australia/Brisbane', 'YYYY-MM-DD'),
  'patient', jsonb_build_object('firstName', 'Pub', 'lastName', 'Zzlangpub', 'dob', '2015-05-05', 'guardianName', null, 'mobile', '0412345678',
                                'email', null, 'street', '1 Test St', 'suburb', 'Zedtown', 'postcode', '4000'),
  'preferences', jsonb_build_object('clinicId', 'nearest', 'orthodontistId', 'next_available', 'interpreterLanguage', 'Arabic',
                                    'femaleOrthodontist', false, 'urgentReason', 'Swelling', 'comments', 'Please assess.'),
  'referrer', jsonb_build_object('firstName', 'Pat', 'lastName', 'Referrer', 'practiceName', 'Zedtown Dental', 'phone', '0731234567',
                                 'email', 'pat@zedtown.test', 'street', '2 Test St', 'suburb', 'Zedtown'),
  'attachments', '[]'::jsonb, 'consent', true));
select pg_temp.check_true((select language_note = 'Arabic' and flag_language_support from public.referrals where patient_last_name = 'Zzlangpub'), '4.1 the public form stores the language');
select pg_temp.check_true((select urgent_reason = 'Swelling' and flag_urgent from public.referrals where patient_last_name = 'Zzlangpub'), '4.2 and the urgent reason');

-- 5. The All referrals search finds a patient by email (migration 0069).
select pg_temp.as_owner();
update public.referrals set email = 'Pat.Zzmail@Example.com' where patient_last_name = 'Zzlangpub';
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a1');
select pg_temp.check_true((api.referrals_list(jsonb_build_object('search', 'pat.zzmail@example.com')) ->> 'total')::int = 1, '5.1 an email address finds the patient, whatever its case');
select pg_temp.check_true((api.referrals_list(jsonb_build_object('search', 'zzmail@')) ->> 'total')::int = 1, '5.2 part of an address finds them too');
select pg_temp.check_true((api.referrals_list(jsonb_build_object('search', 'nobody@nowhere.test')) ->> 'total')::int = 0, '5.3 an address nobody has finds nothing');
