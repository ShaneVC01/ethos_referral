-- phase4_preload_users.test.sql
-- One people table (migration 0038): an administrator adds a person before they register, and the login attaches to
-- that profile when the email registers (no duplicate). Initials are the import and work queue key.
-- Self contained. Fixture ids f1 to f5 and initials starting Z are used by nobody else.

do $$
begin
  if not (select bootstrap_completed from public.app_settings where id = 'default') then
    insert into auth.users (id, email, raw_user_meta_data)
    values ('00000000-0000-0000-0000-0000000000f0', 'founder4@fixture.test', '{"full_name":"Fixture Founder"}');
  end if;
end $$;

insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-0000000000f1', 'adm4.fixture@ethosorthodontics.com.au', '{"full_name":"Adm Four"}'),
  ('00000000-0000-0000-0000-0000000000f5', 'agt4.fixture@ethosorthodontics.com.au', '{"full_name":"Agt Four"}');
update public.profiles set role_key = 'admin' where auth_user_id = '00000000-0000-0000-0000-0000000000f1';
update public.profiles set role_key = 'agent' where auth_user_id = '00000000-0000-0000-0000-0000000000f5';

-- ---------------------------------------------------------------------------
-- 1. Adding a person before they register
-- ---------------------------------------------------------------------------
select pg_temp.as_user('00000000-0000-0000-0000-0000000000f5');
select pg_temp.expect_error($$select api.users_create('Nope', 'Four', 'nope4@example.test', 'agent')$$, '42501', '1.1 an agent cannot add a user');
select pg_temp.as_owner();

select pg_temp.as_user('00000000-0000-0000-0000-0000000000f1');
select api.users_create('Zed', 'Preload', 'Zed.Preload4@Outside.test', 'agent', 'zpl');
select pg_temp.as_owner();

select pg_temp.check_true(
  (select count(*) from public.profiles where email = 'zed.preload4@outside.test' and auth_user_id is null
     and initials = 'ZPL' and role_key = 'agent' and status = 'active') = 1,
  '1.2 a preloaded person has a lower case email, upper case initials, no login and the chosen role');
select pg_temp.as_user('00000000-0000-0000-0000-0000000000f5');
select pg_temp.check_true(
  exists (select 1 from jsonb_array_elements(api.staff_list()) e where e ->> 'initials' = 'ZPL' and (e ->> 'active')::boolean)
  and exists (select 1 from jsonb_array_elements(api.lookups_get() -> 'staff') e where e ->> 'initials' = 'ZPL'),
  '1.3 an agent sees a person who has not registered in the staff list and lookups, under their initials');
select pg_temp.as_owner();

select pg_temp.as_user('00000000-0000-0000-0000-0000000000f1');
select pg_temp.check_true(
  (select (i ->> 'pending')::boolean from jsonb_array_elements(api.users_list('{"search":"zed.preload4"}') -> 'items') i) is true,
  '1.4 the users list marks them pending');
select pg_temp.expect_error($$select api.users_create('Dup', 'Two', 'ZED.PRELOAD4@outside.test', 'agent')$$, '23505', '1.5 the same email cannot be added twice, in any case');
select pg_temp.expect_error($$select api.users_create('Dup', 'Two', 'dup4@outside.test', 'agent', 'ZPL')$$, '23505', '1.6 initials must be unique');
select pg_temp.expect_error($$select api.users_create('Bad', 'One', 'bad4@outside.test', 'agent', '1A')$$, '22023', '1.7 initials must be letters');
select pg_temp.expect_error($$select api.users_create('Bad', 'Two', 'not an email', 'agent')$$, '22023', '1.8 the email must look like an email');
select pg_temp.expect_error($$select api.users_create('Bad', 'Three', 'bad4b@outside.test', 'no_such_role')$$, '22023', '1.9 the role must exist');
select pg_temp.expect_error($$select api.users_create('  ', 'Four', 'bad4c@outside.test', 'agent')$$, '22023', '1.10 a first name is required');
select pg_temp.as_owner();

select pg_temp.check_true(
  public.hook_before_user_created('{"user":{"email":"Zed.Preload4@outside.test"}}'::jsonb) = '{}'::jsonb
  and (public.hook_before_user_created('{"user":{"email":"stranger4@outside.test"}}'::jsonb) -> 'error' ->> 'http_code') = '403',
  '1.11 a preloaded email may register from any domain and a stranger from the same domain may not');

