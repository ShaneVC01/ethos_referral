-- phase2b_referrers.test.sql
-- Referrers, practices, Edge history and referrer notices (migration 0007).
-- Self contained, rolled back, safe on a populated database. See scripts/db-test.mjs.
-- Fixture ids end in d1 to d3 and f2. Every fixture name carries "Quill" so it never clashes with real data.

create temp table t_ids (k text primary key, v text);
grant all on t_ids to public;

-- ---------------------------------------------------------------------------
-- Setup (as the table owner)
-- ---------------------------------------------------------------------------
do $$
begin
  if not (select bootstrap_completed from public.app_settings where id = 'default') then
    insert into auth.users (id, email, raw_user_meta_data)
    values ('00000000-0000-0000-0000-0000000000f2', 'founder3@fixture.test', '{"full_name":"Fixture Founder Three"}');
  end if;
end $$;

insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-0000000000d1', 'quill.manager@ethosorthodontics.com.au', '{"full_name":"Quill Manager"}'),
  ('00000000-0000-0000-0000-0000000000d2', 'quill.agent@ethosorthodontics.com.au', '{"full_name":"Quill Agent"}'),
  ('00000000-0000-0000-0000-0000000000d3', 'quill.off@ethosorthodontics.com.au', '{"full_name":"Quill Off"}');
update public.profiles set role_key = 'manager' where auth_user_id = '00000000-0000-0000-0000-0000000000d1';
update public.profiles set role_key = 'agent' where auth_user_id in ('00000000-0000-0000-0000-0000000000d2', '00000000-0000-0000-0000-0000000000d3');
update public.profiles set status = 'deactivated' where auth_user_id = '00000000-0000-0000-0000-0000000000d3';

-- ---------------------------------------------------------------------------
-- 14. Who may call what
-- ---------------------------------------------------------------------------
select pg_temp.as_anon();
select pg_temp.expect_error($$select api.referrers_search('a')$$, '42501', '14.1 anon cannot search referrers');
select pg_temp.expect_error($$select api.referrers_list()$$, '42501', '14.2 anon cannot list referrers');
select pg_temp.expect_error($$select api.practices_list()$$, '42501', '14.3 anon cannot list practices');
select pg_temp.expect_error($$select api.notices_page()$$, '42501', '14.4 anon cannot read notices');
select pg_temp.expect_error($$select api.referrer_create('{}'::jsonb)$$, '42501', '14.5 anon cannot create a referrer');
select pg_temp.as_owner();

select pg_temp.as_user('00000000-0000-0000-0000-0000000000d3');
select pg_temp.expect_error($$select api.referrers_list()$$, '42501', '14.6 a deactivated user lists no referrers');
select pg_temp.expect_error($$select api.practices_search('a')$$, '42501', '14.7 a deactivated user searches no practices');
select pg_temp.expect_error($$select api.notices_page()$$, '42501', '14.8 a deactivated user reads no notices');
select pg_temp.expect_error($$select api.notice_create('{}'::jsonb)$$, '42501', '14.9 a deactivated user cannot create a notice');
select pg_temp.as_owner();

-- ---------------------------------------------------------------------------
-- 15. Practices
-- ---------------------------------------------------------------------------
select pg_temp.as_user('00000000-0000-0000-0000-0000000000d1');

insert into t_ids select 'p1', api.practice_create(
  '{"name":"  Quill Dental ","suburb":"Zetaville","postcode":"4999","phone":"07 3123 4567","email":"hello@quill.test"}'::jsonb) ->> 'id';
select pg_temp.check_true((select v from t_ids where k = 'p1') is not null, '15.1 a practice is created and its id comes back');
select pg_temp.check_true(
  (api.practice_get((select v from t_ids where k = 'p1')::uuid) ->> 'name') = 'Quill Dental'
  and (api.practice_get((select v from t_ids where k = 'p1')::uuid) ->> 'phone') = '0731234567',
  '15.2 the name is trimmed and the phone is kept as digits');
select pg_temp.check_true(api.practice_get(gen_random_uuid()) is null, '15.3 an unknown practice comes back as null');

