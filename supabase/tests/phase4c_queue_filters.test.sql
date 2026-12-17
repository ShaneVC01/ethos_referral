-- phase4c_queue_filters.test.sql
-- Work queue filters (migration 0044): search by phone and referrer, and the type, location and received date filters.
-- Self contained. Fixture ids f8 and f9, patient surname Zzqf.

do $$
begin
  if not (select bootstrap_completed from public.app_settings where id = 'default') then
    insert into auth.users (id, email, raw_user_meta_data)
    values ('00000000-0000-0000-0000-0000000000f9', 'founder4c@fixture.test', '{"full_name":"Fixture Founder"}');
  end if;
end $$;

insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-0000000000f8', 'agt4c.fixture@ethosorthodontics.com.au', '{"full_name":"Agt FourC"}');
update public.profiles set role_key = 'agent' where auth_user_id = '00000000-0000-0000-0000-0000000000f8';
update public.app_settings set queue_cutover_date = null where id = 'default';

create temp table t_q (k text, v text);
grant all on t_q to public;

select pg_temp.as_user('00000000-0000-0000-0000-0000000000f8');
insert into t_q select 'r1', api.referral_create(jsonb_build_object('source', 'email', 'receivedAt', '2030-03-10T01:00:00Z', 'patientFirstName', 'One', 'patientLastName', 'Zzqf')) ->> 'id';
insert into t_q select 'r2', api.referral_create(jsonb_build_object('source', 'email', 'receivedAt', '2030-03-11T01:00:00Z', 'patientFirstName', 'Two', 'patientLastName', 'Zzqf')) ->> 'id';
-- 15:00 UTC on 10 March is 01:00 on 11 March in Brisbane.
insert into t_q select 'r3', api.referral_create(jsonb_build_object('source', 'email', 'receivedAt', '2030-03-10T15:00:00Z', 'patientFirstName', 'Three', 'patientLastName', 'Zzqf')) ->> 'id';

-- 15:00 UTC on 31 March is 01:00 on 1 April in Brisbane.
insert into t_q select 'r4', api.referral_create(jsonb_build_object('source', 'email', 'receivedAt', '2030-03-31T15:00:00Z', 'patientFirstName', 'Four', 'patientLastName', 'Zzqf')) ->> 'id';

select pg_temp.as_owner();
select set_config('t.o1', (select id::text from public.orthodontists order by full_name limit 1), false);
update public.referrals set preferred_orthodontist_id = current_setting('t.o1')::uuid where id = (select v from t_q where k = 'r1')::uuid;
update public.referrals set age_group = 'C', phone = '0412000444' where id = (select v from t_q where k = 'r4')::uuid;
select set_config('t.c1', (select id::text from public.clinics order by code limit 1), false);
select set_config('t.c2', (select id::text from public.clinics order by code offset 1 limit 1), false);
update public.referrals set phone = '0412000111', age_group = 'Y', preferred_clinic_id = current_setting('t.c1')::uuid,
  referrer_text = '{"name":"Zzrefer Person"}'::jsonb where id = (select v from t_q where k = 'r1')::uuid;
update public.referrals set phone = '0412000222', age_group = 'A', preferred_clinic_id = current_setting('t.c2')::uuid
  where id = (select v from t_q where k = 'r2')::uuid;
update public.referrals set phone = null, age_group = null, preferred_clinic_id = current_setting('t.c1')::uuid
  where id = (select v from t_q where k = 'r3')::uuid;

select pg_temp.as_user('00000000-0000-0000-0000-0000000000f8');
create function pg_temp.qtotal(p jsonb) returns integer language sql as $$
  select (api.queue_page(jsonb_build_object('group', 'all', 'asOf', '2030-03-20T01:00:00Z') || p) ->> 'total')::integer
$$;
grant execute on function pg_temp.qtotal(jsonb) to public;

select pg_temp.check_true(pg_temp.qtotal('{"search":"Zzqf"}') = 4, '1.1 the fixtures are in the queue');
select pg_temp.check_true(pg_temp.qtotal('{"search":"0412000111"}') = 1, '1.2 search finds a patient by phone number');
select pg_temp.check_true(pg_temp.qtotal('{"search":"Zzrefer"}') = 1, '1.3 search finds a patient by referrer name');
select pg_temp.check_true(pg_temp.qtotal('{"search":"Zzqf","ageGroup":"Y"}') = 1
  and pg_temp.qtotal('{"search":"Zzqf","ageGroup":"A"}') = 1
  and pg_temp.qtotal('{"search":"Zzqf","ageGroup":"none"}') = 1, '1.4 the type filter, including type not set');
