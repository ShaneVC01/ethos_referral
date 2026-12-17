-- phase3f_master.test.sql
-- Loading the Referrer Master from the Import screen and linking referrals to referrers (migration 0016).
-- Self contained, rolled back, safe on a populated database (counts are never asserted, only the fixture rows).
-- Fixture ids end in a8, a9 and b4. Fixture referrers are R9100001 to R9100005 (surnames Zzmast and Zzdup), the practices are
-- "Zzmaster ...", the referrals have the surname "Zzmaster". Role grants start from the defaults.

create temp table if not exists t_ids (k text primary key, v text);
grant all on t_ids to public;
create temp table t_mres (n serial, res jsonb);
grant all on t_mres to public;
grant all on sequence t_mres_n_seq to public;

-- ---------------------------------------------------------------------------
-- Setup (as the table owner)
-- ---------------------------------------------------------------------------
do $$
begin
  if not (select bootstrap_completed from public.app_settings where id = 'default') then
    insert into auth.users (id, email, raw_user_meta_data)
    values ('00000000-0000-0000-0000-0000000000b4', 'founder11@fixture.test', '{"full_name":"Fixture Founder Eleven"}');
  end if;
end $$;

insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-0000000000a8', 'zzmaster.admin@ethosorthodontics.com.au', '{"full_name":"Zzmaster Admin"}'),
  ('00000000-0000-0000-0000-0000000000a9', 'zzmaster.agent@ethosorthodontics.com.au', '{"full_name":"Zzmaster Agent"}');
update public.profiles set role_key = 'admin' where auth_user_id = '00000000-0000-0000-0000-0000000000a8';
update public.profiles set role_key = 'agent' where auth_user_id = '00000000-0000-0000-0000-0000000000a9';

insert into public.clinics (code, name) values ('ZZM', 'Zzmaster Clinic');
insert into t_ids select 'm_clinic', id::text from public.clinics where code = 'ZZM';

create function pg_temp.mcand(p_first text, p_last text, p_phone text, p_extra jsonb default '{}'::jsonb) returns jsonb language sql as $$
  select jsonb_build_object(
    'receivedAt', '2026-03-02T00:00:00+10:00', 'source', 'other', 'submissionType', 'new_appointment',
    'patientFirstName', p_first, 'patientLastName', p_last, 'dob', null, 'phone', p_phone,
    'contactPerson', null, 'email', null, 'address', null,
    'preferredClinicId', null, 'preferredClinicIsNearest', false,
    'preferredOrthodontistId', null, 'preferredOrthodontistIsNextAvailable', false,
    'referrerId', null, 'referrerText', null, 'comments', null, 'ageGroup', null,
    'flags', jsonb_build_object('urgent', false, 'existingPatient', false, 'sibling', false, 'hcf', false,
                                'languageSupport', false, 'femaleOrthoRequested', false)) || p_extra
$$;
grant execute on function pg_temp.mcand(text, text, text, jsonb) to public;

create function pg_temp.mlast(p_key text) returns int language sql stable as $$
  select (res ->> p_key)::int from t_mres order by n desc limit 1
$$;
grant execute on function pg_temp.mlast(text) to public;

create function pg_temp.mid(p_key text) returns text language sql stable as $$ select v from t_ids where k = p_key $$;
grant execute on function pg_temp.mid(text) to public;

-- ---------------------------------------------------------------------------
-- 70. Who may load the master and link referrals
-- ---------------------------------------------------------------------------
select pg_temp.as_anon();
select pg_temp.expect_error($$select api.master_load_practices('[]')$$, '42501', '70.1 anon cannot load practices');
select pg_temp.expect_error($$select api.referrals_link_referrers()$$, '42501', '70.2 anon cannot link referrals');
select pg_temp.as_owner();

select pg_temp.as_user('00000000-0000-0000-0000-0000000000a9');
select pg_temp.expect_error($$select api.master_load_practices('[]')$$, '42501', '70.3 an agent cannot load practices');
select pg_temp.expect_error($$select api.master_load_referrers('[]')$$, '42501', '70.4 an agent cannot load referrers');
select pg_temp.expect_error($$select api.master_load_history('[]')$$, '42501', '70.5 an agent cannot load history');
select pg_temp.expect_error($$select api.master_load_finish()$$, '42501', '70.6 an agent cannot finish a load');
select pg_temp.expect_error($$select api.referrals_link_referrers()$$, '42501', '70.7 an agent cannot link referrals');
select pg_temp.as_owner();