select pg_temp.expect_error($$select api.practice_create('{"name":"Quill Dental","suburb":"Zetaville","postcode":"4999"}'::jsonb)$$, '23505',
  '15.4 the same name and postcode is refused with a plain message');
select pg_temp.expect_error($$select api.practice_create('{"name":"","postcode":"4999"}'::jsonb)$$, '22023', '15.5 a practice needs a name');
select pg_temp.expect_error($$select api.practice_create('{"name":"Quill Bad Post","postcode":"12"}'::jsonb)$$, '22023', '15.6 a postcode is four digits');
select pg_temp.expect_error($$select api.practice_create('{"name":"Quill Bad Phone","phone":"123"}'::jsonb)$$, '22023', '15.7 a practice phone must be an Australian number');
select pg_temp.expect_error($$select api.practice_create('{"name":"Quill Bad Mail","email":"nope"}'::jsonb)$$, '22023', '15.8 a practice email must look like an email');

insert into t_ids select 'p2', api.practice_create('{"name":"Quill Dental","suburb":"Elsewhere","postcode":"4998"}'::jsonb) ->> 'id';
select pg_temp.check_true((select v from t_ids where k = 'p2') is not null, '15.9 the same name with another postcode is a different practice');

select pg_temp.check_true(jsonb_array_length(api.practices_search('quill dental')) = 2, '15.10 search finds a practice by name');
select pg_temp.check_true(jsonb_array_length(api.practices_search('ZETAVILLE')) >= 1, '15.11 search finds a practice by suburb, ignoring case');
select pg_temp.check_true(exists (select 1 from jsonb_array_elements(api.practices_search('4999')) x where x ->> 'name' = 'Quill Dental' and x ->> 'postcode' = '4999'),
  '15.12 search finds a practice by postcode');
select pg_temp.check_true(jsonb_array_length(api.practices_search('quill dental', 1)) = 1, '15.13 search honours the limit');
select pg_temp.check_true(exists (select 1 from jsonb_array_elements(api.practices_list()) x where x ->> 'id' = (select v from t_ids where k = 'p1')),
  '15.14 the full list holds the practice');

select api.practice_update((select v from t_ids where k = 'p1')::uuid, '{"suburb":"Zetaville North"}'::jsonb);
select pg_temp.check_true((api.practice_get((select v from t_ids where k = 'p1')::uuid) ->> 'suburb') = 'Zetaville North', '15.15 a practice edit is saved');
select pg_temp.expect_error(format($f$select api.practice_update(%L::uuid, '{"postcode":"4999"}'::jsonb)$f$, (select v from t_ids where k = 'p2')), '23505',
  '15.16 an edit that collides with another practice is refused');
select pg_temp.expect_error($$select api.practice_update(gen_random_uuid(), '{"name":"x"}'::jsonb)$$, 'P0002', '15.17 editing an unknown practice says so');
select pg_temp.as_owner();

select pg_temp.check_true((select count(*) from public.audit_log where entity_type = 'practice' and entity_id = (select v from t_ids where k = 'p1')
                                 and action = 'update' and summary = 'Practice details updated: suburb') = 1,
  '15.18 the edit is in the audit log as field names only');
select pg_temp.check_true((select count(*) from public.audit_log where entity_type = 'practice' and action = 'create' and summary like 'Practice Quill Dental added') = 2,
  '15.19 each creation is in the audit log');

-- An edit that changes nothing writes no audit row.
select pg_temp.as_user('00000000-0000-0000-0000-0000000000d2');
select api.practice_update((select v from t_ids where k = 'p1')::uuid, '{"suburb":"Zetaville North"}'::jsonb);
select pg_temp.check_true(api.practice_get((select v from t_ids where k = 'p1')::uuid) is not null, '15.20 an agent can edit practices');
select pg_temp.as_owner();
select pg_temp.check_true((select count(*) from public.audit_log where entity_type = 'practice' and entity_id = (select v from t_ids where k = 'p1') and action = 'update') = 1,
  '15.21 an edit that changes nothing writes no audit row');

-- ---------------------------------------------------------------------------
-- 16. Referrers
-- ---------------------------------------------------------------------------
select pg_temp.as_user('00000000-0000-0000-0000-0000000000d2');

