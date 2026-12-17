-- phase3e_import.test.sql
-- The tracker import on the server (migration 0015). Self contained, rolled back, safe on a populated database.
-- Fixture ids end in 9b, 9c and fa. Fixture patients carry the surname "Zzimp". Role grants start from the defaults.
-- Note: every statement in this run shares one transaction, so now() never moves. Rollback "touched since" is tested
-- by moving the import rows' applied time back instead of waiting.

create temp table if not exists t_ids (k text primary key, v text);
grant all on t_ids to public;

-- ---------------------------------------------------------------------------
-- Setup (as the table owner)
-- ---------------------------------------------------------------------------
do $$
begin
  if not (select bootstrap_completed from public.app_settings where id = 'default') then
    insert into auth.users (id, email, raw_user_meta_data)
    values ('00000000-0000-0000-0000-0000000000fa', 'founder10@fixture.test', '{"full_name":"Fixture Founder Ten"}');
  end if;
end $$;

insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-00000000009b', 'zzimp.admin@ethosorthodontics.com.au', '{"full_name":"Zzimp Admin"}'),
  ('00000000-0000-0000-0000-00000000009c', 'zzimp.agent@ethosorthodontics.com.au', '{"full_name":"Zzimp Agent"}');
update public.profiles set role_key = 'admin' where auth_user_id = '00000000-0000-0000-0000-00000000009b';
update public.profiles set role_key = 'agent' where auth_user_id = '00000000-0000-0000-0000-00000000009c';

insert into public.profiles (initials, name) values ('ZZI', 'Zzimp Staff');
insert into t_ids select 'i_staff', id::text from public.staff where initials = 'ZZI';
insert into public.clinics (code, name) values ('ZZC', 'Zzimp Clinic');
insert into t_ids select 'i_clinic', id::text from public.clinics where code = 'ZZC';

create temp table t_chunk (n serial, res jsonb);
grant all on t_chunk to public;
grant all on sequence t_chunk_n_seq to public;

-- Helpers
create function pg_temp.icand(p_first text, p_last text, p_phone text, p_extra jsonb default '{}'::jsonb) returns jsonb language sql as $$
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
grant execute on function pg_temp.icand(text, text, text, jsonb) to public;

create function pg_temp.irow(p_sheet text, p_num integer, p_hash text, p_cand jsonb, p_step integer default 0,
                             p_contacts jsonb default null, p_closed text default null, p_msg text default null) returns jsonb language sql as $$
  select jsonb_strip_nulls(jsonb_build_object(
    'sheet', p_sheet, 'rowNumber', p_num, 'rowHash', p_hash, 'dedupeKey', 'ignored', 'candidate', p_cand,
    'message', p_msg, 'currentStep', p_step, 'contacts', p_contacts, 'closedAt', p_closed))
$$;
grant execute on function pg_temp.irow(text, integer, text, jsonb, integer, jsonb, text, text) to public;

create function pg_temp.iid(p_key text) returns uuid language sql stable as $$ select v::uuid from t_ids where k = p_key $$;
grant execute on function pg_temp.iid(text) to public;

create function pg_temp.icall(p_step integer, p_outcome text, p_at text, p_staff boolean default false) returns jsonb language sql stable as $$
  select jsonb_build_object('step', p_step, 'channel', case when p_step = 0 then 'sms' else 'call' end, 'outcome', p_outcome, 'at', p_at,
    'staffId', case when p_staff then (select v from t_ids where k = 'i_staff') end, 'notes', null)
$$;
grant execute on function pg_temp.icall(integer, text, text, boolean) to public;

-- Patients already in the app: an open one, one with a date of birth, a closed one.
select public.insert_referral(public.referral_clean_input(pg_temp.icand('Existing', 'Zzimp', '0400000201', '{"receivedAt":"2026-05-01T00:00:00+10:00"}')), 'contacting', 1, null, null, null, null);
select public.insert_referral(public.referral_clean_input(pg_temp.icand('Dobbed', 'Zzimp', '0400000202', '{"dob":"2012-05-06"}')), 'contacting', 0, null, null, null, null);
select public.insert_referral(public.referral_clean_input(pg_temp.icand('Closed', 'Zzimp', '0400000203')), 'declined', 4, null, null, 'declined', 'fixture');