select pg_temp.as_user('00000000-0000-0000-0000-0000000000a8');
select pg_temp.expect_error($$select api.master_load_practices('{}')$$, '22023', '70.8 practices must be a list');
select pg_temp.expect_error($$select api.master_load_referrers('{}')$$, '22023', '70.9 referrers must be a list');
select pg_temp.expect_error($$select api.master_load_history('null')$$, '22023', '70.10 history must be a list');
select pg_temp.expect_error($$select api.master_load_referrers((select jsonb_agg(jsonb_build_object('id', 'R' || g)) from generate_series(1, 501) g))$$,
  '22023', '70.11 more than 500 rows in one call is refused');
select pg_temp.as_owner();

-- ---------------------------------------------------------------------------
-- 71. Practices: matched on name and postcode, blanks filled, nothing overwritten
-- ---------------------------------------------------------------------------
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a8');
insert into t_mres (res) select api.master_load_practices('[
  {"name":"Zzmaster Dental","segment":"Active","suburb":"Zzville","state":"QLD","postcode":"4000"},
  {"name":"  ZZMASTER DENTAL ","suburb":"Duplicate","postcode":"4000"},
  {"name":"Zzmaster Ortho"},
  {"name":"   ","suburb":"Nowhere"}]'::jsonb);
select pg_temp.as_owner();
select pg_temp.check_true(pg_temp.mlast('received') = 4 and pg_temp.mlast('added') = 2 and pg_temp.mlast('updated') = 0,
  '71.1 two practices added, the repeat in the same call and the blank name are not');
select pg_temp.check_true((select count(*) from public.practices where lower(name) like 'zzmaster%') = 2, '71.2 two practice rows exist');

select pg_temp.as_user('00000000-0000-0000-0000-0000000000a8');
insert into t_mres (res) select api.master_load_practices('[
  {"name":"zzmaster dental","suburb":"Other","postcode":"4000","phone":"07 3000 0001"}]'::jsonb);
select pg_temp.as_owner();
select pg_temp.check_true(pg_temp.mlast('added') = 0 and pg_temp.mlast('updated') = 1, '71.3 a reload updates the practice, it does not add one');
select pg_temp.check_true(
  (select suburb from public.practices where lower(name) = 'zzmaster dental') = 'Zzville'
  and (select phone from public.practices where lower(name) = 'zzmaster dental') = '0730000001',
  '71.4 a reload fills a blank phone and keeps the suburb already held');
select pg_temp.check_true((select count(*) from public.practices where lower(name) like 'zzmaster%') = 2, '71.5 still two practice rows');

-- Segment (migration 0018): kept when a reload has none, brought up to date when it has one, and sent to the app.
select pg_temp.check_true((select segment from public.practices where lower(name) = 'zzmaster dental') = 'Active', '71.6 the segment is stored and a reload without one keeps it');
select pg_temp.check_true((select segment from public.practices where lower(name) = 'zzmaster ortho') = '', '71.7 a practice with no segment holds an empty one');
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a8');
select api.master_load_practices('[{"name":"Zzmaster Dental","segment":"Lapsing","postcode":"4000"}]'::jsonb);
select pg_temp.as_owner();
select pg_temp.check_true(
  (select segment from public.practices where lower(name) = 'zzmaster dental') = 'Lapsing'
  and (select public.practice_json(p) ->> 'segment' from public.practices p where lower(p.name) = 'zzmaster dental') = 'Lapsing',
  '71.8 a reload brings the segment up to date and the app receives it');