insert into t_ids select 'r1', api.referrer_create(jsonb_build_object(
  'title', 'Dr', 'firstName', ' Quinn ', 'lastName', 'Quillfeather', 'type', 'GP', 'segment', 'Core',
  'practiceId', (select v from t_ids where k = 'p1'), 'phone', '0412 345 678', 'email', 'quinn@quill.test')) ->> 'id';
select pg_temp.check_true((select v from t_ids where k = 'r1') ~ '^R\d{4,}$', '16.1 an agent adds a referrer and the server assigns an R id');
select pg_temp.check_true(
  (api.referrer_get((select v from t_ids where k = 'r1')) ->> 'phone') = '0412345678'
  and (api.referrer_get((select v from t_ids where k = 'r1')) ->> 'firstName') = 'Quinn'
  and (api.referrer_get((select v from t_ids where k = 'r1')) ->> 'active') = 'true',
  '16.2 the phone is kept as digits, the name is trimmed and the referrer is active');
select pg_temp.check_true(api.referrer_get('R0') is null, '16.3 an unknown referrer comes back as null');

select pg_temp.expect_error($$select api.referrer_create('{"lastName":"X","type":"GP","segment":"Core"}'::jsonb)$$, '22023', '16.4 a referrer needs a first name');
select pg_temp.expect_error($$select api.referrer_create('{"firstName":"X","type":"GP","segment":"Core"}'::jsonb)$$, '22023', '16.5 a referrer needs a last name');
select pg_temp.expect_error($$select api.referrer_create('{"firstName":"X","lastName":"Y","segment":"Core"}'::jsonb)$$, '22023', '16.6 a referrer needs a type');
select pg_temp.expect_error($$select api.referrer_create('{"firstName":"X","lastName":"Y","type":"GP"}'::jsonb)$$, '22023', '16.7 a referrer needs a segment');
select pg_temp.expect_error($$select api.referrer_create('{"firstName":"X","lastName":"Y","type":"GP","segment":"Core","phone":"123"}'::jsonb)$$, '22023', '16.8 a bad phone is refused');
select pg_temp.expect_error($$select api.referrer_create('{"firstName":"X","lastName":"Y","type":"GP","segment":"Core","email":"nope"}'::jsonb)$$, '22023', '16.9 a bad email is refused');
select pg_temp.expect_error($$select api.referrer_create(jsonb_build_object('firstName','X','lastName','Y','type','GP','segment','Core','practiceId', gen_random_uuid()))$$, '22023',
  '16.10 an unknown practice is refused');
select pg_temp.expect_error($$select api.referrer_create('{"firstName":"X","lastName":"Y","type":"GP","segment":"Core","practiceId":"abc"}'::jsonb)$$, '22023',
  '16.11 a practice id that is not a uuid is refused, not trusted');
select pg_temp.expect_error($$select api.referrer_create(jsonb_build_object('firstName','X','lastName','Y','type','GP','segment','Core','primaryClinicId', gen_random_uuid()))$$, '22023',
  '16.12 an unknown clinic is refused');
select pg_temp.expect_error($$select api.referrer_create('{"firstName":"X","lastName":"Y","type":"GP","segment":"Core","active":false}'::jsonb)$$, '42501',
  '16.13 an agent cannot add an inactive referrer');

insert into t_ids select 'r2', api.referrer_create(jsonb_build_object(
  'firstName', 'Quincy', 'lastName', 'Quillfeather', 'type', 'Dentist', 'segment', 'Growth',
  'practiceId', (select v from t_ids where k = 'p1'))) ->> 'id';
select pg_temp.check_true(substr((select v from t_ids where k = 'r2'), 2)::bigint = substr((select v from t_ids where k = 'r1'), 2)::bigint + 1,
  '16.14 the next id is one higher than the last');
select pg_temp.as_owner();

select pg_temp.as_user('00000000-0000-0000-0000-0000000000d1');
insert into t_ids select 'r3', api.referrer_create('{"firstName":"Zed","lastName":"Quillfeather","type":"GP","segment":"Core","active":false}'::jsonb) ->> 'id';
select pg_temp.check_true((api.referrer_get((select v from t_ids where k = 'r3')) ->> 'active') = 'false', '16.15 a manager can add an inactive referrer');
insert into t_ids select 'r4', api.referrer_create('{"firstName":"Oona","lastName":"O''Quillshea","type":"GP","segment":"Core"}'::jsonb) ->> 'id';