select pg_temp.check_true(pg_temp.qtotal(jsonb_build_object('search', 'Zzqf', 'clinicId', current_setting('t.c1'))) = 2, '1.5 the location filter');
select pg_temp.check_true(pg_temp.qtotal('{"search":"Zzqf","receivedOn":"2030-03-10"}') = 1
  and pg_temp.qtotal('{"search":"Zzqf","receivedOn":"2030-03-11"}') = 2, '1.6 the received date follows clinic time, not UTC');
select pg_temp.check_true(pg_temp.qtotal(jsonb_build_object('search', 'Zzqf', 'ageGroup', 'none', 'clinicId', current_setting('t.c1'), 'receivedOn', '2030-03-11')) = 1
  and pg_temp.qtotal(jsonb_build_object('search', 'Zzqf', 'ageGroup', 'Y', 'clinicId', current_setting('t.c2'))) = 0, '1.7 filters combine');
select pg_temp.check_true(((api.queue_page('{"group":"all","asOf":"2030-03-20T01:00:00Z","search":"Zzqf","ageGroup":"Y"}'::jsonb) -> 'counts') ->> 'all')::integer = 1,
  '1.8 the tab counts follow the new filters');
select pg_temp.expect_error($$select api.queue_page('{"ageGroup":"X"}'::jsonb)$$, '22023', '1.9 an unknown type is refused');
select pg_temp.expect_error($$select api.queue_page('{"receivedOn":"10/03/2030"}'::jsonb)$$, '22023', '1.10 a bad received date is refused');
select pg_temp.check_true(pg_temp.qtotal('{"search":"Zzqf","receivedMonth":"2030-03"}') = 3
  and pg_temp.qtotal('{"search":"Zzqf","receivedMonth":"2030-04"}') = 1
  and pg_temp.qtotal('{"search":"Zzqf","receivedMonth":"2030-02"}') = 0,
  '1.11 the month filter follows clinic time, so 15:00 UTC on 31 March counts in April');
select pg_temp.check_true(pg_temp.qtotal(jsonb_build_object('search', 'Zzqf', 'orthodontistId', current_setting('t.o1'))) = 1, '1.12 the orthodontist filter');
select pg_temp.check_true(((api.queue_page(jsonb_build_object('group', 'all', 'asOf', '2030-03-20T01:00:00Z', 'search', 'Zzqf', 'receivedMonth', '2030-03', 'orthodontistId', current_setting('t.o1'))) -> 'counts') ->> 'all')::integer = 1,
  '1.13 the tab counts follow the month and orthodontist');
select pg_temp.expect_error($$select api.queue_page('{"receivedMonth":"March 2030"}'::jsonb)$$, '22023', '1.14 a bad month is refused');
select pg_temp.expect_error($$select api.queue_page('{"orthodontistId":"nope"}'::jsonb)$$, '22023', '1.15 an unknown orthodontist is refused');

-- Source filter and sort (migration 0049). r2 came by phone, the others by email.
select pg_temp.as_owner();
update public.referrals set source = 'phone' where id = (select v from t_q where k = 'r2')::uuid;
select pg_temp.as_user('00000000-0000-0000-0000-0000000000f8');
select pg_temp.check_true(pg_temp.qtotal('{"search":"Zzqf","source":"phone"}') = 1
  and pg_temp.qtotal('{"search":"Zzqf","source":"email"}') = 3, '1.16 the source filter');
select pg_temp.check_true(((api.queue_page('{"group":"all","asOf":"2030-03-20T01:00:00Z","search":"Zzqf","source":"phone"}'::jsonb) -> 'counts') ->> 'all')::integer = 1,
  '1.17 the tab counts follow the source');
select pg_temp.check_true((api.queue_page('{"group":"all","asOf":"2030-03-20T01:00:00Z","search":"Zzqf","sort":"source","desc":false}'::jsonb) -> 'items' -> 0 -> 'referral' ->> 'source') = 'email'
  and (api.queue_page('{"group":"all","asOf":"2030-03-20T01:00:00Z","search":"Zzqf","sort":"source","desc":true}'::jsonb) -> 'items' -> 0 -> 'referral' ->> 'source') = 'phone',
  '1.18 the queue sorts by source');
select pg_temp.expect_error($$select api.queue_page('{"source":"carrier_pigeon"}'::jsonb)$$, '22023', '1.19 an unknown source is refused');