-- ---------------------------------------------------------------------------
-- 2. Registration attaches the login to the same profile
-- ---------------------------------------------------------------------------
insert into auth.users (id, email, raw_user_meta_data)
values ('00000000-0000-0000-0000-0000000000f2', 'ZED.preload4@outside.test', '{"full_name":"Someone Else"}');

select pg_temp.check_true(
  (select count(*) from public.profiles where lower(email) = 'zed.preload4@outside.test') = 1
  and (select auth_user_id from public.profiles where email = 'zed.preload4@outside.test') is null,
  '2.1 an unconfirmed signup does not claim the profile and creates no duplicate');

update auth.users set email_confirmed_at = now() where id = '00000000-0000-0000-0000-0000000000f2';

select pg_temp.check_true(
  (select count(*) from public.profiles where lower(email) = 'zed.preload4@outside.test') = 1
  and (select auth_user_id from public.profiles where email = 'zed.preload4@outside.test') = '00000000-0000-0000-0000-0000000000f2'
  and (select initials from public.profiles where email = 'zed.preload4@outside.test') = 'ZPL'
  and (select name from public.profiles where email = 'zed.preload4@outside.test') = 'Zed Preload',
  '2.2 confirming the email attaches the login to the one profile, keeping its name and initials');
select pg_temp.check_true(
  exists (select 1 from public.audit_log where action = 'user_registered' and summary like 'Preloaded user registered%'),
  '2.3 the claim is audited');

select pg_temp.as_user('00000000-0000-0000-0000-0000000000f2');
select pg_temp.check_true(
  (api.app_bootstrap() ->> 'state') = 'active' and (api.app_bootstrap() -> 'staff' ->> 'initials') = 'ZPL'
  and (api.app_bootstrap() -> 'role' ->> 'key') = 'agent',
  '2.4 they sign in as the preloaded person with the preloaded role');
select pg_temp.as_owner();

-- Preloaded as a manager, email already confirmed at signup: claimed straight away, role kept.
select pg_temp.as_user('00000000-0000-0000-0000-0000000000f1');
select api.users_create('Zoe', 'Manager', 'zoe.mgr4@outside.test', 'manager', 'ZZM');
select pg_temp.as_owner();
insert into auth.users (id, email, email_confirmed_at, raw_user_meta_data)
values ('00000000-0000-0000-0000-0000000000f3', 'zoe.mgr4@outside.test', now(), '{"full_name":"Zoe M"}');
select pg_temp.check_true(
  (select count(*) from public.profiles where email = 'zoe.mgr4@outside.test') = 1
  and (select role_key from public.profiles where auth_user_id = '00000000-0000-0000-0000-0000000000f3') = 'manager',
  '2.5 a confirmed signup claims at once and keeps the preloaded role');

-- Nobody was waiting for this address: a new profile, as an agent, with initials made from the name.
insert into auth.users (id, email, raw_user_meta_data)
values ('00000000-0000-0000-0000-0000000000f4', 'zara.unknown4@ethosorthodontics.com.au', '{"full_name":"Zara Unknown"}');
select pg_temp.check_true(
  (select role_key from public.profiles where auth_user_id = '00000000-0000-0000-0000-0000000000f4') = 'agent'
  and (select initials from public.profiles where auth_user_id = '00000000-0000-0000-0000-0000000000f4') ~ '^ZU[A-Z]?$',
  '2.6 an unknown email registers as a new agent with initials from the name');

-- ---------------------------------------------------------------------------
-- 3. Editing people
-- ---------------------------------------------------------------------------
insert into public.profiles (initials, name) values ('ZQP', 'Zq Tracker');   -- a tracker person with no email

select pg_temp.as_user('00000000-0000-0000-0000-0000000000f1');
select api.users_update((select id from public.profiles where initials = 'ZQP'), '{"email":"Zq.Tracker4@outside.test"}'::jsonb);
select pg_temp.as_owner();
select pg_temp.check_true((select email from public.profiles where initials = 'ZQP') = 'zq.tracker4@outside.test', '3.1 a tracker person with no email gets one, lower cased');

