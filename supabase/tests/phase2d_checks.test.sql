-- phase2d_checks.test.sql
-- Cross cutting checks added after Phase 2c (migration 0009): the permission check on every definer function, CSV
-- formula safety and the texts read. Self contained, rolled back, safe on a populated database.
-- Fixture ids end in b1, b2 and f4. Fixture names carry "Zzsms".

-- ---------------------------------------------------------------------------
-- 29. Catalogue: nothing in the api schema runs without a permission check
-- ---------------------------------------------------------------------------
-- Reads are SECURITY DEFINER, so row level security is not the backstop for them. This is. A new function that forgets
-- require_permission() or authorize() fails here, whatever else its tests cover. app_bootstrap is the one reasoned
-- exception: it answers for any signed in person, including a deactivated one, so the screen can say "no access".
select pg_temp.check_true(
  not exists (
    select 1
    from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'api' and p.prosecdef and p.proname <> 'app_bootstrap'
      and (
        regexp_instr(p.prosrc, 'public\.(require_permission|authorize)\(') = 0
        -- the check must come before any read, write or dynamic statement in the body
        or regexp_instr(p.prosrc, 'public\.(require_permission|authorize)\(')
           > coalesce(nullif(regexp_instr(substr(p.prosrc, greatest(1, regexp_instr(p.prosrc, 'begin', 1, 1, 0, 'i'))),
                                          '(insert into|update public|delete from|execute |select |return )', 1, 1, 0, 'i'), 0), 1000000)
             + greatest(1, regexp_instr(p.prosrc, 'begin', 1, 1, 0, 'i')) - 1
      )
  ),
  '29.1 every SECURITY DEFINER api function checks a permission before it reads, writes or returns anything');
select pg_temp.check_true(
  (select count(*) from pg_proc p join pg_namespace n on n.oid = p.pronamespace where n.nspname = 'api' and p.prosecdef) >= 40,
  '29.2 the catalogue check above looks at the whole api schema, not an empty set');

-- ---------------------------------------------------------------------------
-- 30. CSV formula safety and the booking request rule (helper functions)
-- ---------------------------------------------------------------------------
select pg_temp.check_true(
  public.csv_cell('=SUM(1)') = '"''=SUM(1)"' and public.csv_cell('+61 400') = '"''+61 400"' and public.csv_cell('-1') = '"''-1"'
  and public.csv_cell('@cmd') = '"''@cmd"' and public.csv_cell('a,b') = '"a,b"' and public.csv_cell('plain') = 'plain'
  and public.csv_cell('10/03/2030') = '10/03/2030' and public.csv_cell(null) = '' and public.csv_cell('say "hi"') = '"say ""hi"""',
  '30.1 a cell that starts with = + - or @ gets a leading apostrophe, and ordinary cells are unchanged');
select pg_temp.check_true(
  public.is_booking_request('Yes please book') and public.is_booking_request('Can I get an appointment?') and public.is_booking_request('interested')
  and not public.is_booking_request('Wrong number') and not public.is_booking_request('Not interested, please stop')
  and not public.is_booking_request('No thanks') and not public.is_booking_request('see you later') and not public.is_booking_request(null),
  '30.2 a booking request is found, and a negative reply never counts as one');

-- ---------------------------------------------------------------------------
-- Setup for the texts read (as the table owner)
-- ---------------------------------------------------------------------------
do $$
begin
  if not (select bootstrap_completed from public.app_settings where id = 'default') then
    insert into auth.users (id, email, raw_user_meta_data)
    values ('00000000-0000-0000-0000-0000000000f4', 'founder5@fixture.test', '{"full_name":"Fixture Founder Five"}');
  end if;
end $$;

insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-0000000000b1', 'zzsms.agent@ethosorthodontics.com.au', '{"full_name":"Zzsms Agent"}'),
  ('00000000-0000-0000-0000-0000000000b2', 'zzsms.off@ethosorthodontics.com.au', '{"full_name":"Zzsms Off"}');
update public.profiles set role_key = 'agent' where auth_user_id in ('00000000-0000-0000-0000-0000000000b1', '00000000-0000-0000-0000-0000000000b2');
update public.profiles set status = 'deactivated' where auth_user_id = '00000000-0000-0000-0000-0000000000b2';

create temp table if not exists t_ids (k text primary key, v text);
grant all on t_ids to public;

insert into public.referrals (source, patient_first_name, patient_last_name, dedupe_key)
values ('email', 'Sam', 'Zzsms', 'zzsms|sam|'), ('email', '=SUM(1)', 'Zzsmsformula', 'zzsmsformula|sum|');
insert into t_ids select 'm_ref', id::text from public.referrals where patient_last_name = 'Zzsms';

insert into public.sms_messages (referral_id, direction, body, status, needs_review, created_at) values
  ((select v from t_ids where k = 'm_ref')::uuid, 'outbound', 'Hello from the clinic', 'delivered', false, '2030-03-10T01:00:00Z'),
  ((select v from t_ids where k = 'm_ref')::uuid, 'inbound', 'Yes please book', 'received', true, '2030-03-10T02:00:00Z'),
  ((select v from t_ids where k = 'm_ref')::uuid, 'inbound', 'Wrong number', 'received', true, '2030-03-10T03:00:00Z'),
  ((select v from t_ids where k = 'm_ref')::uuid, 'outbound', 'Second text', 'failed', true, '2030-03-10T04:00:00Z');