-- ---------------------------------------------------------------------------
-- 72. Referrers: matched on Referrer ID, practice found by name and postcode, unknown clinics become empty
-- ---------------------------------------------------------------------------
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a8');
insert into t_mres (res) select api.master_load_referrers(jsonb_build_array(
  jsonb_build_object('id', 'R9100001', 'segment', 'GP', 'type', 'Dentist', 'practiceName', 'Zzmaster Dental', 'practicePostcode', '4000',
    'title', 'Dr', 'firstName', 'Carol', 'lastName', 'Zzmast', 'phone', '0400 111 222', 'email', 'carol@zz.test',
    'primaryClinicId', pg_temp.mid('m_clinic'), 'primaryOrthodontistId', 'not-a-uuid',
    'fyReferrals', 5, 'totalReferrals', 10, 'totalStarted', 8, 'lastReferralAt', '2026-02-03', 'active', true),
  jsonb_build_object('id', 'R9100002', 'segment', 'GP', 'type', 'Dentist', 'firstName', 'Dave', 'lastName', 'Zzmast',
    'primaryClinicId', 'not-a-uuid', 'fyReferrals', 0, 'totalReferrals', 0, 'totalStarted', 0, 'active', true),
  jsonb_build_object('id', 'R9100003', 'segment', 'GP', 'firstName', 'Erin', 'lastName', 'Zzdup', 'active', true),
  jsonb_build_object('id', 'R9100004', 'segment', 'GP', 'firstName', 'Erin', 'lastName', 'Zzdup', 'active', true),
  jsonb_build_object('id', 'R9100005', 'segment', 'GP', 'firstName', 'Fay Louise', 'lastName', 'Zzmast', 'active', true),
  jsonb_build_object('id', 'X123', 'firstName', 'Not', 'lastName', 'Valid'),
  jsonb_build_object('id', 'R9100003', 'segment', 'Repeated in the same call', 'firstName', 'Erin', 'lastName', 'Zzdup')));
select pg_temp.as_owner();
select pg_temp.check_true(pg_temp.mlast('received') = 7 and pg_temp.mlast('added') = 5 and pg_temp.mlast('updated') = 0,
  '72.1 five referrers added, the bad id and the repeat in the same call are not');
select pg_temp.check_true(not exists (select 1 from public.referrers where id = 'X123'), '72.2 an id that is not R and digits is ignored');
select pg_temp.check_true(
  (select practice_id from public.referrers where id = 'R9100001') = (select id from public.practices where lower(name) = 'zzmaster dental')
  and (select practice_id from public.referrers where id = 'R9100002') is null,
  '72.3 the practice is found by name and postcode');
select pg_temp.check_true(
  (select primary_clinic_id::text from public.referrers where id = 'R9100001') = pg_temp.mid('m_clinic')
  and (select primary_orthodontist_id from public.referrers where id = 'R9100001') is null
  and (select primary_clinic_id from public.referrers where id = 'R9100002') is null,
  '72.4 a known clinic is linked, an unknown clinic or orthodontist becomes empty');
select pg_temp.check_true(
  exists (select 1 from public.referrers where id = 'R9100001' and fy_referrals = 5 and total_referrals = 10 and total_started = 8
          and last_referral_on = date '2026-02-03' and phone = '0400111222' and title = 'Dr'),
  '72.5 counts, last referral date, title and phone digits are stored');

-- A reload: counts and segment follow the master, typed details are kept, last date is kept when the file has none.
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a8');
insert into t_mres (res) select api.master_load_referrers(jsonb_build_array(
  jsonb_build_object('id', 'R9100001', 'segment', 'Updated segment', 'type', 'Specialist', 'firstName', 'Changed', 'lastName', 'Changed',
    'phone', '0499 999 999', 'fyReferrals', 7, 'totalReferrals', 12, 'totalStarted', 9, 'lastReferralAt', '2026-03-04', 'active', true)));
select pg_temp.as_owner();
select pg_temp.check_true(pg_temp.mlast('added') = 0 and pg_temp.mlast('updated') = 1, '72.6 a reload updates the referrer, it does not add one');
select pg_temp.check_true(
  exists (select 1 from public.referrers where id = 'R9100001' and segment = 'Updated segment' and type = 'Specialist'
          and fy_referrals = 7 and total_referrals = 12 and total_started = 9 and last_referral_on = date '2026-03-04'),
  '72.7 a reload brings the counts and the segment up to date');
select pg_temp.check_true(
  exists (select 1 from public.referrers where id = 'R9100001' and first_name = 'Carol' and last_name = 'Zzmast' and phone = '0400111222'),
  '72.8 a reload does not overwrite a name or phone already held');