insert into t_vars (k, v) values ('i_audit_contacts', (select count(*) from public.audit_log where action = 'contact_logged'));
insert into t_vars (k, v) values ('i_sms', (select count(*) from public.sms_messages));
insert into t_vars (k, v) values ('i_notices', (select count(*) from public.referrer_notifications));

-- ---------------------------------------------------------------------------
-- 60. Who may use the importer
-- ---------------------------------------------------------------------------
select pg_temp.as_anon();
select pg_temp.expect_error($$select api.import_stage_begin('x.xlsx')$$, '42501', '60.1 anon cannot start an import');
select pg_temp.expect_error($$select api.import_batches_list()$$, '42501', '60.2 anon cannot list imports');
select pg_temp.as_owner();

select pg_temp.as_user('00000000-0000-0000-0000-00000000009c');
select pg_temp.expect_error($$select api.import_stage_begin('x.xlsx')$$, '42501', '60.3 an agent cannot start an import');
select pg_temp.expect_error($$select api.import_stage_rows('00000000-0000-0000-0000-000000000001', '[]')$$, '42501', '60.4 an agent cannot stage rows');
select pg_temp.expect_error($$select api.import_stage_finish('00000000-0000-0000-0000-000000000001')$$, '42501', '60.5 an agent cannot finish a preview');
select pg_temp.expect_error($$select api.import_commit_chunk('00000000-0000-0000-0000-000000000001')$$, '42501', '60.6 an agent cannot commit');
select pg_temp.expect_error($$select api.import_rollback_chunk('00000000-0000-0000-0000-000000000001')$$, '42501', '60.7 an agent cannot roll back');
select pg_temp.expect_error($$select api.import_batches_list()$$, '42501', '60.8 an agent cannot list imports');
select pg_temp.expect_error($$select api.import_rows_page('{"batchId":"00000000-0000-0000-0000-000000000001"}')$$, '42501', '60.9 an agent cannot read import rows');
select pg_temp.as_owner();

select pg_temp.check_true(
  (select requires from public.permissions where key = 'referral.view') = array['lookups.view']
  and (select requires from public.permissions where key = 'referrer.view') = array['lookups.view'],
  '60.10 opening referrals or referrers needs the reference data');

-- ---------------------------------------------------------------------------
-- 61. Staging a file (11 rows, in two calls)
-- ---------------------------------------------------------------------------
select pg_temp.as_user('00000000-0000-0000-0000-00000000009b');
insert into t_ids select 'i_b1', api.import_stage_begin('tracker.xlsx') ->> 'id';
select pg_temp.check_true(
  (select api.import_stage_begin('second.xlsx') ->> 'status') = 'staged'
  and (select (api.import_stage_begin('third.xlsx') ->> 'applying')::boolean) = false,
  '61.1 starting an import returns a staged batch that is not applying');

select pg_temp.expect_error($$select api.import_stage_rows('00000000-0000-0000-0000-0000000000ee', '[]')$$, 'P0002', '61.2 an unknown batch is refused');
select pg_temp.expect_error($$select api.import_stage_rows(pg_temp.iid('i_b1'), '{}')$$, '22023', '61.3 rows must be a list');
select pg_temp.expect_error($$select api.import_stage_rows(pg_temp.iid('i_b1'), '[{"sheet":"S1","rowNumber":1}]')$$, '22023', '61.4 a row without a hash is refused');
select pg_temp.expect_error($$select api.import_stage_rows(pg_temp.iid('i_b1'), (select jsonb_agg(jsonb_build_object('sheet', 'S', 'rowNumber', g, 'rowHash', 'x' || g)) from generate_series(1, 501) g))$$,
  '22023', '61.5 more than 500 rows in one call is refused');