-- ---------------------------------------------------------------------------
-- 31. Who may read texts
-- ---------------------------------------------------------------------------
select pg_temp.as_anon();
select pg_temp.expect_error($$select api.sms_list()$$, '42501', '31.1 anon cannot read texts');
select pg_temp.as_owner();
-- CSV export is its own permission (0070). These suites export as a manager or an agent, so grant it for the run.
insert into public.role_permissions (role_key, permission_key) values ('manager', 'referral.export'), ('agent', 'referral.export') on conflict do nothing;
select pg_temp.as_user('00000000-0000-0000-0000-0000000000b2');
select pg_temp.expect_error($$select api.sms_list()$$, '42501', '31.2 a deactivated user reads no texts');
select pg_temp.as_owner();

-- ---------------------------------------------------------------------------
-- 32. The texts list
-- ---------------------------------------------------------------------------
select pg_temp.as_user('00000000-0000-0000-0000-0000000000b1');
select pg_temp.check_true((api.sms_list(jsonb_build_object('referralId', (select v from t_ids where k = 'm_ref'))) ->> 'total')::int = 4,
  '32.1 an agent reads the texts on a referral');
select pg_temp.check_true(
  (api.sms_list(jsonb_build_object('referralId', (select v from t_ids where k = 'm_ref'))) -> 'items' -> 0 ->> 'body') = 'Second text',
  '32.2 texts are newest first by default');
select pg_temp.check_true(
  (api.sms_list(jsonb_build_object('referralId', (select v from t_ids where k = 'm_ref'), 'direction', 'inbound')) ->> 'total')::int = 2
  and (api.sms_list(jsonb_build_object('referralId', (select v from t_ids where k = 'm_ref'), 'statuses', jsonb_build_array('failed'))) ->> 'total')::int = 1
  and (api.sms_list(jsonb_build_object('referralId', (select v from t_ids where k = 'm_ref'), 'needsReview', true)) ->> 'total')::int = 3
  and (api.sms_list(jsonb_build_object('referralId', (select v from t_ids where k = 'm_ref'), 'needsReview', false)) ->> 'total')::int = 1,
  '32.3 the direction, status and needs review filters work');
select pg_temp.check_true(
  (api.sms_list(jsonb_build_object('referralId', (select v from t_ids where k = 'm_ref'), 'bookingRequest', true)) ->> 'total')::int = 1
  and (api.sms_list(jsonb_build_object('referralId', (select v from t_ids where k = 'm_ref'), 'bookingRequest', false)) ->> 'total')::int = 1
  and (api.sms_list(jsonb_build_object('referralId', (select v from t_ids where k = 'm_ref'), 'bookingRequest', true)) -> 'items' -> 0 ->> 'body') = 'Yes please book',
  '32.4 the booking request filter only looks at inbound replies and splits them by meaning');
select pg_temp.check_true(
  exists (select 1 from jsonb_array_elements(api.sms_list(jsonb_build_object('referralId', (select v from t_ids where k = 'm_ref'))) -> 'items') x
          where x ->> 'body' = 'Yes please book' and x ->> 'bookingRequest' = 'true' and x ->> 'patientName' = 'Sam Zzsms' and x ->> 'referenceNumber' like 'REF-%')
  and exists (select 1 from jsonb_array_elements(api.sms_list(jsonb_build_object('referralId', (select v from t_ids where k = 'm_ref'))) -> 'items') x
          where x ->> 'body' = 'Hello from the clinic' and x ->> 'bookingRequest' = 'false'),
  '32.5 rows carry the patient name, reference and booking request flag');
select pg_temp.check_true(
  (api.sms_list('{"search":"zzsms"}'::jsonb) ->> 'total')::int = 4 and (api.sms_list('{"search":"second text"}'::jsonb) ->> 'total')::int >= 1,
  '32.6 the search covers the patient name and the message text');
select pg_temp.check_true(
  (select count(*) from unnest(array['createdAt', 'patient', 'status', 'direction', 'reference', 'body']) f
   where (api.sms_list(jsonb_build_object('sort', f, 'referralId', (select v from t_ids where k = 'm_ref'))) ->> 'total')::int = 4) = 6,
  '32.7 every texts sort field runs');
select pg_temp.expect_error($$select api.sms_list('{"sort":"coaxId"}'::jsonb)$$, '22023', '32.8 an unknown texts sort is refused');
select pg_temp.expect_error($$select api.sms_list('{"direction":"sideways"}'::jsonb)$$, '22023', '32.9 an unknown direction is refused');
select pg_temp.expect_error($$select api.sms_list('{"statuses":["lost"]}'::jsonb)$$, '22023', '32.10 an unknown status is refused');
select pg_temp.check_true((api.sms_list('{"referralId":"abc"}'::jsonb) ->> 'total')::int = 0, '32.11 a referral id that is not a uuid matches nothing');
select pg_temp.check_true(
  jsonb_array_length(api.sms_list(jsonb_build_object('referralId', (select v from t_ids where k = 'm_ref'), 'limit', 2, 'offset', 3)) -> 'items') = 1
  and (api.sms_list('{"limit":5000}'::jsonb) ->> 'limit')::int = 1000 and (api.sms_list('{}'::jsonb) ->> 'limit')::int = 100,
  '32.12 texts page on the server, 100 by default and never above 1,000');

-- A patient name typed as a formula cannot run when staff open the export.
select pg_temp.check_true(
  api.referrals_export_csv('{"search":"zzsmsformula"}'::jsonb) like '%,"''=SUM(1)",Zzsmsformula,%',
  '32.13 an export neutralises a patient name that starts with =');
select pg_temp.as_owner();