select pg_temp.as_user('00000000-0000-0000-0000-0000000000a8');
insert into t_mres (res) select api.master_load_referrers(jsonb_build_array(
  jsonb_build_object('id', 'R9100001', 'firstName', 'Carol', 'lastName', 'Zzmast', 'active', true)));
select pg_temp.as_owner();
select pg_temp.check_true((select last_referral_on from public.referrers where id = 'R9100001') = date '2026-03-04',
  '72.9 a file with no last referral date keeps the date already held');

-- Active: a referrer switched off in the app stays off, the master can switch one off.
update public.referrers set active = false where id = 'R9100002';
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a8');
select api.master_load_referrers(jsonb_build_array(
  jsonb_build_object('id', 'R9100002', 'firstName', 'Dave', 'lastName', 'Zzmast', 'active', true),
  jsonb_build_object('id', 'R9100003', 'firstName', 'Erin', 'lastName', 'Zzdup', 'active', false)));
select pg_temp.as_owner();
select pg_temp.check_true(
  (select active from public.referrers where id = 'R9100002') = false and (select active from public.referrers where id = 'R9100003') = false,
  '72.10 the master never switches a referrer back on, but it can switch one off');

-- ---------------------------------------------------------------------------
-- 73. Edge history: matched on referrer, date and Edge patient reference, no patient names
-- ---------------------------------------------------------------------------
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a8');
insert into t_mres (res) select api.master_load_history(jsonb_build_array(
  jsonb_build_object('referrerId', 'R9100001', 'receivedOn', '2026-01-05', 'edgePatientRef', 'EDGE-1', 'clinicId', pg_temp.mid('m_clinic'), 'booked', true),
  jsonb_build_object('referrerId', 'R9100001', 'receivedOn', '2026-01-05', 'edgePatientRef', ' EDGE-1 ', 'booked', false),
  jsonb_build_object('referrerId', 'R9100001', 'receivedOn', '2026-02-01', 'notes', 'No Edge reference'),
  jsonb_build_object('referrerId', 'R9999999', 'receivedOn', '2026-02-01', 'edgePatientRef', 'EDGE-2'),
  jsonb_build_object('referrerId', 'R9100001', 'receivedOn', 'not a date', 'edgePatientRef', 'EDGE-3')));
select pg_temp.as_owner();
select pg_temp.check_true(pg_temp.mlast('received') = 5 and pg_temp.mlast('added') = 2 and pg_temp.mlast('updated') = 0 and pg_temp.mlast('skipped') = 3,
  '73.1 two history rows added, the repeat, the unknown referrer and the bad date are skipped');
select pg_temp.check_true((select count(*) from public.referrer_history where referrer_id = 'R9100001') = 2, '73.2 two history rows are held');
select pg_temp.check_true(
  (select count(*) from public.referrer_history where referrer_id = 'R9100001' and edge_patient_ref = 'EDGE-1') = 1,
  '73.3 a row repeated in one call is held once, with the reference trimmed');

select pg_temp.as_user('00000000-0000-0000-0000-0000000000a8');
insert into t_mres (res) select api.master_load_history(jsonb_build_array(
  jsonb_build_object('referrerId', 'R9100001', 'receivedOn', '2026-01-05', 'edgePatientRef', 'EDGE-1', 'booked', false),
  jsonb_build_object('referrerId', 'R9100001', 'receivedOn', '2026-02-01', 'notes', 'No Edge reference')));
select pg_temp.as_owner();
select pg_temp.check_true(pg_temp.mlast('added') = 0 and pg_temp.mlast('updated') = 2, '73.4 a reload updates the history, it does not add rows');
select pg_temp.check_true((select count(*) from public.referrer_history where referrer_id = 'R9100001') = 2
  and (select booked from public.referrer_history where referrer_id = 'R9100001' and edge_patient_ref = 'EDGE-1') = false,
  '73.5 still two history rows, with the new values');

-- ---------------------------------------------------------------------------
-- 74. Finishing a load
-- ---------------------------------------------------------------------------
insert into t_vars (k, v) values ('m_audit', (select count(*) from public.audit_log where entity_type = 'referrer_master'));
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a8');
insert into t_mres (res) select api.master_load_finish();
select pg_temp.as_owner();
select pg_temp.check_true(pg_temp.mlast('referrers') >= 5 and pg_temp.mlast('practices') >= 2 and pg_temp.mlast('history') >= 2,
  '74.1 finishing returns what the master holds');