-- search (typeahead)
select pg_temp.check_true(jsonb_array_length(api.referrers_search('quillfeather')) = 2, '16.16 search finds active referrers by name and leaves out inactive ones');
select pg_temp.check_true((api.referrers_search('quillfeather') -> 0 ->> 'firstName') = 'Quincy', '16.17 search results are sorted by name');
select pg_temp.check_true(jsonb_array_length(api.referrers_search('oquillshea')) = 1 and jsonb_array_length(api.referrers_search('O''Quillshea')) = 1,
  '16.18 search ignores punctuation in names');
select pg_temp.check_true(jsonb_array_length(api.referrers_search('QUILL DENTAL')) = 2, '16.19 search finds referrers by practice name');
select pg_temp.check_true(jsonb_array_length(api.referrers_search((select lower(v) from t_ids where k = 'r4'))) = 1, '16.20 search finds a referrer by exact id, ignoring case');
select pg_temp.check_true(jsonb_array_length(api.referrers_search('quillfeather', 1)) = 1, '16.21 search honours the limit');

-- list
select pg_temp.check_true((api.referrers_list('{"search":"quillfeather"}'::jsonb) ->> 'total')::int = 3, '16.22 the list counts matches across all pages, inactive included');
select pg_temp.check_true((api.referrers_list('{"search":"quillfeather","activeOnly":true}'::jsonb) ->> 'total')::int = 2, '16.23 active only leaves out inactive referrers');
select pg_temp.check_true((api.referrers_list('{"search":"quillfeather","segment":"Growth"}'::jsonb) ->> 'total')::int = 1, '16.24 the segment filter works');
select pg_temp.check_true((api.referrers_list('{"search":"quillfeather","professionalType":"Dentist"}'::jsonb) ->> 'total')::int = 1, '16.25 the type filter works');
select pg_temp.check_true((api.referrers_list('{"search":"quillfeather","sort":"name"}'::jsonb) -> 'items' -> 0 ->> 'firstName') = 'Quincy'
  and (api.referrers_list('{"search":"quillfeather","sort":"name","desc":true}'::jsonb) -> 'items' -> 0 ->> 'firstName') = 'Zed',
  '16.26 sort by name goes both ways');
select pg_temp.check_true((api.referrers_list('{"search":"quillfeather","limit":2}'::jsonb) -> 'items') is not null
  and jsonb_array_length(api.referrers_list('{"search":"quillfeather","limit":2}'::jsonb) -> 'items') = 2
  and (api.referrers_list('{"search":"quillfeather","limit":2}'::jsonb) ->> 'total')::int = 3,
  '16.27 a page holds the limit and the total still counts every match');
select pg_temp.check_true(jsonb_array_length(api.referrers_list('{"search":"quillfeather","limit":2,"offset":2}'::jsonb) -> 'items') = 1, '16.28 the second page holds the rest');
select pg_temp.check_true((api.referrers_list('{"limit":5000}'::jsonb) ->> 'limit')::int = 1000, '16.29 the limit is capped at 1,000');
select pg_temp.check_true((api.referrers_list('{}'::jsonb) ->> 'limit')::int = 100, '16.30 the default page is 100');
select pg_temp.expect_error($$select api.referrers_list('{"sort":"password"}'::jsonb)$$, '22023', '16.31 an unknown sort field is refused');
select pg_temp.check_true(
  (api.referrers_list('{"search":"quillfeather","clinicId":"abc"}'::jsonb) ->> 'total')::int = 0,
  '16.32 a clinic id that is not a uuid matches nothing');
select pg_temp.check_true(
  exists (select 1 from jsonb_array_elements(api.referrers_list('{"search":"quincy quillfeather"}'::jsonb) -> 'items') x
          where x ->> 'practiceName' = 'Quill Dental' and x ->> 'suburb' = 'Zetaville North'),
  '16.33 list rows carry the practice name and suburb');