select pg_temp.as_user('00000000-0000-0000-0000-0000000000f1');
select api.users_update((select id from public.profiles where initials = 'ZQP'), '{"firstName":"Zq","lastName":"Renamed","initials":"zqr"}'::jsonb);
select pg_temp.as_owner();
select pg_temp.check_true((select name from public.profiles where initials = 'ZQR') = 'Zq Renamed', '3.2 name and initials can be edited');
select pg_temp.check_true((select first_name || '|' || last_name from public.profiles where initials = 'ZQR') = 'Zq|Renamed', '3.2b the first and last name are stored separately');

select pg_temp.as_user('00000000-0000-0000-0000-0000000000f1');
select pg_temp.expect_error(
  format($f$select api.users_update(%L::uuid, '{"email":"changed4@outside.test"}'::jsonb)$f$, (select id from public.profiles where auth_user_id = '00000000-0000-0000-0000-0000000000f2')),
  '22023', '3.3 the email of someone who has registered cannot be edited');
select pg_temp.expect_error(
  format($f$select api.users_update(%L::uuid, '{"initials":"ZPL"}'::jsonb)$f$, (select id from public.profiles where initials = 'ZQR')),
  '23505', '3.4 initials cannot be changed to ones already used');
select pg_temp.expect_error(
  $f$select api.users_update('00000000-0000-0000-0000-00000000dead', '{"firstName":"X"}'::jsonb)$f$, 'P0002', '3.5 an unknown person is not found');
select pg_temp.as_owner();

-- ---------------------------------------------------------------------------
-- 4. Deactivating someone who has not registered, and history staying attached to the profile id
-- ---------------------------------------------------------------------------
select pg_temp.as_user('00000000-0000-0000-0000-0000000000f1');
select pg_temp.check_true(
  api.user_set_status((select id from public.profiles where initials = 'ZQR'), 'deactivated') is null,
  '4.1 deactivating a pending person works and there is no login to block');
select pg_temp.check_true(
  api.user_set_status((select id from public.profiles where auth_user_id = '00000000-0000-0000-0000-0000000000f2'), 'deactivated')
    = '00000000-0000-0000-0000-0000000000f2'::uuid,
  '4.2 deactivating a registered person returns their login id for the Edge Function');
select pg_temp.as_owner();
select pg_temp.check_true(not (select active from public.staff where initials = 'ZQR'), '4.3 a deactivated person is inactive in the staff list');

-- Deleting a login keeps the person and everything recorded against them (a non admin here).
delete from auth.users where id = '00000000-0000-0000-0000-0000000000f4';
select pg_temp.check_true(
  (select count(*) from public.profiles where initials ~ '^ZU[A-Z]?$' and auth_user_id is null and status = 'deactivated') = 1,
  '4.4 removing an auth user leaves the profile in place, with no login, deactivated');
select pg_temp.check_true(
  (public.hook_before_user_created('{"user":{"email":"zara.unknown4@ethosorthodontics.com.au"}}'::jsonb) = '{}'::jsonb)
  and (public.hook_before_user_created('{"user":{"email":"zed.preload4@outside.test"}}'::jsonb) -> 'error' ->> 'http_code') = '403',
  '4.4b a removed login gets no preload bypass: an outside domain is refused again');
-- Registering again lands on the same profile, still deactivated, with the old initials.
insert into auth.users (id, email, email_confirmed_at, raw_user_meta_data)
values ('00000000-0000-0000-0000-0000000000f6', 'zara.unknown4@ethosorthodontics.com.au', now(), '{"full_name":"Zara Unknown"}');
select pg_temp.check_true(
  (select status from public.profiles where auth_user_id = '00000000-0000-0000-0000-0000000000f6') = 'deactivated'
  and (select count(*) from public.profiles where email = 'zara.unknown4@ethosorthodontics.com.au') = 1,
  '4.4c a returning login lands on the one profile, deactivated until an administrator reactivates it');

-- Names are checked in a registered profile list too
select pg_temp.as_user('00000000-0000-0000-0000-0000000000f1');
select pg_temp.check_true(
  (select count(*) from jsonb_array_elements(api.users_list('{"search":"zoe.mgr4"}') -> 'items') i where (i ->> 'pending')::boolean = false) = 1,
  '4.5 a registered person is not pending');