select api.import_stage_rows(pg_temp.iid('i_b1'), jsonb_build_array(
  pg_temp.irow('S1', 2, 'h1', pg_temp.icand('Alpha', 'Zzimp', '0400000101', '{"status":"contacting"}'), 1,
    jsonb_build_array(pg_temp.icall(0, 'coax_sent', '2026-03-02T09:00:00+10:00'), pg_temp.icall(1, 'lm_coax_sent', '2026-03-03T09:00:00+10:00', true))),
  pg_temp.irow('S2', 2, 'h2', pg_temp.icand('Alpha', 'Zzimp', '0400000101', '{"status":"booked"}'), 4,
    jsonb_build_array(pg_temp.icall(0, 'coax_sent', '2026-03-02T09:00:00+10:00'), pg_temp.icall(2, 'called_booked', '2026-04-10T09:00:00+10:00')), '2026-04-10T00:00:00+10:00'),
  pg_temp.irow('S1', 3, 'h3', pg_temp.icand('Existing', 'Zzimp', '0400000201', '{"status":"booked"}'), 4,
    jsonb_build_array(pg_temp.icall(1, 'called_booked', '2026-04-01T09:00:00+10:00')), '2026-04-01T00:00:00+10:00'),
  pg_temp.irow('S1', 4, 'h4', pg_temp.icand('Dobbed', 'Zzimp', '0400000202', '{"dob":"2012-05-06"}'), 1),
  pg_temp.irow('S1', 5, 'h5', pg_temp.icand('Dobbed', 'Zzimp', '0400000202', '{"dob":"2011-01-01"}'), 1),
  pg_temp.irow('S1', 6, 'h6', pg_temp.icand('Dobbed', 'Zzimp', '0400000202', '{"phone":"0400000202","comments":"from the tracker"}'), 0)));
select api.import_stage_rows(pg_temp.iid('i_b1'), jsonb_build_array(
  pg_temp.irow('S1', 7, 'h7', pg_temp.icand('Closed', 'Zzimp', '0400000203', '{"status":"contacting"}'), 1),
  pg_temp.irow('S1', 8, 'h8', null, null, null, null, 'Unreadable row'),
  pg_temp.irow('S1', 9, 'h9', pg_temp.icand('Future', 'Zzimp', '0400000109', '{"dob":"2999-01-01"}'), 0),
  pg_temp.irow('S1', 10, 'h10', pg_temp.icand('Badclinic', 'Zzimp', '0400000110', '{"preferredClinicId":"00000000-0000-0000-0000-00000000ffff"}'), 0),
  pg_temp.irow('S1', 11, 'h11', pg_temp.icand('Beta', 'Zzimp', '0400000102', '{"status":"to_call_us"}'), 2)));

-- Sending a call again stores nothing twice.
select pg_temp.check_true(
  (api.import_stage_rows(pg_temp.iid('i_b1'), jsonb_build_array(pg_temp.irow('S1', 11, 'h11', pg_temp.icand('Beta', 'Zzimp', '0400000102'), 2))) ->> 'stored')::int = 0,
  '61.6 staging a row again stores nothing twice');

select pg_temp.check_true(
  (select count(*) from public.import_rows where batch_id = pg_temp.iid('i_b1')) = 11
  and (select result from public.import_rows where batch_id = pg_temp.iid('i_b1') and row_hash = 'h1') = 'new'
  and (select result from public.import_rows where batch_id = pg_temp.iid('i_b1') and row_hash = 'h2') = 'updated'
  and (select message from public.import_rows where batch_id = pg_temp.iid('i_b1') and row_hash = 'h2') like 'Copied into a later month%',
  '61.7 a patient copied into a later month is an update with a note');
select pg_temp.check_true(
  (select result from public.import_rows where batch_id = pg_temp.iid('i_b1') and row_hash = 'h3') = 'updated'
  and (select referral_id from public.import_rows where batch_id = pg_temp.iid('i_b1') and row_hash = 'h3') is not null,
  '61.8 a patient already in the app is an update that points at their referral');
select pg_temp.check_true(
  (select result from public.import_rows where batch_id = pg_temp.iid('i_b1') and row_hash = 'h4') = 'updated'
  and (select result from public.import_rows where batch_id = pg_temp.iid('i_b1') and row_hash = 'h6') = 'updated'
  and (select result from public.import_rows where batch_id = pg_temp.iid('i_b1') and row_hash = 'h5') = 'conflict'
  and (select message from public.import_rows where batch_id = pg_temp.iid('i_b1') and row_hash = 'h5') like '%different date of birth%',
  '61.9 same date of birth or none matches, a different known date of birth is a conflict');