select pg_temp.check_true(
  (select count(*) from jsonb_array_elements(api.referrers_list('{"search":"quillfeather","sort":"practice"}'::jsonb) -> 'items')) = 3
  and (select count(*) from jsonb_array_elements(api.referrers_list('{"search":"quillfeather","sort":"conversion"}'::jsonb) -> 'items')) = 3
  and (select count(*) from jsonb_array_elements(api.referrers_list('{"search":"quillfeather","sort":"lastReferral","desc":true}'::jsonb) -> 'items')) = 3,
  '16.34 the practice, conversion and last referral sorts run');
select pg_temp.as_owner();

-- conversion rate is worked out on the server and never leaves 0 to 100
update public.referrers set total_referrals = 10, total_started = 4 where id = (select v from t_ids where k = 'r1');
update public.referrers set total_referrals = 5, total_started = 12 where id = (select v from t_ids where k = 'r2');
select pg_temp.as_user('00000000-0000-0000-0000-0000000000d1');
select pg_temp.check_true(
  (select x ->> 'conversionRate' from jsonb_array_elements(api.referrers_list('{"search":"quinn quillfeather"}'::jsonb) -> 'items') x limit 1) = '40'
  and (select x ->> 'conversionRate' from jsonb_array_elements(api.referrers_list('{"search":"quincy quillfeather"}'::jsonb) -> 'items') x limit 1) = '100'
  and (select (x -> 'conversionRate') = 'null'::jsonb from jsonb_array_elements(api.referrers_list('{"search":"zed quillfeather"}'::jsonb) -> 'items') x limit 1),
  '16.35 conversion is started over total, capped at 100, and null with no referrals');
select pg_temp.check_true(api.referrer_types() ? 'GP' and api.referrer_types() ? 'Dentist', '16.36 the type list holds the types in use');
select pg_temp.check_true(
  api.referrer_existing_ids(array[(select v from t_ids where k = 'r1'), 'R999999999']) = to_jsonb(array[(select v from t_ids where k = 'r1')]),
  '16.37 existing ids returns only the ids that are in the master');
select pg_temp.as_owner();

-- Edits (an agent)
select pg_temp.as_user('00000000-0000-0000-0000-0000000000d2');
select pg_temp.check_true(
  (api.referrer_update((select v from t_ids where k = 'r1'), '{"phone":"0498 765 432","email":"q2@quill.test"}'::jsonb) ->> 'phone') = '0498765432',
  '16.38 an agent edits a referrer and the phone is kept as digits');
select pg_temp.as_owner();
select pg_temp.check_true((select count(*) from public.audit_log where entity_type = 'referrer' and entity_id = (select v from t_ids where k = 'r1')
                                 and action = 'update' and summary = 'Referrer details updated: Phone, Email') = 1,
  '16.39 the audit row names the fields and holds no values');

select pg_temp.as_user('00000000-0000-0000-0000-0000000000d2');
select api.referrer_update((select v from t_ids where k = 'r1'), '{"phone":"0498765432"}'::jsonb);
select pg_temp.as_owner();
select pg_temp.check_true((select count(*) from public.audit_log where entity_type = 'referrer' and entity_id = (select v from t_ids where k = 'r1') and action = 'update') = 1,
  '16.40 an edit that changes nothing writes no audit row');

select pg_temp.as_user('00000000-0000-0000-0000-0000000000d2');
select pg_temp.expect_error(format($f$select api.referrer_update(%L, '{"active":false}'::jsonb)$f$, (select v from t_ids where k = 'r1')), '42501',
  '16.41 an agent cannot deactivate a referrer');
select pg_temp.expect_error($$select api.referrer_update('R0', '{"phone":"0411 111 111"}'::jsonb)$$, 'P0002', '16.42 editing an unknown referrer says so');
select pg_temp.expect_error(format($f$select api.referrer_update(%L, '[]'::jsonb)$f$, (select v from t_ids where k = 'r1')), '22023', '16.43 the patch must be an object');
select pg_temp.expect_error(format($f$select api.referrer_update(%L, '{"email":"bad"}'::jsonb)$f$, (select v from t_ids where k = 'r1')), '22023', '16.44 an edit to a bad email is refused');
select pg_temp.expect_error(format($f$select api.referrer_update(%L, '{"firstName":""}'::jsonb)$f$, (select v from t_ids where k = 'r1')), '22023', '16.45 an edit cannot blank the first name');
select pg_temp.as_owner();