select pg_temp.as_owner();

-- ---------------------------------------------------------------------------
-- 5. First and last name are stored separately, and the combined name follows them (migration 0039)
-- ---------------------------------------------------------------------------
select pg_temp.check_true(
  (select first_name || '|' || last_name || '|' || name from public.profiles where auth_user_id = '00000000-0000-0000-0000-0000000000f1') = 'Adm|Four|Adm Four',
  '5.1 a registered person is split from the name given at sign up: first word is the first name, the rest the last name');

select pg_temp.as_user('00000000-0000-0000-0000-0000000000f1');
select api.users_update((select id from public.profiles where initials = 'ZZM'), '{"firstName":"Zoey","lastName":"Mc Manager"}'::jsonb);
select pg_temp.as_owner();
select pg_temp.check_true(
  (select first_name || '|' || last_name || '|' || name from public.profiles where initials = 'ZZM') = 'Zoey|Mc Manager|Zoey Mc Manager',
  '5.2 first and last name are edited separately and the combined name follows');

update public.profiles set name = 'Only Legacy Writer' where initials = 'ZZM';
select pg_temp.check_true(
  (select first_name || '|' || last_name from public.profiles where initials = 'ZZM') = 'Only|Legacy Writer',
  '5.3 a writer that only sets the full name is split into first and last');

select pg_temp.as_user('00000000-0000-0000-0000-0000000000f1');
select pg_temp.expect_error(
  format($f$select api.users_update(%L::uuid, '{"firstName":" "}'::jsonb)$f$, (select id from public.profiles where initials = 'ZZM')),
  '22023', '5.4 a first name cannot be emptied');
select pg_temp.as_owner();

select pg_temp.check_true(
  (select first_name || '|' || last_name from public.profiles where initials = 'ZPL') = 'Zed|Preload',
  '5.5 users_create stores the first and last name as given');

-- ---------------------------------------------------------------------------
-- 6. SMS merge fields: referrer title, referrer last name and the sender's first name
-- ---------------------------------------------------------------------------
select pg_temp.check_true(
  public.render_sms_body('Dear {referrerTitle} {referrerLastName}, from {userFirstName}.', '{"referrerTitle":"Dr","referrerLastName":"Smith","userFirstName":"Alex"}'::jsonb)
    = 'Dear Dr Smith, from Alex.',
  '6.1 the three new merge fields are rendered');
select pg_temp.check_true(
  public.render_sms_body('Dear {referrerTitle} {referrerLastName}, from {userFirstName}.', '{"referrerLastName":"Smith"}'::jsonb)
    = 'Dear Smith, from.',
  '6.2 a missing title or sender name leaves no gap');

insert into public.referrers (id, title, first_name, last_name, type, segment) values ('R9999041', 'Dr', 'Rita', 'Zzfour', 'GP', 'Core');
-- sms_merge_values is internal (no one signed in can call it). Open it for this rolled back transaction only, to check it as a signed in sender.
grant execute on function public.sms_merge_values(uuid) to authenticated;
create temp table t_ref4 (id uuid);
grant all on t_ref4 to public;
select pg_temp.as_user('00000000-0000-0000-0000-0000000000f1');
insert into t_ref4 select (api.referral_create(jsonb_build_object('source', 'email', 'receivedAt', '2030-03-10T01:00:00Z',
  'patientFirstName', 'Ava', 'patientLastName', 'Zzfourpat', 'referrerId', 'R9999041')) ->> 'id')::uuid;
select pg_temp.check_true(
  (public.sms_merge_values((select id from t_ref4)::uuid) ->> 'referrerTitle') = 'Dr'
  and (public.sms_merge_values((select id from t_ref4)::uuid) ->> 'referrerLastName') = 'Zzfour'
  and (public.sms_merge_values((select id from t_ref4)::uuid) ->> 'userFirstName') = 'Adm',
  '6.4 merge values carry the referrer title, referrer last name and the signed in user first name');
select pg_temp.as_owner();
select pg_temp.check_true(
  (public.sms_merge_values((select id from t_ref4)::uuid) ->> 'userFirstName') = '',
  '6.5 with nobody signed in the sender first name is empty');