select pg_temp.check_true(
  (select result from public.import_rows where batch_id = pg_temp.iid('i_b1') and row_hash = 'h8') = 'error'
  and (select message from public.import_rows where batch_id = pg_temp.iid('i_b1') and row_hash = 'h8') = 'Unreadable row'
  and (select message from public.import_rows where batch_id = pg_temp.iid('i_b1') and row_hash = 'h9') = 'The date of birth cannot be in the future.'
  and (select message from public.import_rows where batch_id = pg_temp.iid('i_b1') and row_hash = 'h10') = 'Choose a clinic from the list.',
  '61.10 unreadable rows and rows the app would refuse are errors with the app''s own words');

select pg_temp.check_true(
  (api.import_stage_finish(pg_temp.iid('i_b1')) -> 'counts') = '{"new":2,"unchanged":0,"updated":5,"conflict":1,"error":3}'::jsonb,
  '61.11 the preview counts match what commit will do');
select pg_temp.check_true(
  (select count(*) from public.audit_log where action = 'import_staged' and summary = 'Import staged: tracker.xlsx, 11 rows') = 1,
  '61.12 staging is audited once, in plain words');
select pg_temp.check_true(
  not exists (select 1 from jsonb_array_elements(api.import_batches_list()) b where b ->> 'fileName' in ('tracker.xlsx', 'second.xlsx', 'third.xlsx')),
  '61.13 previews that are not committed stay out of the history');
select pg_temp.as_owner();

select pg_temp.check_true((select count(*) from public.referrals where patient_last_name = 'Zzimp') = 3, '61.14 nothing is written to referrals until commit');

-- ---------------------------------------------------------------------------
-- 62. Reading the rows (the review screen)
-- ---------------------------------------------------------------------------
select pg_temp.as_user('00000000-0000-0000-0000-00000000009b');
select pg_temp.check_true(
  (api.import_rows_page(jsonb_build_object('batchId', pg_temp.iid('i_b1'))) ->> 'total')::int = 11
  and (api.import_rows_page(jsonb_build_object('batchId', pg_temp.iid('i_b1'), 'result', 'error')) ->> 'total')::int = 3
  and (api.import_rows_page(jsonb_build_object('batchId', pg_temp.iid('i_b1'), 'needsReview', true)) ->> 'total')::int = 2
  and (api.import_rows_page(jsonb_build_object('batchId', pg_temp.iid('i_b1'), 'needsReview', false)) ->> 'total')::int = 9,
  '62.1 rows can be filtered by result and by needs review');
select pg_temp.check_true(
  (api.import_rows_page(jsonb_build_object('batchId', pg_temp.iid('i_b1'), 'search', 'alpha zzimp')) ->> 'total')::int = 2
  and (api.import_rows_page(jsonb_build_object('batchId', pg_temp.iid('i_b1'), 'search', '%')) ->> 'total')::int = 0,
  '62.2 search finds a patient and treats a typed percent sign literally');
select pg_temp.check_true(
  (api.import_rows_page(jsonb_build_object('batchId', pg_temp.iid('i_b1'), 'sort', 'rowNumber', 'desc', true)) -> 'items' -> 0 ->> 'rowNumber')::int = 11
  and (api.import_rows_page(jsonb_build_object('batchId', pg_temp.iid('i_b1'), 'limit', 3, 'offset', 9)) -> 'items') is not null
  and jsonb_array_length(api.import_rows_page(jsonb_build_object('batchId', pg_temp.iid('i_b1'), 'limit', 3, 'offset', 9)) -> 'items') = 2
  and (api.import_rows_page(jsonb_build_object('batchId', pg_temp.iid('i_b1'), 'limit', 99999)) ->> 'limit')::int = 1000,
  '62.3 sort, paging and the 1,000 row cap are done by the server');
select pg_temp.expect_error($$select api.import_rows_page(jsonb_build_object('batchId', pg_temp.iid('i_b1'), 'sort', 'x; drop table staff'))$$, '22023', '62.4 an unknown sort field is refused');
select pg_temp.expect_error($$select api.import_rows_page('{}')$$, 'P0002', '62.5 a missing batch is refused');
select pg_temp.check_true(
  (select count(*) from jsonb_array_elements(api.import_rows_page(jsonb_build_object('batchId', pg_temp.iid('i_b1'), 'limit', 1000)) -> 'items') i
   where jsonb_typeof(i -> 'candidate') = 'null' and not (i ? 'currentStep') and not (i ? 'contacts')) = 1,
  '62.6 an unreadable row has a null candidate and no step key (what the app''s schema expects)');