-- Only the fields that changed are checked, so old imported data never blocks an unrelated edit.
update public.referrers set email = 'not-an-email' where id = (select v from t_ids where k = 'r2');
select pg_temp.as_user('00000000-0000-0000-0000-0000000000d2');
select pg_temp.check_true(
  (api.referrer_update((select v from t_ids where k = 'r2'), '{"phone":"0411 111 111"}'::jsonb) ->> 'phone') = '0411111111',
  '16.46 an edit does not fail on an old bad value in a field it did not touch');
select pg_temp.as_owner();

select pg_temp.as_user('00000000-0000-0000-0000-0000000000d1');
select pg_temp.check_true((api.referrer_update((select v from t_ids where k = 'r1'), '{"active":false}'::jsonb) ->> 'active') = 'false', '16.47 a manager deactivates a referrer');
select pg_temp.check_true((api.referrer_update((select v from t_ids where k = 'r1'), '{"active":true}'::jsonb) ->> 'active') = 'true', '16.48 a manager reactivates a referrer');
select pg_temp.check_true((api.referrer_update((select v from t_ids where k = 'r1'), '{"email":null}'::jsonb) -> 'email') = 'null'::jsonb, '16.49 a field can be cleared');
select pg_temp.check_true((api.referrer_update((select v from t_ids where k = 'r1'), '{"active":null}'::jsonb) ->> 'active') = 'true', '16.50 a null active leaves the flag alone');
select pg_temp.as_owner();
select pg_temp.check_true((select count(*) from public.audit_log where entity_type = 'referrer' and action = 'create' and summary = 'Referrer ' || (select v from t_ids where k = 'r1') || ' added') = 1,
  '16.51 creation is in the audit log');

-- ---------------------------------------------------------------------------
-- 17. Edge history
-- ---------------------------------------------------------------------------
insert into public.referrer_history (referrer_id, received_on, booked)
select (select v from t_ids where k = 'r1'), d, b
from (values (date '2024-06-30', true), (date '2024-08-01', true), (date '2025-01-10', false),
             (date '2025-09-01', true), (date '2026-01-01', false)) v (d, b);

select pg_temp.as_user('00000000-0000-0000-0000-0000000000d2');
select pg_temp.check_true(
  (api.referrer_history_stats((select v from t_ids where k = 'r1')) -> 'fy25') = '{"referrals":2,"booked":1}'::jsonb
  and (api.referrer_history_stats((select v from t_ids where k = 'r1')) -> 'fy26') = '{"referrals":2,"booked":1}'::jsonb,
  '17.1 the profile counts follow the 1 July financial year');
select pg_temp.check_true(
  (api.referrer_history_page((select v from t_ids where k = 'r1')) ->> 'total')::int = 5
  and (api.referrer_history_page((select v from t_ids where k = 'r1')) -> 'items' -> 0 ->> 'receivedOn') = '2026-01-01',
  '17.2 history pages newest first and counts every row');
select pg_temp.check_true(
  jsonb_array_length(api.referrer_history_page((select v from t_ids where k = 'r1'), '{"limit":2,"offset":4}'::jsonb) -> 'items') = 1,
  '17.3 history honours the offset and limit');
select pg_temp.check_true(
  (api.referrer_history_page((select v from t_ids where k = 'r1'), '{"sort":"booked","desc":true}'::jsonb) -> 'items' -> 0 ->> 'booked') = 'true'
  and (api.referrer_history_page((select v from t_ids where k = 'r1'), '{"sort":"clinic"}'::jsonb) ->> 'total')::int = 5
  and (api.referrer_history_page((select v from t_ids where k = 'r1'), '{"sort":"orthodontist"}'::jsonb) ->> 'total')::int = 5,
  '17.4 history sorts by booked, clinic and orthodontist');
