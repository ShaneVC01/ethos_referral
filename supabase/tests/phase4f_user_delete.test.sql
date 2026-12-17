-- phase4f_user_delete.test.sql
-- Deleting a person (migration 0053): profile and login both go. Anything linked to the person (referrals, contacts and so on) blocks it.
-- Self contained. Fixture ids d1 to d4, patient surname Zzdel.

do $$
begin
  if not (select bootstrap_completed from public.app_settings where id = 'default') then
    insert into auth.users (id, email, raw_user_meta_data)
    values ('00000000-0000-0000-0000-0000000000d0', 'founder4f@fixture.test', '{"full_name":"Fixture Founder"}');
  end if;
end $$;

insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-0000000000d1', 'adm4f.fixture@ethosorthodontics.com.au', '{"full_name":"Adm FourF"}'),
  ('00000000-0000-0000-0000-0000000000d2', 'agt4f.fixture@ethosorthodontics.com.au', '{"full_name":"Agt FourF"}'),
  ('00000000-0000-0000-0000-0000000000d3', 'two4f.fixture@ethosorthodontics.com.au', '{"full_name":"Two FourF"}');
update public.profiles set role_key = 'admin' where auth_user_id = '00000000-0000-0000-0000-0000000000d1';
update public.profiles set role_key = 'agent' where auth_user_id in ('00000000-0000-0000-0000-0000000000d2', '00000000-0000-0000-0000-0000000000d3');

create temp table t_f (k text, v text);
grant all on t_f to public;
insert into t_f select 'adm', id::text from public.profiles where auth_user_id = '00000000-0000-0000-0000-0000000000d1';
insert into t_f select 'agt', id::text from public.profiles where auth_user_id = '00000000-0000-0000-0000-0000000000d2';
insert into t_f select 'two', id::text from public.profiles where auth_user_id = '00000000-0000-0000-0000-0000000000d3';

select pg_temp.as_user('00000000-0000-0000-0000-0000000000d1');
select api.users_create('Pend', 'FourF', 'pend4f@outside.test', 'agent', 'zpd');
insert into t_f select 'pend', id::text from public.profiles where email = 'pend4f@outside.test';
insert into t_f select 'r1', api.referral_create(jsonb_build_object('source', 'email', 'receivedAt', '2030-03-10T01:00:00Z', 'patientFirstName', 'One', 'patientLastName', 'Zzdel')) ->> 'id';
select pg_temp.as_owner();
update public.referrals set assigned_to = (select v from t_f where k = 'two')::uuid where id = (select v from t_f where k = 'r1')::uuid;

select pg_temp.as_user('00000000-0000-0000-0000-0000000000d2');
select pg_temp.expect_error($$select api.user_delete((select v from t_f where k = 'pend')::uuid)$$, '42501', '1.1 an agent cannot delete a user');
select pg_temp.expect_error($$select api.user_delete_check((select v from t_f where k = 'pend')::uuid)$$, '42501', '1.2 an agent cannot read the check');

select pg_temp.as_user('00000000-0000-0000-0000-0000000000d1');
select pg_temp.check_true(api.user_delete_check((select v from t_f where k = 'two')::uuid) = 1, '2.1 the check counts the assigned referral');
select pg_temp.expect_error($$select api.user_delete((select v from t_f where k = 'two')::uuid)$$, '23503', '2.2 a linked referral blocks the delete');
select pg_temp.expect_error($$select api.user_delete((select v from t_f where k = 'adm')::uuid)$$, '42501', '2.3 you cannot delete yourself');

select pg_temp.as_owner();
update public.referrals set status = 'declined' where id = (select v from t_f where k = 'r1')::uuid;
select pg_temp.as_user('00000000-0000-0000-0000-0000000000d1');
select pg_temp.check_true(api.user_delete_check((select v from t_f where k = 'two')::uuid) = 1, '3.0 a closed referral still blocks');
select pg_temp.expect_error($$select api.user_delete((select v from t_f where k = 'two')::uuid)$$, '23503', '3.0b a closed referral blocks the delete');
select pg_temp.check_true(api.user_delete_check((select v from t_f where k = 'adm')::uuid) >= 1, '3.0c a referral someone created blocks them too');
select pg_temp.as_owner();
update public.referrals set assigned_to = null where id = (select v from t_f where k = 'r1')::uuid;
select pg_temp.as_user('00000000-0000-0000-0000-0000000000d1');
select pg_temp.check_true(api.user_delete_check((select v from t_f where k = 'two')::uuid) = 0, '3.1 nothing linked means no block');
select api.user_delete((select v from t_f where k = 'two')::uuid);
select pg_temp.as_owner();
select pg_temp.check_true(not exists (select 1 from public.profiles where id = (select v from t_f where k = 'two')::uuid), '3.2 the profile is gone');
select pg_temp.check_true(not exists (select 1 from auth.users where id = '00000000-0000-0000-0000-0000000000d3'), '3.3 the login is gone');
select pg_temp.check_true(exists (select 1 from public.referrals where id = (select v from t_f where k = 'r1')::uuid), '3.4 the referral is untouched');
select pg_temp.check_true(exists (select 1 from public.audit_log where entity_id = (select v from t_f where k = 'two') and entity_type = 'user' and summary like 'User deleted%'), '3.5 the delete is in the audit trail');

select pg_temp.as_user('00000000-0000-0000-0000-0000000000d1');
select api.user_delete((select v from t_f where k = 'pend')::uuid);
select pg_temp.as_owner();
select pg_temp.check_true(not exists (select 1 from public.profiles where email = 'pend4f@outside.test'), '4.1 a person who never registered can be deleted');