select pg_temp.check_true((select count(*) from public.audit_log where entity_type = 'referrer_master') = (select v from t_vars where k = 'm_audit') + 1,
  '74.2 one audit entry is written for the load');
select pg_temp.check_true(
  not exists (select 1 from public.audit_log where entity_type = 'referrer_master' and summary ilike '%zzmast%'),
  '74.3 the audit entry holds no names');

-- ---------------------------------------------------------------------------
-- 75. The name rule (referrer_text_key): last name, first word of the first name, role words ignored
-- ---------------------------------------------------------------------------
select pg_temp.check_true(
  public.referrer_text_key('Ahn, Steve OHT') = 'ahn|steve'
  and public.referrer_text_key('Dr Ahn, Steve Michael') = 'ahn|steve'
  and public.referrer_text_key('AHN,  steve') = 'ahn|steve'
  and public.referrer_text_key('Smith-Jones, Anne-Marie') = 'smithjones|annemarie'
  and public.referrer_text_key('Zzmast Dental Practice') is null
  and public.referrer_text_key('Ahn,') is null
  and public.referrer_text_key(', Steve') is null
  and public.referrer_text_key(null) is null
  and public.referrer_text_key('') is null,
  '75.1 names parse like parseReferrerText: no comma, or a blank side, gives no key');

-- ---------------------------------------------------------------------------
-- 76. Linking referrals to referrers
-- ---------------------------------------------------------------------------
select public.insert_referral(public.referral_clean_input(pg_temp.mcand('L1', 'Zzmaster', '0400000301', '{"referrerText":{"name":"Zzmast, Carol OHT"}}')), 'contacting', 1, null, null, null, null);
select public.insert_referral(public.referral_clean_input(pg_temp.mcand('L2', 'Zzmaster', '0400000302', '{"referrerText":{"name":"Dr Zzmast, Dave","phone":"0400 555 666"}}')), 'contacting', 1, null, null, null, null);
select public.insert_referral(public.referral_clean_input(pg_temp.mcand('L3', 'Zzmaster', '0400000303', '{"referrerText":{"name":"ZZMAST, CAROL"}}')), 'contacting', 1, null, null, null, null);
select public.insert_referral(public.referral_clean_input(pg_temp.mcand('L4', 'Zzmaster', '0400000304', '{"referrerText":{"name":"Zzdup, Erin"}}')), 'contacting', 1, null, null, null, null);
select public.insert_referral(public.referral_clean_input(pg_temp.mcand('L5', 'Zzmaster', '0400000305', '{"referrerText":{"name":"Zzmast, Fay"}}')), 'contacting', 1, null, null, null, null);
select public.insert_referral(public.referral_clean_input(pg_temp.mcand('L6', 'Zzmaster', '0400000306', '{"referrerText":{"name":"Zzmast Dental Practice"}}')), 'contacting', 1, null, null, null, null);
select public.insert_referral(public.referral_clean_input(pg_temp.mcand('L7', 'Zzmaster', '0400000307', '{"referrerText":{"name":"Zzmast, Nobody"}}')), 'contacting', 1, null, null, null, null);
select public.insert_referral(public.referral_clean_input(pg_temp.mcand('L8', 'Zzmaster', '0400000308', '{"referrerId":"R9100001"}')), 'contacting', 1, null, null, null, null);
select pg_temp.check_true(
  (select count(*) from public.referrals where patient_last_name = 'Zzmaster' and referrer_id is null and referrer_text is not null) = 7,
  '76.1 seven fixture referrals start with a typed referrer, one already has a link');

insert into t_vars (k, v) values ('m_audit2', (select count(*) from public.audit_log where entity_type = 'referral' and summary like 'Linked % referrals to referrers%'));
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a8');
insert into t_mres (res) select api.referrals_link_referrers();
select pg_temp.as_owner();
select pg_temp.check_true(pg_temp.mlast('linked') >= 3 and pg_temp.mlast('ambiguous') >= 1, '76.2 the result counts what was linked and what was ambiguous');
select pg_temp.check_true(
  (select jsonb_typeof(res -> 'names') = 'array' and jsonb_array_length(res -> 'names') <= 50 from t_mres order by n desc limit 1),
  '76.3 the names left typed are a list of at most 50');