select pg_temp.expect_error(format($f$select api.referrer_history_page(%L, '{"sort":"notes"}'::jsonb)$f$, (select v from t_ids where k = 'r1')), '22023', '17.5 an unknown history sort is refused');
select pg_temp.check_true(
  jsonb_array_length(api.referrer_history_list((select v from t_ids where k = 'r1'))) = 5
  and (api.referrer_history_list((select v from t_ids where k = 'r1')) -> 0 ->> 'receivedOn') = '2026-01-01',
  '17.6 the full history list is newest first');
select pg_temp.check_true(jsonb_array_length(api.referrer_history_list('R0')) = 0 and (api.referrer_history_stats('R0') -> 'fy25' ->> 'referrals') = '0',
  '17.7 an unknown referrer has no history');
select pg_temp.as_owner();

-- ---------------------------------------------------------------------------
-- 18. Referrer notices
-- ---------------------------------------------------------------------------
insert into public.referrals (source, patient_first_name, patient_last_name, dedupe_key, referrer_id)
values ('email', 'Zzpatient', 'Testcase', 'testcase|zzpatient|', (select v from t_ids where k = 'r1')),
       ('email', 'Zzorphan', 'Testcase', 'testcase|zzorphan|', null);
insert into t_ids select 'f1', id::text from public.referrals where patient_first_name = 'Zzpatient';
insert into t_ids select 'f2', id::text from public.referrals where patient_first_name = 'Zzorphan';

select pg_temp.as_user('00000000-0000-0000-0000-0000000000d2');
select pg_temp.expect_error(format($f$select api.notice_create(jsonb_build_object('referralId', %L, 'kind', 'thank_you'))$f$, (select v from t_ids where k = 'f2')), '22023',
  '18.1 a referral with no referrer from the master cannot get a notice');
select pg_temp.expect_error(format($f$select api.notice_create(jsonb_build_object('referralId', %L, 'kind', 'bogus'))$f$, (select v from t_ids where k = 'f1')), '22023',
  '18.2 an unknown notice type is refused');
select pg_temp.expect_error($$select api.notice_create(jsonb_build_object('referralId', gen_random_uuid(), 'kind', 'thank_you'))$$, 'P0002', '18.3 a notice for an unknown referral says so');
select pg_temp.expect_error($$select api.notice_create('{"referralId":"abc","kind":"thank_you"}'::jsonb)$$, 'P0002', '18.4 a referral id that is not a uuid is not trusted');

insert into t_ids select 'n1', api.notice_create(jsonb_build_object(
  'referralId', (select v from t_ids where k = 'f1'), 'kind', 'missing_info',
  'missingItems', jsonb_build_array('Mobile number', '  '), 'note', 'Please send the mobile number')) ->> 'id';
select pg_temp.check_true((select v from t_ids where k = 'n1') is not null, '18.5 an agent creates a notice');
select pg_temp.check_true(
  (api.notices_list(jsonb_build_object('referralId', (select v from t_ids where k = 'f1'))) -> 0 ->> 'status') = 'pending'
  and (api.notices_list(jsonb_build_object('referralId', (select v from t_ids where k = 'f1'))) -> 0 -> 'missingItems') = '["Mobile number"]'::jsonb
  and (api.notices_list(jsonb_build_object('referralId', (select v from t_ids where k = 'f1'))) -> 0 ->> 'note') = 'Please send the mobile number',
  '18.6 the notice starts pending, blank missing items are dropped and the note is kept');
select pg_temp.check_true(jsonb_array_length(api.notices_list('{"referralId":"abc"}'::jsonb)) = 0, '18.7 a referral id that is not a uuid matches nothing');

-- the list
select pg_temp.check_true((api.notices_page(jsonb_build_object('referrerId', (select v from t_ids where k = 'r1'), 'status', 'pending')) ->> 'total')::int = 1,
  '18.8 the notice list filters by referrer and status');