select pg_temp.as_owner();

-- ---------------------------------------------------------------------------
-- 63. Committing in chunks
-- ---------------------------------------------------------------------------
select pg_temp.as_user('00000000-0000-0000-0000-00000000009b');
insert into t_chunk (res) select api.import_commit_chunk(pg_temp.iid('i_b1'), 3);
select pg_temp.check_true(
  (select (res ->> 'done')::boolean = false and (res ->> 'applied')::int = 3 and (res ->> 'remaining')::int = 4
          and (res -> 'batch' ->> 'applying')::boolean from t_chunk where n = 1),
  '63.1 a first chunk applies 3 rows, reports 4 left and marks the batch as applying');
select pg_temp.check_true(
  exists (select 1 from jsonb_array_elements(api.import_batches_list()) b where b ->> 'fileName' = 'tracker.xlsx' and (b ->> 'applying')::boolean),
  '63.2 a part applied batch shows in the history so it can be finished or rolled back');
insert into t_chunk (res) select api.import_commit_chunk(pg_temp.iid('i_b1'), 100);
select pg_temp.check_true(
  (select (res ->> 'done')::boolean and (res ->> 'remaining')::int = 0 and (res -> 'batch' ->> 'status') = 'committed'
          and (res -> 'batch' -> 'counts') = '{"new":2,"unchanged":0,"updated":5,"conflict":1,"error":3}'::jsonb
          and not (res -> 'batch' ->> 'applying')::boolean
   from t_chunk where n = 2),
  '63.3 the last chunk commits the batch and the counts are what was written');
insert into t_chunk (res) select api.import_commit_chunk(pg_temp.iid('i_b1'));
select pg_temp.check_true(
  (select (res ->> 'done')::boolean and (res ->> 'applied')::int = 0 from t_chunk where n = 3),
  '63.4 committing again does nothing');
select pg_temp.as_owner();

select pg_temp.check_true((select count(*) from public.referrals where patient_last_name = 'Zzimp') = 5, '63.5 two referrals were created (Alpha and Beta), the rest were merged');
select pg_temp.check_true(
  (select count(*) from public.referrals where patient_first_name = 'Alpha' and patient_last_name = 'Zzimp') = 1
  and (select status from public.referrals where patient_first_name = 'Alpha' and patient_last_name = 'Zzimp') = 'booked'
  and (select closed_reason from public.referrals where patient_first_name = 'Alpha' and patient_last_name = 'Zzimp') = 'booked'
  and (select closed_at from public.referrals where patient_first_name = 'Alpha' and patient_last_name = 'Zzimp') = '2026-04-10T00:00:00+10:00'::timestamptz
  and (select booked_at from public.referrals where patient_first_name = 'Alpha' and patient_last_name = 'Zzimp') = '2026-04-10T00:00:00+10:00'::timestamptz
  and (select current_step from public.referrals where patient_first_name = 'Alpha' and patient_last_name = 'Zzimp') = 4
  and (select next_action_at from public.referrals where patient_first_name = 'Alpha' and patient_last_name = 'Zzimp') is null,
  '63.6 a patient in two months is one referral, closed on the date the file gives');
select pg_temp.check_true(
  (select count(*) from public.contact_attempts c join public.referrals r on r.id = c.referral_id
   where r.patient_first_name = 'Alpha' and r.patient_last_name = 'Zzimp') = 3
  and (select count(*) from public.contact_attempts c join public.referrals r on r.id = c.referral_id
       where r.patient_first_name = 'Alpha' and r.patient_last_name = 'Zzimp' and c.staff_id = pg_temp.iid('i_staff')) = 1,
  '63.7 contact attempts are kept once each and linked to the staff member');
select pg_temp.check_true(
  (select status from public.referrals where patient_first_name = 'Existing' and patient_last_name = 'Zzimp') = 'booked'
  and (select closed_at from public.referrals where patient_first_name = 'Existing' and patient_last_name = 'Zzimp') = '2026-04-01T00:00:00+10:00'::timestamptz
  and (select received_at from public.referrals where patient_first_name = 'Existing' and patient_last_name = 'Zzimp') = '2026-03-02T00:00:00+10:00'::timestamptz
  and (select current_step from public.referrals where patient_first_name = 'Existing' and patient_last_name = 'Zzimp') = 4,
  '63.8 an open referral the file says is booked is closed, and the earliest received date is kept');