select pg_temp.check_true(
  (select count(*) from public.referrals where patient_last_name = 'Zzmaster' and patient_first_name in ('L1', 'L3') and referrer_id = 'R9100001' and referrer_text is null) = 2
  and (select referrer_id from public.referrals where patient_first_name = 'L2' and patient_last_name = 'Zzmaster') = 'R9100002',
  '76.4 exact names link: the plain name, the upper case name and the name with Dr in front');
select pg_temp.check_true(
  (select count(*) from public.referrals where patient_last_name = 'Zzmaster' and referrer_id is null and referrer_text is not null) = 4
  and (select referrer_text ->> 'name' from public.referrals where patient_first_name = 'L4' and patient_last_name = 'Zzmaster') = 'Zzdup, Erin',
  '76.5 a name that fits two referrers, a first name that is only part of the master name, a practice name and an unknown name stay typed');
select pg_temp.check_true(
  (select count(*) from public.audit_log where entity_type = 'referral' and summary like 'Linked % referrals to referrers%') = (select v from t_vars where k = 'm_audit2') + 1,
  '76.6 one audit entry is written for the link');

select pg_temp.as_user('00000000-0000-0000-0000-0000000000a8');
insert into t_mres (res) select api.referrals_link_referrers();
select pg_temp.as_owner();
select pg_temp.check_true(pg_temp.mlast('linked') = 0, '76.7 linking again has nothing left to link');
select pg_temp.check_true(
  (select count(*) from public.audit_log where entity_type = 'referral' and summary like 'Linked % referrals to referrers%') = (select v from t_vars where k = 'm_audit2') + 1,
  '76.8 a run that links nothing writes no audit entry');

-- A referrer added later picks up the typed names that fit it.
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a8');
select api.master_load_referrers(jsonb_build_array(jsonb_build_object('id', 'R9100006', 'firstName', 'Nobody', 'lastName', 'Zzmast', 'active', true)));
insert into t_mres (res) select api.referrals_link_referrers();
select pg_temp.as_owner();
select pg_temp.check_true(
  (select referrer_id from public.referrals where patient_first_name = 'L7' and patient_last_name = 'Zzmaster') = 'R9100006'
  and pg_temp.mlast('linked') >= 1,
  '76.9 a referrer loaded later picks up the typed names that fit it');

-- ---------------------------------------------------------------------------
-- 77. Other sources and patient referrers share the referrer list (migration 0019)
-- ---------------------------------------------------------------------------
select pg_temp.as_anon();
select pg_temp.expect_error($$select api.master_load_sources('[]')$$, '42501', '77.1 anon cannot load sources');
select pg_temp.as_owner();
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a9');
select pg_temp.expect_error($$select api.master_load_sources('[]')$$, '42501', '77.2 an agent cannot load sources');
select pg_temp.as_owner();
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a8');
select pg_temp.expect_error($$select api.master_load_sources('{}')$$, '22023', '77.3 sources must be a list');
select pg_temp.expect_error($$select api.master_load_sources((select jsonb_agg(jsonb_build_object('edgeName', 'x' || g)) from generate_series(1, 501) g))$$,
  '22023', '77.4 more than 500 rows in one call is refused');

