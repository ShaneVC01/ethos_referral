-- phase3a_queue.test.sql
-- The work queue behind the Today page (migration 0010).
-- Self contained, rolled back, safe on a populated database. Fixture ids end in 91, 92 and f5. Fixture names carry "Zzqueue".
-- The queue clock is fixed at 2030-03-20 11:00 Brisbane so every due date below is deterministic.

create temp table if not exists t_ids (k text primary key, v text);
grant all on t_ids to public;

create function pg_temp.qref(p_first text, p_received text, p_extra jsonb default '{}'::jsonb) returns jsonb language sql as $$
  select jsonb_build_object('source', 'email', 'receivedAt', p_received, 'patientFirstName', p_first, 'patientLastName', 'Zzqueue') || p_extra
$$;
grant execute on function pg_temp.qref(text, text, jsonb) to public;

-- ---------------------------------------------------------------------------
-- Setup (as the table owner)
-- ---------------------------------------------------------------------------
do $$
begin
  if not (select bootstrap_completed from public.app_settings where id = 'default') then
    insert into auth.users (id, email, raw_user_meta_data)
    values ('00000000-0000-0000-0000-0000000000f5', 'founder6@fixture.test', '{"full_name":"Fixture Founder Six"}');
  end if;
end $$;

insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-000000000091', 'zzqueue.agent@ethosorthodontics.com.au', '{"full_name":"Zzqueue Agent"}'),
  ('00000000-0000-0000-0000-000000000092', 'zzqueue.off@ethosorthodontics.com.au', '{"full_name":"Zzqueue Off"}');
update public.profiles set role_key = 'agent' where auth_user_id in ('00000000-0000-0000-0000-000000000091', '00000000-0000-0000-0000-000000000092');
update public.profiles set status = 'deactivated' where auth_user_id = '00000000-0000-0000-0000-000000000092';

-- Earlier test files change the cadence inside this same transaction, so start from the shipped defaults.
update public.cadence_steps set offset_amount = 0, offset_unit = 'day' where step = 0;
update public.cadence_steps set offset_amount = 1, offset_unit = 'day' where step = 1;
update public.cadence_steps set offset_amount = 14, offset_unit = 'day' where step = 2;
update public.cadence_steps set offset_amount = 3, offset_unit = 'month' where step = 3;
update public.app_settings set queue_cutover_date = null where id = 'default';

-- ---------------------------------------------------------------------------
-- 33. Who may read the queue
-- ---------------------------------------------------------------------------
select pg_temp.as_anon();
select pg_temp.expect_error($$select api.queue_page()$$, '42501', '33.1 anon cannot read the queue');
select pg_temp.as_owner();
select pg_temp.as_user('00000000-0000-0000-0000-000000000092');
select pg_temp.expect_error($$select api.queue_page()$$, '42501', '33.2 a deactivated user reads no queue');
select pg_temp.as_owner();

-- ---------------------------------------------------------------------------
-- Fixtures, created the way the app creates them (an agent, through the api)
-- ---------------------------------------------------------------------------
select pg_temp.as_user('00000000-0000-0000-0000-000000000091');