select pg_temp.check_true(
  (select status from public.referrals where patient_first_name = 'Closed' and patient_last_name = 'Zzimp') = 'declined'
  and (select closed_reason from public.referrals where patient_first_name = 'Closed' and patient_last_name = 'Zzimp') = 'declined',
  '63.9 a closed referral is never reopened by a file');
select pg_temp.check_true(
  (select comments from public.referrals where patient_first_name = 'Dobbed' and patient_last_name = 'Zzimp') = 'from the tracker'
  and (select dob from public.referrals where patient_first_name = 'Dobbed' and patient_last_name = 'Zzimp') = '2012-05-06'
  and (select status from public.referrals where patient_first_name = 'Dobbed' and patient_last_name = 'Zzimp') = 'contacting',
  '63.10 a merge fills blanks, keeps the date of birth and leaves an open referral open');
select pg_temp.check_true(
  (select status from public.referrals where patient_first_name = 'Beta' and patient_last_name = 'Zzimp') = 'to_call_us'
  and (select current_step from public.referrals where patient_first_name = 'Beta' and patient_last_name = 'Zzimp') = 2
  and (select next_action_at from public.referrals where patient_first_name = 'Beta' and patient_last_name = 'Zzimp') is not null
  and (select count(*) from public.referrals where patient_last_name = 'Zzimp' and patient_first_name in ('Future', 'Badclinic')) = 0,
  '63.11 an open referral keeps its step and a due time, and rows the app refuses were not written');
select pg_temp.check_true(
  (select count(*) from public.audit_log where action = 'contact_logged') = (select v from t_vars where k = 'i_audit_contacts')
  and (select count(*) from public.sms_messages) = (select v from t_vars where k = 'i_sms')
  and (select count(*) from public.referrer_notifications) = (select v from t_vars where k = 'i_notices'),
  '63.12 an import audits no contacts and queues no text and no notice');
select pg_temp.check_true(
  (select count(*) from public.audit_log where action = 'import_committed' and summary = 'Import committed: tracker.xlsx, 2 new, 5 updated') = 1,
  '63.13 one audit entry for the whole batch');
select pg_temp.as_user('00000000-0000-0000-0000-00000000009b');
select pg_temp.expect_error($$select api.import_stage_rows(pg_temp.iid('i_b1'), '[]')$$, '55000', '63.14 rows cannot be added to a committed import');
select pg_temp.as_owner();

-- ---------------------------------------------------------------------------
-- 64. The same file again, then a changed row
-- ---------------------------------------------------------------------------
select pg_temp.as_user('00000000-0000-0000-0000-00000000009b');
insert into t_ids select 'i_b2', api.import_stage_begin('tracker again.xlsx') ->> 'id';
select api.import_stage_rows(pg_temp.iid('i_b2'), (select jsonb_agg(jsonb_build_object(
  'sheet', r.sheet, 'rowNumber', r.row_number, 'rowHash', r.row_hash, 'candidate', r.candidate,
  'currentStep', r.current_step, 'contacts', r.contacts, 'message', null) order by r.seq)
  from public.import_rows r where r.batch_id = pg_temp.iid('i_b1') and r.candidate is not null));
select pg_temp.check_true(
  (api.import_stage_finish(pg_temp.iid('i_b2')) -> 'counts') = '{"new":0,"unchanged":7,"updated":0,"conflict":1,"error":2}'::jsonb,
  '64.1 the same file again changes nothing: seven rows unchanged, nothing new');

insert into t_ids select 'i_b3', api.import_stage_begin('changed.xlsx') ->> 'id';
select api.import_stage_rows(pg_temp.iid('i_b3'), jsonb_build_array(
  pg_temp.irow('S1', 2, 'h1-changed', pg_temp.icand('Alpha', 'Zzimp', '0400000101', '{"dob":"2010-01-01","comments":"edited in the tracker"}'), 1)));
select pg_temp.check_true(
  (api.import_stage_finish(pg_temp.iid('i_b3')) -> 'counts') = '{"new":0,"unchanged":0,"updated":1,"conflict":0,"error":0}'::jsonb,
  '64.2 a changed row for a patient who has a record is an update, not a new referral');