insert into t_mres (res) select api.master_load_sources(jsonb_build_array(
  jsonb_build_object('edgeName', 'Zzsrc Family (Other)', 'kind', 'source', 'lastName', 'Zzsrc Family', 'fyReferrals', 4, 'totalReferrals', 40, 'totalStarted', 30),
  jsonb_build_object('edgeName', 'ZZSRC FAMILY (other)', 'kind', 'source', 'lastName', 'Zzsrc Family'),
  jsonb_build_object('edgeName', 'Zzsrc Dentist (Other)', 'kind', 'source', 'lastName', 'Zzsrc Dentist', 'segment', 'Unnamed professional'),
  jsonb_build_object('edgeName', 'Zzpat Person (Patient)', 'kind', 'patient', 'firstName', 'Zzpat', 'lastName', 'Person', 'segment', 'Active',
    'totalReferrals', 2, 'lastReferralAt', '2026-05-06', 'primaryClinicId', pg_temp.mid('m_clinic')),
  jsonb_build_object('edgeName', 'Zzamb Name (Other)', 'kind', 'source', 'lastName', 'Zzamb Name'),
  jsonb_build_object('edgeName', 'Zzamb Name (Patient)', 'kind', 'patient', 'firstName', 'Zzamb', 'lastName', 'Name'),
  jsonb_build_object('edgeName', 'Bad kind', 'kind', 'doctor', 'lastName', 'X'),
  jsonb_build_object('edgeName', '', 'kind', 'source', 'lastName', 'No name'),
  jsonb_build_object('edgeName', 'No last name', 'kind', 'source', 'lastName', '')));
select pg_temp.as_owner();
select pg_temp.check_true(pg_temp.mlast('received') = 9 and pg_temp.mlast('added') = 5 and pg_temp.mlast('updated') = 0,
  '77.5 five added: a repeat in the call, a bad kind, no name and no last name are not');
select pg_temp.check_true(
  exists (select 1 from public.referrers where edge_name = 'Zzsrc Family (Other)' and type = 'Other source' and first_name = ''
          and last_name = 'Zzsrc Family' and fy_referrals = 4 and total_referrals = 40 and total_started = 30 and substr(id, 2)::bigint >= 900001 and active)
  and exists (select 1 from public.referrers where edge_name = 'Zzpat Person (Patient)' and type = 'Patient referrer' and first_name = 'Zzpat'
          and last_name = 'Person' and segment = 'Active' and last_referral_on = date '2026-05-06' and primary_clinic_id::text = pg_temp.mid('m_clinic')
          and substr(id, 2)::bigint >= 900001),
  '77.6 an Other source and a Patient referrer are referrers with their own type, name and an id in the R900001 range');
select pg_temp.check_true(
  (select segment from public.referrers where edge_name = 'Zzsrc Dentist (Other)') = 'Unnamed professional'
  and (select count(*) from public.referrers where lower(edge_name) like 'zzsrc family%') = 1,
  '77.7 the segment is kept and a name repeated with different case is one row');

select pg_temp.as_user('00000000-0000-0000-0000-0000000000a8');
insert into t_mres (res) select api.master_load_sources(jsonb_build_array(
  jsonb_build_object('edgeName', 'zzsrc family (OTHER)', 'kind', 'source', 'lastName', 'Changed', 'fyReferrals', 9, 'totalReferrals', 50, 'totalStarted', 31)));
select pg_temp.as_owner();
select pg_temp.check_true(pg_temp.mlast('added') = 0 and pg_temp.mlast('updated') = 1, '77.8 a reload updates the source, it does not add one');
select pg_temp.check_true(
  exists (select 1 from public.referrers where lower(edge_name) = 'zzsrc family (other)' and fy_referrals = 9 and total_referrals = 50
          and total_started = 31 and last_name = 'Zzsrc Family')
  and (select count(*) from public.referrers where lower(edge_name) like 'zzsrc family%') = 1,
  '77.9 a reload brings the counts up to date and keeps the name');

-- A referrer added by hand does not take a number from the sources range.
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a8');
insert into t_ids select 'm_hand', api.referrer_create(jsonb_build_object('firstName', 'Zzhand', 'lastName', 'Added', 'type', 'GP', 'segment', 'Core')) ->> 'id';
select pg_temp.as_owner();
select pg_temp.check_true(substr(pg_temp.mid('m_hand'), 2)::bigint < 900000, '77.10 a referrer added by hand gets an ordinary number, not one from the sources range');