select pg_temp.check_true((api.notices_page('{"search":"zzpatient"}'::jsonb) ->> 'total')::int = 1, '18.9 the notice list searches the patient name');
select pg_temp.check_true((api.notices_page('{"search":"quinn quillfeather"}'::jsonb) ->> 'total')::int = 1, '18.10 the notice list searches the referrer name');
select pg_temp.check_true((api.notices_page('{"search":"quill dental"}'::jsonb) ->> 'total')::int = 1, '18.11 the notice list searches the practice name');
select pg_temp.check_true(
  (api.notices_page(jsonb_build_object('referrerId', (select v from t_ids where k = 'r1'),
     'search', (select reference_number from public.referrals where id = (select v from t_ids where k = 'f1')::uuid))) ->> 'total')::int = 1,
  '18.12 the notice list searches the reference number');
select pg_temp.check_true(
  exists (select 1 from jsonb_array_elements(api.notices_page(jsonb_build_object('referrerId', (select v from t_ids where k = 'r1'))) -> 'items') x
          where x ->> 'referrerName' = 'Quinn Quillfeather' and x ->> 'practiceName' = 'Quill Dental'
            and x ->> 'patientName' = 'Zzpatient Testcase' and x ->> 'referenceNumber' like 'REF-%'
            and x ->> 'createdByName' = 'Quill Agent' and x ->> 'kind' = 'missing_info'),
  '18.13 notice rows carry the joined names and the reference number');
select pg_temp.check_true(
  (select count(*) from unnest(array['createdAt', 'referrer', 'patient', 'type', 'status', 'createdBy']) f
   where (api.notices_page(jsonb_build_object('sort', f, 'search', 'zzpatient')) ->> 'total')::int = 1) = 6,
  '18.14 every notice sort field runs');
select pg_temp.expect_error($$select api.notices_page('{"sort":"note"}'::jsonb)$$, '22023', '18.15 an unknown notice sort is refused');
select pg_temp.check_true((api.notices_page('{"limit":99999}'::jsonb) ->> 'limit')::int = 1000, '18.16 the notice list is capped at 1,000 a page');

-- marking sent and dismissed
select pg_temp.expect_error(format($f$select api.notice_update(%L::uuid, 'pending')$f$, (select v from t_ids where k = 'n1')), '22023', '18.17 a notice can only be marked sent or dismissed');
select pg_temp.expect_error($$select api.notice_update(gen_random_uuid(), 'sent')$$, 'P0002', '18.18 updating an unknown notice says so');
select pg_temp.check_true(
  (api.notice_update((select v from t_ids where k = 'n1')::uuid, 'sent', '{"subject":"Thank you","body":"Hello"}'::jsonb) ->> 'status') = 'sent',
  '18.19 a notice is marked sent');
select pg_temp.as_owner();
select pg_temp.check_true(
  (select sent_at is not null and email_subject = 'Thank you' and email_body = 'Hello'
          and sent_by = (select id from public.profiles where auth_user_id = '00000000-0000-0000-0000-0000000000d2')
   from public.referrer_notifications where id = (select v from t_ids where k = 'n1')::uuid),
  '18.20 sent records who, when and the wording as sent, taken from the session');
select pg_temp.as_user('00000000-0000-0000-0000-0000000000d2');
select pg_temp.check_true(
  (api.notice_update((select v from t_ids where k = 'n1')::uuid, 'dismissed') ->> 'status') = 'dismissed'
  and (api.notice_update((select v from t_ids where k = 'n1')::uuid, 'dismissed') -> 'sentAt') = 'null'::jsonb,
  '18.21 a notice is dismissed and the sent time is cleared');
select pg_temp.as_owner();
select pg_temp.check_true(
  (select count(*) from public.audit_log where entity_type = 'referrer_notification' and entity_id = (select v from t_ids where k = 'n1')
     and ((action = 'notification_created' and summary = 'Referrer notice created: Thank you and missing info')
       or (action = 'notification_sent' and summary = 'Referrer notice marked sent: Thank you and missing info')
       or (action = 'update' and summary = 'Referrer notice dismissed: Thank you and missing info'))) = 4,
  '18.22 create, sent and dismissed (twice) are in the audit log in plain language');
select pg_temp.check_true(
  (select count(*) from public.audit_log where at = now() and (summary ilike '%quinn%' or summary ilike '%zzpatient%' or summary ilike '%quillfeather%')) = 0,
  '18.23 no audit summary holds a referrer or patient name');
