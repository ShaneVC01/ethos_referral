-- phase4e_multi_select.test.sql
-- Multi-select filters (migrations 0051 and 0052): lists of values on the referrals list and the work queue.
-- Self contained. Fixture id f7, patient surname Zzms.

do $$
begin
  if not (select bootstrap_completed from public.app_settings where id = 'default') then
    insert into auth.users (id, email, raw_user_meta_data)
    values ('00000000-0000-0000-0000-0000000000f6', 'founder4e@fixture.test', '{"full_name":"Fixture Founder"}');
  end if;
end $$;

insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-0000000000f7', 'agt4e.fixture@ethosorthodontics.com.au', '{"full_name":"Agt FourE"}');
update public.profiles set role_key = 'agent' where auth_user_id = '00000000-0000-0000-0000-0000000000f7';
update public.app_settings set queue_cutover_date = null where id = 'default';

create temp table t_m (k text, v text);
grant all on t_m to public;

select pg_temp.as_user('00000000-0000-0000-0000-0000000000f7');
insert into t_m select 'a', api.referral_create(jsonb_build_object('source', 'email', 'receivedAt', '2030-03-10T01:00:00Z', 'patientFirstName', 'Ann', 'patientLastName', 'Zzms')) ->> 'id';
insert into t_m select 'b', api.referral_create(jsonb_build_object('source', 'phone', 'receivedAt', '2030-03-11T01:00:00Z', 'patientFirstName', 'Bob', 'patientLastName', 'Zzms')) ->> 'id';
insert into t_m select 'c', api.referral_create(jsonb_build_object('source', 'mediref', 'receivedAt', '2030-03-12T01:00:00Z', 'patientFirstName', 'Cat', 'patientLastName', 'Zzms')) ->> 'id';

select pg_temp.as_owner();
select set_config('t.c1', (select id::text from public.clinics order by code limit 1), false);
select set_config('t.c2', (select id::text from public.clinics order by code offset 1 limit 1), false);
select set_config('t.o1', (select id::text from public.orthodontists order by full_name limit 1), false);
select set_config('t.o2', (select id::text from public.orthodontists order by full_name offset 1 limit 1), false);
update public.referrals set preferred_clinic_id = current_setting('t.c1')::uuid, preferred_orthodontist_id = current_setting('t.o1')::uuid, age_group = 'A', phone = '0412000001'
  where id = (select v from t_m where k = 'a')::uuid;
update public.referrals set preferred_clinic_id = current_setting('t.c2')::uuid, preferred_orthodontist_id = current_setting('t.o2')::uuid, age_group = 'Y', phone = '0412000002'
  where id = (select v from t_m where k = 'b')::uuid;
update public.referrals set age_group = null, phone = '0412000003' where id = (select v from t_m where k = 'c')::uuid;

select pg_temp.as_user('00000000-0000-0000-0000-0000000000f7');
create function pg_temp.ltotal(p jsonb) returns integer language sql as $$
  select (api.referrals_list(jsonb_build_object('search', 'Zzms') || p) ->> 'total')::integer
$$;
grant execute on function pg_temp.ltotal(jsonb) to public;
create function pg_temp.qtotal(p jsonb) returns integer language sql as $$
  select (api.queue_page(jsonb_build_object('group', 'all', 'search', 'Zzms', 'asOf', '2030-03-20T01:00:00Z') || p) ->> 'total')::integer
$$;
grant execute on function pg_temp.qtotal(jsonb) to public;

-- Referrals list
select pg_temp.check_true(pg_temp.ltotal('{}') = 3, '2.1 the fixtures are in the list');
select pg_temp.check_true(pg_temp.ltotal('{"sources":["email","phone"]}') = 2 and pg_temp.ltotal('{"sources":["mediref"]}') = 1, '2.2 sources takes several values');
select pg_temp.check_true(pg_temp.ltotal('{"source":"email"}') = 1, '2.3 the older single source key still works');
select pg_temp.check_true(pg_temp.ltotal(jsonb_build_object('clinicIds', jsonb_build_array(current_setting('t.c1'), current_setting('t.c2')))) = 2, '2.4 clinicIds takes several practices');
select pg_temp.check_true(pg_temp.ltotal(jsonb_build_object('orthodontistIds', jsonb_build_array(current_setting('t.o1'), current_setting('t.o2')))) = 2
  and pg_temp.ltotal(jsonb_build_object('orthodontistId', current_setting('t.o1'))) = 1, '2.5 orthodontistIds takes several, the single key still works');
select pg_temp.check_true(pg_temp.ltotal('{"steps":[0,1]}') = 3 and pg_temp.ltotal('{"steps":[2,3]}') = 0, '2.6 steps takes several values');
select pg_temp.check_true(pg_temp.ltotal('{"statuses":["new","booked"]}') = 3 and pg_temp.ltotal('{"statuses":["booked"]}') = 0, '2.7 statuses still takes several');
select pg_temp.check_true(pg_temp.ltotal('{"sources":[]}') = 3, '2.8 an empty list is no filter');
select pg_temp.expect_error($$select api.referrals_list('{"sources":["nope"]}'::jsonb)$$, '22023', '2.9 an unknown source in the list is refused');
select pg_temp.expect_error($$select api.referrals_list('{"clinicIds":["nope"]}'::jsonb)$$, '22023', '2.10 an unknown practice in the list is refused');
select pg_temp.expect_error($$select api.referrals_list('{"steps":[9]}'::jsonb)$$, '22023', '2.11 an unknown step in the list is refused');

-- Work queue
select pg_temp.check_true(pg_temp.qtotal('{"sources":["email","phone"]}') = 2, '3.1 the queue takes several sources');
select pg_temp.check_true(pg_temp.qtotal(jsonb_build_object('clinicIds', jsonb_build_array(current_setting('t.c1'), current_setting('t.c2')))) = 2
  and pg_temp.qtotal(jsonb_build_object('clinicId', current_setting('t.c1'))) = 1, '3.2 the queue takes several practices, the single key still works');
select pg_temp.check_true(pg_temp.qtotal(jsonb_build_object('orthodontistIds', jsonb_build_array(current_setting('t.o1'), current_setting('t.o2')))) = 2, '3.3 the queue takes several orthodontists');
select pg_temp.check_true(pg_temp.qtotal('{"ageGroups":["A","none"]}') = 2 and pg_temp.qtotal('{"ageGroups":["Y"]}') = 1 and pg_temp.qtotal('{"ageGroup":"A"}') = 1, '3.4 the queue takes several types, including type not set');
select pg_temp.check_true(((api.queue_page('{"group":"all","asOf":"2030-03-20T01:00:00Z","search":"Zzms","sources":["email","phone"]}'::jsonb) -> 'counts') ->> 'all')::integer = 2, '3.5 the tab counts follow the lists');
select pg_temp.check_true(pg_temp.qtotal('{"ageGroups":["Y"],"sources":["email"]}') = 0, '3.6 different filters still combine');
select pg_temp.expect_error($$select api.queue_page('{"sources":["nope"]}'::jsonb)$$, '22023', '3.7 an unknown source in the list is refused');
select pg_temp.expect_error($$select api.queue_page('{"clinicIds":["nope"]}'::jsonb)$$, '22023', '3.8 an unknown practice in the list is refused');