-- History by Edge name: the Referrer ID wins when both are sent, an unknown name is skipped.
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a8');
insert into t_mres (res) select api.master_load_history(jsonb_build_array(
  jsonb_build_object('referrerEdgeName', 'Zzsrc Family (Other)', 'receivedOn', '2026-02-02', 'edgePatientRef', 'EDGE-S1', 'booked', true),
  jsonb_build_object('referrerEdgeName', 'zzsrc family (other)', 'receivedOn', '2026-02-02', 'edgePatientRef', 'EDGE-S1'),
  jsonb_build_object('referrerEdgeName', 'Zzpat Person (Patient)', 'receivedOn', '2026-02-03', 'edgePatientRef', 'EDGE-P1'),
  jsonb_build_object('referrerEdgeName', 'Zzunknown (Other)', 'receivedOn', '2026-02-03', 'edgePatientRef', 'EDGE-X'),
  jsonb_build_object('referrerId', 'R9100001', 'referrerEdgeName', 'Zzsrc Family (Other)', 'receivedOn', '2026-02-04', 'edgePatientRef', 'EDGE-ID')));
select pg_temp.as_owner();
select pg_temp.check_true(pg_temp.mlast('received') = 5 and pg_temp.mlast('added') = 3 and pg_temp.mlast('skipped') = 2,
  '77.11 three history rows added, the repeat and the unknown name are skipped');
select pg_temp.check_true(
  (select count(*) from public.referrer_history h join public.referrers r on r.id = h.referrer_id where r.edge_name = 'Zzsrc Family (Other)') = 1
  and (select count(*) from public.referrer_history h join public.referrers r on r.id = h.referrer_id where r.edge_name = 'Zzpat Person (Patient)') = 1
  and exists (select 1 from public.referrer_history where referrer_id = 'R9100001' and edge_patient_ref = 'EDGE-ID'),
  '77.12 history attaches to the source, to the patient referrer, and by Referrer ID when one is given');

-- Linking: a typed name that is exactly a source or a patient referrer links, a name that fits two does not.
select public.insert_referral(public.referral_clean_input(pg_temp.mcand('S1', 'Zzsource', '0400000311', '{"referrerText":{"name":"ZZSRC FAMILY"}}')), 'contacting', 1, null, null, null, null);
select public.insert_referral(public.referral_clean_input(pg_temp.mcand('S2', 'Zzsource', '0400000312', '{"referrerText":{"name":"Zzpat Person"}}')), 'contacting', 1, null, null, null, null);
select public.insert_referral(public.referral_clean_input(pg_temp.mcand('S3', 'Zzsource', '0400000313', '{"referrerText":{"name":"Person, Zzpat"}}')), 'contacting', 1, null, null, null, null);
select public.insert_referral(public.referral_clean_input(pg_temp.mcand('S4', 'Zzsource', '0400000314', '{"referrerText":{"name":"Zzsrc Dentist"}}')), 'contacting', 1, null, null, null, null);
select public.insert_referral(public.referral_clean_input(pg_temp.mcand('S5', 'Zzsource', '0400000315', '{"referrerText":{"name":"Zzamb Name"}}')), 'contacting', 1, null, null, null, null);
select public.insert_referral(public.referral_clean_input(pg_temp.mcand('S6', 'Zzsource', '0400000316', '{"referrerText":{"name":"Zzsrc Nothing"}}')), 'contacting', 1, null, null, null, null);
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a8');
insert into t_mres (res) select api.referrals_link_referrers();
select pg_temp.as_owner();
select pg_temp.check_true(
  (select r.referrer_id from public.referrals r where patient_first_name = 'S1' and patient_last_name = 'Zzsource')
    = (select id from public.referrers where edge_name = 'Zzsrc Family (Other)')
  and (select r.referrer_id from public.referrals r where patient_first_name = 'S2' and patient_last_name = 'Zzsource')
    = (select id from public.referrers where edge_name = 'Zzpat Person (Patient)')
  and (select r.referrer_id from public.referrals r where patient_first_name = 'S3' and patient_last_name = 'Zzsource')
    = (select id from public.referrers where edge_name = 'Zzpat Person (Patient)')
  and (select r.referrer_id from public.referrals r where patient_first_name = 'S4' and patient_last_name = 'Zzsource')
    = (select id from public.referrers where edge_name = 'Zzsrc Dentist (Other)'),
  '77.13 a typed name that is exactly a source or a patient referrer links, in either order for a patient');
select pg_temp.check_true(
  (select count(*) from public.referrals where patient_last_name = 'Zzsource' and referrer_id is null and referrer_text is not null) = 2
  and pg_temp.mlast('ambiguous') >= 1,
  '77.14 a name that fits two referrers and an unknown name stay typed');