-- Urgent, never contacted, due 10 March (overdue).
insert into t_ids select 'u', api.referral_create(pg_temp.qref('Ula', '2030-03-10T01:00:00Z', '{"flags":{"urgent":true},"urgentReason":"Pain"}')) ->> 'id';
-- A new online referral received today.
insert into t_ids select 'v', api.referral_create(pg_temp.qref('Vic', '2030-03-20T01:00:00Z', '{"source":"ethos_online"}')) ->> 'id';
-- Day 1 call due today (Coax #1 done).
insert into t_ids select 'd1', api.referral_create(pg_temp.qref('Dina', '2030-03-19T01:00:00Z')) ->> 'id';
select api.contact_log(jsonb_build_object('referralId', (select v from t_ids where k = 'd1'), 'step', 0, 'channel', 'sms', 'outcome', 'coax_sent', 'at', '2030-03-19T02:00:00Z'));
-- Day 14 call, overdue since 15 March.
insert into t_ids select 'd2', api.referral_create(pg_temp.qref('Dex', '2030-03-01T01:00:00Z')) ->> 'id';
select api.contact_log(jsonb_build_object('referralId', (select v from t_ids where k = 'd2'), 'step', 0, 'channel', 'sms', 'outcome', 'coax_sent', 'at', '2030-03-01T02:00:00Z'));
select api.contact_log(jsonb_build_object('referralId', (select v from t_ids where k = 'd2'), 'step', 1, 'channel', 'call', 'outcome', 'lm_coax_sent', 'at', '2030-03-02T02:00:00Z'));
-- Upcoming (due 25 March) and far off (due 1 May).
insert into t_ids select 'up', api.referral_create(pg_temp.qref('Una', '2030-03-25T01:00:00Z')) ->> 'id';
insert into t_ids select 'far', api.referral_create(pg_temp.qref('Far', '2030-05-01T01:00:00Z')) ->> 'id';
-- To call us, overdue.
insert into t_ids select 'tc', api.referral_create(pg_temp.qref('Tess', '2030-03-18T01:00:00Z', '{"status":"to_call_us"}')) ->> 'id';
-- Ready to book: the last contact spoke with the patient.
insert into t_ids select 'rd', api.referral_create(pg_temp.qref('Rex', '2030-03-20T01:00:00Z')) ->> 'id';
select api.contact_log(jsonb_build_object('referralId', (select v from t_ids where k = 'rd'), 'step', 0, 'channel', 'call', 'outcome', 'spoke_pt_parent', 'at', '2030-03-20T02:00:00Z'));
-- Closed: its texts must not show on Today.
insert into t_ids select 'cl', api.referral_create(pg_temp.qref('Cleo', '2030-03-10T01:00:00Z')) ->> 'id';
select api.referral_change_status((select v from t_ids where k = 'cl')::uuid, '{"status":"booked","edgePatientId":"E1"}'::jsonb);
-- Imported before the cutover (14 days before the queue clock is 6 March).
insert into t_ids select 'bl', api.referral_create(pg_temp.qref('Bea', '2030-02-01T01:00:00Z')) ->> 'id';
select pg_temp.as_owner();

insert into public.import_batches (file_name) values ('zzqueue.xlsx');
update public.referrals set import_batch_id = (select id from public.import_batches where file_name = 'zzqueue.xlsx'), import_sheet = 'Jan', import_row = 2
where id = (select v from t_ids where k = 'bl')::uuid;

insert into public.sms_messages (referral_id, direction, body, status, needs_review, error, created_at) values
  ((select v from t_ids where k = 'u')::uuid, 'outbound', 'Hello Ula', 'delivered', false, null, '2030-03-10T02:00:00Z'),
  ((select v from t_ids where k = 'd1')::uuid, 'outbound', 'Hello Dina', 'failed', true, 'Invalid mobile number', '2030-03-19T03:00:00Z'),
  ((select v from t_ids where k = 'd2')::uuid, 'inbound', 'Yes please book', 'received', true, null, '2030-03-19T04:00:00Z'),
  (null, 'inbound', 'Thanks for that', 'received', true, null, '2030-03-19T05:00:00Z'),
  ((select v from t_ids where k = 'cl')::uuid, 'inbound', 'Closed referral reply', 'received', true, null, '2030-03-19T06:00:00Z');

-- ---------------------------------------------------------------------------
-- 34. Counts, groups and rows (filtered to the fixtures with a search, so real data never changes the answer)
-- ---------------------------------------------------------------------------
select pg_temp.as_user('00000000-0000-0000-0000-000000000091');

select pg_temp.check_true(
  (api.queue_page('{"search":"zzqueue","asOf":"2030-03-20T01:00:00Z"}'::jsonb) -> 'counts') @>
    '{"all":7,"urgent":1,"overdue":3,"today":2,"replies":1,"sms_failed":1,"to_call":0,"upcoming":3,"backlog":1}'::jsonb,
  '34.1 the counts for every tab are exact (all 7, urgent 1, overdue 3, today 2 (only SMS and calls due today), replies 1 (a text reply only), text failed 1, to call us 0 (they are not queue work), not due yet 3, backlog 1)');
select pg_temp.check_true((api.queue_page('{"asOf":"2030-03-20T01:00:00Z"}'::jsonb) -> 'counts' ->> 'open')::int >= 8,
  '34.2 the open referrals card counts every open referral');

select pg_temp.check_true((api.queue_page('{"group":"all","search":"zzqueue","asOf":"2030-03-20T01:00:00Z"}'::jsonb) ->> 'total')::int = 7, '34.3 All lists each referral that still needs contact once: 4 due, 3 not due yet');
select pg_temp.check_true(
  (select count(*) from jsonb_array_elements(api.queue_page('{"group":"all","search":"zzqueue","asOf":"2030-03-20T01:00:00Z","limit":1000}'::jsonb) -> 'items') x
   where x ->> 'bucket' in ('backlog') or x ->> 'key' like 'to_call:%') = 0
  and (select count(distinct x -> 'referral' ->> 'id') = count(*) from jsonb_array_elements(api.queue_page('{"group":"all","search":"zzqueue","asOf":"2030-03-20T01:00:00Z","limit":1000}'::jsonb) -> 'items') x),
  '34.4 All never holds backlog or to call us rows, and lists each referral only once');
select pg_temp.check_true(
  (select array_agg(split_part(x ->> 'key', ':', 1) order by split_part(x ->> 'key', ':', 1)) from jsonb_array_elements(api.queue_page('{"group":"all","search":"zzqueue","asOf":"2030-03-20T01:00:00Z","limit":1000}'::jsonb) -> 'items') x)
  = array['call', 'call', 'coax', 'coax', 'ready', 'upcoming', 'upcoming'],
  '34.5 All holds the cadence row of each due referral, then the not due yet ones (closed and To call us referrals are left out)');
select pg_temp.check_true(
  (api.queue_page('{"group":"urgent","search":"zzqueue","asOf":"2030-03-20T01:00:00Z"}'::jsonb) ->> 'total')::int = 1
  and (api.queue_page('{"group":"overdue","search":"zzqueue","asOf":"2030-03-20T01:00:00Z"}'::jsonb) ->> 'total')::int = 3
  and (api.queue_page('{"group":"today","search":"zzqueue","asOf":"2030-03-20T01:00:00Z"}'::jsonb) ->> 'total')::int = 2
  and (api.queue_page('{"group":"replies","search":"zzqueue","asOf":"2030-03-20T01:00:00Z"}'::jsonb) ->> 'total')::int = 1
  and (api.queue_page('{"group":"sms_failed","search":"zzqueue","asOf":"2030-03-20T01:00:00Z"}'::jsonb) ->> 'total')::int = 1
  and (api.queue_page('{"group":"to_call","search":"zzqueue","asOf":"2030-03-20T01:00:00Z"}'::jsonb) ->> 'total')::int = 0
  and (api.queue_page('{"group":"upcoming","search":"zzqueue","asOf":"2030-03-20T01:00:00Z"}'::jsonb) ->> 'total')::int = 3
  and (api.queue_page('{"group":"backlog","search":"zzqueue","asOf":"2030-03-20T01:00:00Z"}'::jsonb) ->> 'total')::int = 1,
  '34.6 every tab lists the same number of rows its count promises');
select pg_temp.check_true(
  not exists (select 1 from jsonb_array_elements(api.queue_page('{"group":"today","search":"zzqueue","asOf":"2030-03-20T01:00:00Z","limit":1000}'::jsonb) -> 'items') x
              where (x ->> 'dueAt')::timestamptz < '2030-03-19T14:00:00Z' or x ->> 'bucket' not in ('coax_due', 'call_day1', 'call_day14', 'call_final')),
  '34.6b Due today holds only SMS and calls due today, never ready to book, verify or older rows');

select pg_temp.check_true(
  exists (select 1 from jsonb_array_elements(api.queue_page('{"group":"overdue","search":"zzqueue","asOf":"2030-03-20T01:00:00Z","limit":1000}'::jsonb) -> 'items') x
          where x ->> 'bucket' = 'call_day14' and x ->> 'reason' like '%overdue, was due Fri 15 Mar' and x ->> 'action' = 'Log Day 14 call'
            and (x ->> 'step') = '2' and (x ->> 'overdue') = 'true' and x -> 'referral' ->> 'patientFirstName' = 'Dex'),
  '34.7 a call row says what is due, what to do and carries the referral');
select pg_temp.check_true(
  exists (select 1 from jsonb_array_elements(api.queue_page('{"group":"sms_failed","search":"zzqueue","asOf":"2030-03-20T01:00:00Z"}'::jsonb) -> 'items') x
          where x ->> 'reason' = 'Text not delivered: Invalid mobile number' and x ->> 'action' = 'Fix number and resend' and x -> 'latestText' ->> 'status' = 'failed'),
  '34.8 a failed text row shows the error and its latest text');
select pg_temp.check_true(
  exists (select 1 from jsonb_array_elements(api.queue_page('{"group":"urgent","search":"ula zzqueue","asOf":"2030-03-20T01:00:00Z"}'::jsonb) -> 'items') x
          where x ->> 'bucket' = 'urgent' and x -> 'latestText' ->> 'body' = 'Hello Ula' and x ->> 'action' = 'Call today'),
  '34.9 an urgent row carries the latest outbound text for the SMS column');
select pg_temp.check_true(
  exists (select 1 from jsonb_array_elements(api.queue_page('{"group":"all","search":"zzqueue","asOf":"2030-03-20T01:00:00Z"}'::jsonb) -> 'items') x
          where x ->> 'bucket' = 'ready' and x ->> 'action' = 'Book in Edge')
  and not exists (select 1 from jsonb_array_elements(api.queue_page('{"group":"all","search":"zzqueue","asOf":"2030-03-20T01:00:00Z"}'::jsonb) -> 'items') x
          where x ->> 'bucket' = 'ready' and x -> 'referral' ->> 'patientFirstName' = 'Dex')
  and not exists (select 1 from jsonb_array_elements(api.queue_page('{"group":"replies","search":"zzqueue","asOf":"2030-03-20T01:00:00Z"}'::jsonb) -> 'items') x
          where x ->> 'bucket' = 'ready')
  and exists (select 1 from jsonb_array_elements(api.queue_page('{"group":"replies","search":"zzqueue","asOf":"2030-03-20T01:00:00Z"}'::jsonb) -> 'items') x
          where x ->> 'bucket' = 'sms_book'),
  '34.10 ready to book is in All but not in Replies, and not for a patient who already has a booking reply waiting. Replies holds text replies only');
select pg_temp.check_true(
  exists (select 1 from jsonb_array_elements(api.queue_page('{"group":"backlog","search":"zzqueue","asOf":"2030-03-20T01:00:00Z"}'::jsonb) -> 'items') x
          where x ->> 'bucket' = 'backlog' and x -> 'referral' ->> 'patientFirstName' = 'Bea')
  and not exists (select 1 from jsonb_array_elements(api.queue_page('{"group":"all","search":"zzqueue","asOf":"2030-03-20T01:00:00Z","limit":1000}'::jsonb) -> 'items') x
          where x -> 'referral' ->> 'patientFirstName' = 'Tess'),
  '34.11 imported work from before the cutover is the backlog, and a To call us referral (Tess) is not queue work at all');

-- The cutover can be moved, and it only ever applies to imported work.
select pg_temp.as_owner();
update public.app_settings set queue_cutover_date = date '2030-01-01' where id = 'default';
select pg_temp.as_user('00000000-0000-0000-0000-000000000091');
select pg_temp.check_true(
  (api.queue_page('{"group":"backlog","search":"zzqueue","asOf":"2030-03-20T01:00:00Z"}'::jsonb) ->> 'total')::int = 0
  and (api.queue_page('{"group":"all","search":"zzqueue","asOf":"2030-03-20T01:00:00Z"}'::jsonb) ->> 'total')::int = 8,
  '34.12 with an earlier cutover the imported referral moves from the backlog into today''s work');
select pg_temp.as_owner();
update public.app_settings set queue_cutover_date = null where id = 'default';

-- ---------------------------------------------------------------------------
-- 35. Filters, sorting and paging
-- ---------------------------------------------------------------------------
select pg_temp.as_user('00000000-0000-0000-0000-000000000091');

select pg_temp.check_true(
  (api.queue_page('{"group":"all","search":"zzqueue","step":1,"asOf":"2030-03-20T01:00:00Z"}'::jsonb) ->> 'total')::int = 1
  and (api.queue_page('{"group":"all","search":"zzqueue","step":1,"asOf":"2030-03-20T01:00:00Z"}'::jsonb) -> 'counts' ->> 'all')::int = 1,
  '35.1 the stage filter narrows the rows and the card counts follow it');
select pg_temp.check_true(
  (api.queue_page('{"group":"all","search":"zzqueue","asOf":"2030-03-20T01:00:00Z"}'::jsonb) -> 'stageCounts') = '{"all":7,"0":4,"1":1,"2":1,"3":0}'::jsonb
  and (api.queue_page('{"group":"all","search":"zzqueue","step":1,"asOf":"2030-03-20T01:00:00Z"}'::jsonb) -> 'stageCounts' ->> 'all') = '7',
  '35.2 the stage pill counts follow the group, owner and search, but not the stage itself');
select pg_temp.check_true(
  (api.queue_page(jsonb_build_object('group', 'all', 'search', 'zzqueue', 'asOf', '2030-03-20T01:00:00Z',
     'ownerId', (select id from public.profiles where auth_user_id = '00000000-0000-0000-0000-000000000091'))) ->> 'total')::int = 3,
  '35.3 the owner filter finds work for the person who logged the latest contact (Dina, Dex and Rex)');
select pg_temp.check_true(
  (select array_agg(x ->> 'bucket' order by ord) from jsonb_array_elements(api.queue_page('{"group":"all","search":"zzqueue","asOf":"2030-03-20T01:00:00Z","limit":1000}'::jsonb) -> 'items') with ordinality t(x, ord))
    = array['ready', 'coax_due', 'coax_due', 'call_day1', 'call_day14', 'coax_due', 'coax_due'],
  '35.4a with no sort the order is the bucket order, and the not due yet rows come last');
select pg_temp.check_true(
  (select array_agg(x ->> 'overdue' order by ord) from jsonb_array_elements(api.queue_page('{"group":"all","search":"zzqueue","asOf":"2030-03-20T01:00:00Z","limit":1000}'::jsonb) -> 'items') with ordinality t(x, ord)
   where x ->> 'bucket' = 'coax_due') = array['true', 'false', 'false', 'false'],
  '35.4b within a bucket the overdue rows come first');
select pg_temp.check_true(
  (api.queue_page('{"group":"all","search":"zzqueue","asOf":"2030-03-20T01:00:00Z","sort":"due"}'::jsonb) -> 'items' -> 0 ->> 'dueAt')::timestamptz = timestamptz '2030-03-10T01:00:00Z'
  and (api.queue_page('{"group":"all","search":"zzqueue","asOf":"2030-03-20T01:00:00Z","sort":"due","desc":true}'::jsonb) -> 'items' -> 0 ->> 'dueAt')::timestamptz = timestamptz '2030-05-01T01:00:00Z',
  '35.5 sorting by due time goes both ways and leaves rows with no due time last');
select pg_temp.check_true(
  (select count(*) from unnest(array['patient', 'type', 'loc', 'referrer', 'received', 'sms', 'progress', 'next', 'due', 'owner']) f
   where (api.queue_page(jsonb_build_object('group', 'all', 'search', 'zzqueue', 'asOf', '2030-03-20T01:00:00Z', 'sort', f)) ->> 'total')::int = 7) = 10,
  '35.6 every queue sort field runs');
select pg_temp.check_true(
  jsonb_array_length(api.queue_page('{"group":"all","search":"zzqueue","asOf":"2030-03-20T01:00:00Z","limit":3,"offset":3}'::jsonb) -> 'items') = 3
  and (api.queue_page('{"group":"all","search":"zzqueue","asOf":"2030-03-20T01:00:00Z","limit":3,"offset":6}'::jsonb) ->> 'total')::int = 7
  and jsonb_array_length(api.queue_page('{"group":"all","search":"zzqueue","asOf":"2030-03-20T01:00:00Z","limit":3,"offset":6}'::jsonb) -> 'items') = 1,
  '35.7 the queue pages on the server and the total still counts every match');
select pg_temp.check_true((api.queue_page('{"limit":5000}'::jsonb) ->> 'limit')::int = 1000 and (api.queue_page('{}'::jsonb) ->> 'limit')::int = 100,
  '35.8 the page is 100 by default and never above 1,000');
select pg_temp.check_true(
  (api.queue_page('{"group":"all","search":"dex zzqueue","asOf":"2030-03-20T01:00:00Z"}'::jsonb) ->> 'total')::int = 1
  and (api.queue_page(jsonb_build_object('group', 'all', 'asOf', '2030-03-20T01:00:00Z',
        'search', (select reference_number from public.referrals where id = (select v from t_ids where k = 'd1')::uuid))) ->> 'total')::int = 1,
  '35.9 the search finds a patient by name and by reference number');
select pg_temp.check_true(
  api.queue_page('{"group":"replies","asOf":"2030-03-20T01:00:00Z","limit":1000}'::jsonb) -> 'items' @> '[{"bucket":"sms_reply","reason":"Reply: \"Thanks for that\"","referral":null}]'::jsonb,
  '35.10 a reply that is not matched to a referral still shows, with no referral');
select pg_temp.check_true(
  (api.queue_page('{"search":"zzqueue","asOf":"2030-03-20T01:00:00Z"}'::jsonb) -> 'nextDue' ->> 'day') ~ '^[A-Z][a-z]{2} \d{1,2} [A-Z][a-z]{2}$'
  and (api.queue_page('{"search":"zzqueue","asOf":"2030-03-20T01:00:00Z"}'::jsonb) -> 'nextDue' ->> 'count')::int >= 1,
  '35.11 the next day with work comes back for the empty state');

select pg_temp.expect_error($$select api.queue_page('{"group":"verify"}'::jsonb)$$, '22023', '35.12 an unknown tab is refused');
select pg_temp.expect_error($$select api.queue_page('{"sort":"password"}'::jsonb)$$, '22023', '35.13 an unknown sort field is refused');
select pg_temp.expect_error($$select api.queue_page('{"step":7}'::jsonb)$$, '22023', '35.14 a stage outside 0 to 3 is refused');
select pg_temp.expect_error($$select api.queue_page('{"ownerId":"abc"}'::jsonb)$$, '22023', '35.15 an owner that is not a uuid is refused');
select pg_temp.expect_error($$select api.queue_page('{"asOf":"tomorrow-ish"}'::jsonb)$$, '22023', '35.16 a queue time that is not a time is refused');
select pg_temp.as_owner();
