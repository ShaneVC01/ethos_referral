-- phase3l_clinic_phone_address.test.sql: a clinic carries a phone number and an address (migration 0028).
-- Self contained and rolled back. Fixture user ...0ce1.
do $$
begin
  if not (select bootstrap_completed from public.app_settings where id = 'default') then
    insert into auth.users (id, email, raw_user_meta_data)
    values ('00000000-0000-0000-0000-00000000ce0f', 'founder3@fixture.test', '{"full_name":"Fixture Founder Three"}');
  end if;
end $$;
-- An earlier test file empties the list of domains that may register, so put the clinic domain back.
insert into public.registration_domains (domain) values ('ethosorthodontics.com.au') on conflict do nothing;
insert into auth.users (id, email, raw_user_meta_data)
values ('00000000-0000-0000-0000-00000000ce01', 'cam.manager@ethosorthodontics.com.au', '{"full_name":"Cam Manager"}');
update public.profiles set role_key = 'manager' where auth_user_id = '00000000-0000-0000-0000-00000000ce01';

select pg_temp.as_user('00000000-0000-0000-0000-00000000ce01');

select api.lookups_update(jsonb_build_object('clinics', jsonb_build_array(
  jsonb_build_object('id', 'new_p1', 'code', 'ZP1', 'name', 'Zed Phone', 'phone', ' 07 3123 4567 ', 'address', '1 Test St, Brisbane QLD 4000', 'active', true))));
select pg_temp.check_true((select phone = '07 3123 4567' and address = '1 Test St, Brisbane QLD 4000' from public.clinics where code = 'ZP1'),
  '1.1 a new clinic saves its phone and address, trimmed');
select pg_temp.check_true((select c ->> 'phone' = '07 3123 4567' and c ->> 'address' like '1 Test St%'
                           from jsonb_array_elements(api.lookups_get() -> 'clinics') c where c ->> 'code' = 'ZP1'),
  '1.2 lookups_get returns phone and address');

-- An older client that sends neither key leaves them alone; a blank value clears them.
select api.lookups_update(jsonb_build_object('clinics', jsonb_build_array(
  jsonb_build_object('id', (select id::text from public.clinics where code = 'ZP1'), 'code', 'ZP1', 'name', 'Zed Phone 2', 'active', true))));
select pg_temp.check_true((select phone = '07 3123 4567' and name = 'Zed Phone 2' from public.clinics where code = 'ZP1'),
  '1.3 leaving phone out of the patch keeps the saved phone');
select api.lookups_update(jsonb_build_object('clinics', jsonb_build_array(
  jsonb_build_object('id', (select id::text from public.clinics where code = 'ZP1'), 'code', 'ZP1', 'name', 'Zed Phone 2', 'phone', '', 'address', '', 'active', true))));
select pg_temp.check_true((select phone is null and address is null from public.clinics where code = 'ZP1'), '1.4 a blank phone and address are cleared to null');

-- Orthodontist email (migration 0029) and a clinic code edit.
select api.lookups_update(jsonb_build_object('orthodontists', jsonb_build_array(
  jsonb_build_object('id', 'new_e1', 'shortCode', 'ZE1', 'fullName', 'Zed Email', 'email', ' zed@example.test ', 'active', true))));
select pg_temp.check_true((select email = 'zed@example.test' from public.orthodontists where short_code = 'ZE1'), '2.1 a new orthodontist saves a trimmed email');
select pg_temp.check_true((select o ->> 'email' = 'zed@example.test' from jsonb_array_elements(api.lookups_get() -> 'orthodontists') o where o ->> 'shortCode' = 'ZE1'), '2.2 lookups_get returns the email');
select pg_temp.expect_error($$select api.lookups_update(jsonb_build_object('orthodontists', jsonb_build_array(jsonb_build_object('id', 'new_e2', 'shortCode', 'ZE2', 'fullName', 'Bad Email', 'email', 'not an email', 'active', true))))$$, '22023', '2.3 an email that is not an email is refused');
select api.lookups_update(jsonb_build_object('orthodontists', jsonb_build_array(
  jsonb_build_object('id', (select id::text from public.orthodontists where short_code = 'ZE1'), 'shortCode', 'ZE1', 'fullName', 'Zed Email', 'active', false))));
select pg_temp.check_true((select email = 'zed@example.test' and not active from public.orthodontists where short_code = 'ZE1'), '2.4 leaving email out keeps it, and active can be switched on its own');
select api.lookups_update(jsonb_build_object('clinics', jsonb_build_array(
  jsonb_build_object('id', (select id::text from public.clinics where code = 'ZP1'), 'code', 'ZP9', 'name', 'Zed Phone 2', 'active', true))));
select pg_temp.check_true(exists (select 1 from public.clinics where code = 'ZP9') and not exists (select 1 from public.clinics where code = 'ZP1'), '2.5 a clinic code can be changed');
select pg_temp.as_owner();
