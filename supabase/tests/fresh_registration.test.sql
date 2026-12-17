-- fresh_registration.test.sql
-- Proves the first user rule. Only valid while NO ONE has registered (bootstrap_completed is false), so it runs
-- when scripts/db-test.mjs applies the migrations, or with --fresh before the first real registration.
-- Once the real first user exists this file is skipped. The checks in phase1_access.test.sql cover everything else.

-- ---------------------------------------------------------------------------
-- 0. Starting state
-- ---------------------------------------------------------------------------
select pg_temp.check_true((select count(*) from public.profiles where auth_user_id is not null) = 0, '0.1 no profile has a login before the first registration');
select pg_temp.check_true(not (select bootstrap_completed from public.app_settings where id = 'default'), '0.2 bootstrap_completed starts false');
select pg_temp.check_true(public.hook_before_user_created('{"user":{"email":"anyone@anywhere.test"}}'::jsonb) = '{}'::jsonb, '0.3 hook allows any domain before the first user');

-- ---------------------------------------------------------------------------
-- 1. Registration
-- ---------------------------------------------------------------------------
insert into auth.users (id, email, raw_user_meta_data)
values ('00000000-0000-0000-0000-0000000000a1', 'first.admin@outside.test', '{"full_name":"Alex Admin"}');

select pg_temp.check_true((select role_key from public.profiles where auth_user_id = '00000000-0000-0000-0000-0000000000a1') = 'admin', '1.1 first user, from any domain, becomes admin');
select pg_temp.check_true((select bootstrap_completed from public.app_settings where id = 'default'), '1.2 first user sets bootstrap_completed');
select pg_temp.check_true((select initials from public.profiles where auth_user_id = '00000000-0000-0000-0000-0000000000a1') = 'AA', '1.3 first user gets a profile with initials AA');
select pg_temp.check_true((select count(*) from public.audit_log where action = 'user_registered') = 1, '1.4 registration is audited');

select pg_temp.check_true((public.hook_before_user_created('{"user":{"email":"x@evil.test"}}'::jsonb) -> 'error' ->> 'http_code') = '403', '1.5 hook refuses a wrong domain after the first user');
select pg_temp.check_true(public.hook_before_user_created('{"user":{"email":"Bea@EthosOrthodontics.com.au"}}'::jsonb) = '{}'::jsonb, '1.6 hook allows the Ethos domain, any case');
select pg_temp.check_true((public.hook_before_user_created('{"user":{"email":"x@evil-ethosorthodontics.com.au"}}'::jsonb) -> 'error' ->> 'http_code') = '403', '1.7 hook refuses a look alike domain');
select pg_temp.check_true((public.hook_before_user_created('{"user":{"email":"x@sub.ethosorthodontics.com.au"}}'::jsonb) -> 'error' ->> 'http_code') = '403', '1.8 hook refuses a subdomain');

select pg_temp.expect_error(
  $$insert into auth.users (id, email, raw_user_meta_data) values ('00000000-0000-0000-0000-0000000000a3', 'outsider@gmail.test', '{"full_name":"Out Sider"}')$$,
  '42501', '1.9 trigger refuses a wrong domain signup (the hard guarantee)');
select pg_temp.check_true((select count(*) from public.profiles where auth_user_id is not null) = 1, '1.10 the refused signup left no profile behind');

insert into auth.users (id, email, raw_user_meta_data)
values ('00000000-0000-0000-0000-0000000000a2', 'bea@ethosorthodontics.com.au', '{"full_name":"Bea Agent"}');
select pg_temp.check_true((select role_key from public.profiles where auth_user_id = '00000000-0000-0000-0000-0000000000a2') = 'agent', '1.11 an Ethos domain user becomes agent');

insert into auth.users (id, email, raw_user_meta_data)
values ('00000000-0000-0000-0000-0000000000a4', 'alan.archer@ethosorthodontics.com.au', '{"full_name":"Alan Archer"}');
select pg_temp.check_true((select count(distinct initials) from public.profiles where auth_user_id in ('00000000-0000-0000-0000-0000000000a1','00000000-0000-0000-0000-0000000000a4')) = 2, '1.12 two people with the same initials get different initials');
select pg_temp.check_true((select bool_and(s.initials ~ '^[A-Z]+$') from public.staff s), '1.13 every initials value is letters only');

-- The flag, not "profiles is empty", decides. Even with every profile gone the any domain rule stays closed.
-- (The guard is switched off only to remove these fixtures, inside the rolled back transaction. A profile outlives its
-- auth user, so the fixture profiles are deleted first, which also frees the emails and ids for the next test file.)
alter table public.profiles disable trigger profiles_guard;
delete from public.profiles where auth_user_id in (
  '00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000a2', '00000000-0000-0000-0000-0000000000a4');
delete from auth.users where id in (
  '00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000a2', '00000000-0000-0000-0000-0000000000a4');
alter table public.profiles enable trigger profiles_guard;
select pg_temp.check_true((select count(*) from public.profiles where auth_user_id is not null) = 0, '1.14 the fixtures are gone and no profile has a login again');
select pg_temp.check_true(public.registration_refusal('late@outside.test') is not null, '1.15 the any domain rule cannot re-arm when the logins are gone');