select api.import_commit_chunk(pg_temp.iid('i_b3'));
select pg_temp.as_owner();
select pg_temp.check_true(
  (select count(*) from public.referrals where patient_first_name = 'Alpha' and patient_last_name = 'Zzimp') = 1
  and (select comments from public.referrals where patient_first_name = 'Alpha' and patient_last_name = 'Zzimp') = 'edited in the tracker',
  '64.3 committing it merges into the one referral');

-- ---------------------------------------------------------------------------
-- 65. A row that stops being importable after the preview does not stop the rest
-- ---------------------------------------------------------------------------
select pg_temp.as_user('00000000-0000-0000-0000-00000000009b');
insert into t_ids select 'i_b4', api.import_stage_begin('resilient.xlsx') ->> 'id';
select api.import_stage_rows(pg_temp.iid('i_b4'), jsonb_build_array(
  pg_temp.irow('S1', 2, 'g1', pg_temp.icand('Gamma', 'Zzimp', '0400000103'), 0),
  pg_temp.irow('S1', 3, 'g2', pg_temp.icand('Delta', 'Zzimp', '0400000104', jsonb_build_object('preferredClinicId', (select v from t_ids where k = 'i_clinic'))), 0)));
select pg_temp.check_true(
  (api.import_stage_finish(pg_temp.iid('i_b4')) -> 'counts') = '{"new":2,"unchanged":0,"updated":0,"conflict":0,"error":0}'::jsonb,
  '65.1 both rows are fine at preview');
select pg_temp.as_owner();
delete from public.clinics where code = 'ZZC';
select pg_temp.as_user('00000000-0000-0000-0000-00000000009b');
select pg_temp.check_true(
  (api.import_commit_chunk(pg_temp.iid('i_b4')) -> 'batch' -> 'counts') = '{"new":1,"unchanged":0,"updated":0,"conflict":0,"error":1}'::jsonb,
  '65.2 the bad row becomes an error and the good row is still imported');
select pg_temp.check_true(
  (select message from public.import_rows where batch_id = pg_temp.iid('i_b4') and row_hash = 'g2') = 'Choose a clinic from the list.',
  '65.3 the error says why in the app''s words');
select pg_temp.as_owner();

-- ---------------------------------------------------------------------------
-- 66. A half applied batch can be rolled back
-- ---------------------------------------------------------------------------
select pg_temp.as_user('00000000-0000-0000-0000-00000000009b');
insert into t_ids select 'i_b5', api.import_stage_begin('half.xlsx') ->> 'id';
select api.import_stage_rows(pg_temp.iid('i_b5'), jsonb_build_array(
  pg_temp.irow('S1', 2, 'e1', pg_temp.icand('Eps1', 'Zzimp', '0400000105'), 0),
  pg_temp.irow('S1', 3, 'e2', pg_temp.icand('Eps2', 'Zzimp', '0400000106'), 0),
  pg_temp.irow('S1', 4, 'e3', pg_temp.icand('Eps3', 'Zzimp', '0400000107'), 0)));
select api.import_stage_finish(pg_temp.iid('i_b5'));
select pg_temp.expect_error($$select api.import_rollback_chunk(pg_temp.iid('i_b5'))$$, '55000', '66.1 a preview that was never committed cannot be rolled back');
select pg_temp.check_true((api.import_commit_chunk(pg_temp.iid('i_b5'), 1) ->> 'remaining')::int = 2, '66.2 one row applied, two to go');
select pg_temp.check_true((select count(*) from public.referrals where patient_last_name = 'Zzimp' and patient_first_name like 'Eps%') = 1, '66.3 one referral exists');
select pg_temp.check_true((api.import_rollback_chunk(pg_temp.iid('i_b5')) -> 'batch' ->> 'status') = 'rolled_back', '66.4 a part applied batch can be rolled back');
select pg_temp.check_true((select count(*) from public.referrals where patient_last_name = 'Zzimp' and patient_first_name like 'Eps%') = 0, '66.5 and it removes what it wrote');
select pg_temp.as_owner();

-- ---------------------------------------------------------------------------
-- 67. Rolling back a committed batch
-- ---------------------------------------------------------------------------
-- Pretend the first import finished an hour ago: Beta has not been touched since, Alpha was edited by the later import.
update public.import_rows set applied_at = now() - interval '1 hour' where batch_id = pg_temp.iid('i_b1') and applied_at is not null;
alter table public.referrals disable trigger referrals_updated_at;
update public.referrals set updated_at = now() - interval '61 minutes' where patient_last_name = 'Zzimp' and patient_first_name = 'Beta';
alter table public.referrals enable trigger referrals_updated_at;

select pg_temp.as_user('00000000-0000-0000-0000-00000000009b');
insert into t_chunk (res) select api.import_rollback_chunk(pg_temp.iid('i_b1'), 1);
select pg_temp.check_true((select (res ->> 'done')::boolean = false and (res ->> 'remaining')::int = 1 from t_chunk where n = 4), '67.1 rollback works in chunks');
insert into t_chunk (res) select api.import_rollback_chunk(pg_temp.iid('i_b1'), 1);
select pg_temp.check_true(
  (select (res ->> 'done')::boolean and (res -> 'batch' ->> 'status') = 'rolled_back' and (res -> 'batch' ->> 'kept')::int = 1 from t_chunk where n = 5),
  '67.2 the batch is rolled back and reports how many referrals were kept');
select pg_temp.as_owner();
select pg_temp.check_true(
  (select count(*) from public.referrals where patient_first_name = 'Beta' and patient_last_name = 'Zzimp') = 0
  and (select count(*) from public.referrals where patient_first_name = 'Alpha' and patient_last_name = 'Zzimp') = 1,
  '67.3 the untouched referral is removed and the one a later import changed is kept');
select pg_temp.check_true(
  (select message from public.import_rows where batch_id = pg_temp.iid('i_b1') and row_hash = 'h1') like 'Kept when the import was rolled back%',
  '67.4 the kept row says so');
select pg_temp.check_true(
  (select status from public.referrals where patient_first_name = 'Existing' and patient_last_name = 'Zzimp') = 'booked',
  '67.5 merged changes are not undone');
select pg_temp.check_true(
  (select count(*) from public.audit_log where action = 'import_rolled_back' and summary = 'Import rolled back: tracker.xlsx, 1 referrals removed, 1 kept') = 1,
  '67.6 the rollback is audited once');
select pg_temp.as_user('00000000-0000-0000-0000-00000000009b');
select pg_temp.expect_error($$select api.import_rollback_chunk(pg_temp.iid('i_b1'))$$, '55000', '67.7 a rolled back import cannot be rolled back again');
select pg_temp.expect_error($$select api.import_commit_chunk(pg_temp.iid('i_b1'))$$, '55000', '67.8 nor committed again');

-- After a rollback the file can be loaded again: its rows are no longer "unchanged".
insert into t_ids select 'i_b6', api.import_stage_begin('tracker after rollback.xlsx') ->> 'id';
select api.import_stage_rows(pg_temp.iid('i_b6'), jsonb_build_array(
  pg_temp.irow('S1', 11, 'h11', pg_temp.icand('Beta', 'Zzimp', '0400000102', '{"status":"to_call_us"}'), 2)));
select pg_temp.check_true(
  (api.import_stage_finish(pg_temp.iid('i_b6')) -> 'counts' ->> 'new')::int = 1,
  '67.9 rows from a rolled back import load again as new');
select pg_temp.as_owner();

-- ---------------------------------------------------------------------------
-- 68. Old unfinished previews are tidied, part applied batches are not
-- ---------------------------------------------------------------------------
insert into public.import_batches (file_name, created_at) values ('zzimp old preview.xlsx', now() - interval '2 days');
insert into public.import_batches (file_name, created_at, commit_started_at) values ('zzimp old half.xlsx', now() - interval '2 days', now() - interval '2 days');
select pg_temp.as_user('00000000-0000-0000-0000-00000000009b');
select api.import_stage_begin('tidy.xlsx');
select pg_temp.as_owner();
select pg_temp.check_true(
  not exists (select 1 from public.import_batches where file_name = 'zzimp old preview.xlsx')
  and exists (select 1 from public.import_batches where file_name = 'zzimp old half.xlsx'),
  '68.1 a day old preview is removed, a part applied batch is kept');
