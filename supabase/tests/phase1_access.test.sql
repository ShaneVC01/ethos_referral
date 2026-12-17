-- phase1_access.test.sql
-- Access tests: the permission function, guards, RLS, API privileges and the privilege catalogue.
-- Self contained: it builds its own fixture users, so it runs on an empty or a populated database.
-- Rerun it (node scripts/db-test.mjs --no-migrations) after every migration. A failed check names itself.
-- See scripts/db-test.mjs for why nothing is ever written.

-- ---------------------------------------------------------------------------
-- Setup (as the table owner, so no auth.uid() and the guards allow it; all rolled back)
-- ---------------------------------------------------------------------------
-- If nobody has registered yet, a founder fixture spends the any domain rule first, as the real first user would.
do $$
begin
  if not (select bootstrap_completed from public.app_settings where id = 'default') then
    insert into auth.users (id, email, raw_user_meta_data)
    values ('00000000-0000-0000-0000-0000000000f0', 'founder@fixture.test', '{"full_name":"Fixture Founder"}');
  end if;
end $$;

insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-0000000000a1', 'alex.fixture@ethosorthodontics.com.au', '{"full_name":"Alex Fixture"}'),
  ('00000000-0000-0000-0000-0000000000a2', 'bea.fixture@ethosorthodontics.com.au', '{"full_name":"Bea Fixture"}'),
  ('00000000-0000-0000-0000-0000000000a4', 'alan.fixture@ethosorthodontics.com.au', '{"full_name":"Alan Fixture"}');

-- a1 admin, a2 agent, a4 agent. Other real users, if any, are left as they are.
update public.profiles set role_key = 'admin' where auth_user_id = '00000000-0000-0000-0000-0000000000a1';
update public.profiles set role_key = 'agent' where auth_user_id in ('00000000-0000-0000-0000-0000000000a2', '00000000-0000-0000-0000-0000000000a4');

insert into public.clinics (code, name) values ('TST', 'Test Clinic');
insert into public.import_batches (file_name) values ('test.xlsx');
insert into public.profiles (initials, name) values ('ZQT', 'Fixture Tracker');

insert into t_vars (k, v) values ('profiles', (select count(*) from public.profiles));

-- ---------------------------------------------------------------------------
-- 2. The permission function
-- ---------------------------------------------------------------------------
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a1');
select pg_temp.check_true(public.authorize('users.manage'), '2.1 admin holds users.manage');
select pg_temp.check_true(public.authorize('dashboard.view'), '2.2 admin holds dashboard.view');
select pg_temp.check_true(not public.authorize('no.such_permission'), '2.3 an unknown permission is refused');
select pg_temp.as_owner();

select pg_temp.as_user('00000000-0000-0000-0000-0000000000a2');
select pg_temp.check_true(public.authorize('referral.view'), '2.4 agent holds referral.view');
select pg_temp.check_true(not public.authorize('users.manage'), '2.5 agent does not hold users.manage');
select pg_temp.check_true(not public.authorize('dashboard.view'), '2.6 agent does not hold dashboard.view');
select pg_temp.check_true(not public.authorize('import.run'), '2.7 agent does not hold import.run');
select pg_temp.as_owner();

select pg_temp.as_anon();
select pg_temp.expect_error($$select public.authorize('referral.view')$$, '42501', '2.8 anon cannot even call authorize');
select pg_temp.as_owner();

select pg_temp.check_true(
  not exists (select 1 from public.role_permissions where role_key = 'manager' and permission_key in ('users.manage', 'roles.manage', 'referral.export'))
  and (select count(*) from public.role_permissions where role_key = 'manager') = (select count(*) from public.permissions) - 3,
  '2.9 manager holds every permission except users.manage, roles.manage and referral.export');
select pg_temp.check_true(
  (select count(*) from public.role_permissions where role_key = 'admin') = (select count(*) from public.permissions),
  '2.10 admin holds every permission');

-- ---------------------------------------------------------------------------
-- 3. Row Level Security and table privileges
-- ---------------------------------------------------------------------------
select pg_temp.as_anon();
select pg_temp.expect_error($$select * from public.clinics$$, '42501', '3.1 anon cannot read clinics');
select pg_temp.expect_error($$select * from public.referrals$$, '42501', '3.2 anon cannot read referrals');
select pg_temp.expect_error($$select * from public.profiles$$, '42501', '3.3 anon cannot read profiles');
select pg_temp.as_owner();

select pg_temp.as_user('00000000-0000-0000-0000-0000000000a2');
select pg_temp.check_true((select count(*) from public.profiles) = 1, '3.4 an agent sees only their own profile');
select pg_temp.check_true((select count(*) from public.clinics) >= 1, '3.5 an agent reads clinics (lookups.view)');
select pg_temp.check_true((select count(*) from public.import_batches) = 0, '3.6 an agent sees no import batches (RLS hides the row)');
select pg_temp.check_true((select count(*) from public.audit_log) >= 1, '3.7 an agent reads the audit log (audit.view)');
select pg_temp.expect_error($$insert into public.clinics (code, name) values ('X', 'X')$$, '42501', '3.8 an agent cannot insert a clinic directly');
select pg_temp.expect_error($$update public.app_settings set idle_lock_minutes = 5$$, '42501', '3.9 an agent cannot update settings directly');
select pg_temp.expect_error($$delete from public.staff$$, '42501', '3.10 an agent cannot delete staff directly');
select pg_temp.expect_error($$update public.profiles set role_key = 'admin' where auth_user_id = '00000000-0000-0000-0000-0000000000a2'$$, '42501', '3.11 an agent cannot promote themselves with a direct update');
select pg_temp.expect_error($$select * from public.reference_counters$$, '42501', '3.12 nobody reads the reference counter table directly');
select pg_temp.as_owner();

select pg_temp.as_user('00000000-0000-0000-0000-0000000000a1');
select pg_temp.check_true((select count(*) from public.profiles) = (select v from t_vars where k = 'profiles'), '3.13 an admin sees every profile');
select pg_temp.check_true((select count(*) from public.import_batches) >= 1, '3.14 an admin reads import batches (import.run)');
select pg_temp.expect_error($$insert into public.clinics (code, name) values ('X', 'X')$$, '42501', '3.15 even an admin has no direct write grant (writes use functions)');
select pg_temp.as_owner();

-- ---------------------------------------------------------------------------
-- 4. api functions
-- ---------------------------------------------------------------------------
select pg_temp.as_anon();
select pg_temp.expect_error($$select api.app_bootstrap()$$, '42501', '4.1 anon cannot call api.app_bootstrap');
select pg_temp.expect_error($$select api.users_list()$$, '42501', '4.2 anon cannot call api.users_list');
select pg_temp.as_owner();

select pg_temp.as_user('00000000-0000-0000-0000-0000000000a2');
select pg_temp.check_true((api.app_bootstrap() ->> 'state') = 'active', '4.3 bootstrap reports active for an agent');
select pg_temp.check_true((api.app_bootstrap() -> 'role' ->> 'key') = 'agent', '4.4 bootstrap reports the agent role');
select pg_temp.check_true(not (api.app_bootstrap() -> 'permissions') ? 'users.manage', '4.5 bootstrap does not list users.manage for an agent');
select pg_temp.check_true((api.app_bootstrap() -> 'permissions') ? 'referral.view', '4.6 bootstrap lists referral.view for an agent');
select pg_temp.expect_error($$select api.users_list()$$, '42501', '4.7 an agent cannot list users');
select pg_temp.expect_error($$select api.user_set_role((select id from public.profiles where auth_user_id = '00000000-0000-0000-0000-0000000000a4'), 'manager')$$, '42501', '4.8 an agent cannot change a role');
select pg_temp.expect_error($$select api.roles_list()$$, '42501', '4.9 an agent cannot list roles');
select pg_temp.as_owner();

select pg_temp.as_user('00000000-0000-0000-0000-0000000000a1');
select pg_temp.check_true((api.users_list() ->> 'total')::int = (select v from t_vars where k = 'profiles'), '4.10 an admin lists every user');
select pg_temp.check_true((api.users_list('{"search":"bea.fixture"}') ->> 'total')::int = 1, '4.11 user search finds one match');
select pg_temp.check_true((api.users_list('{"search":"%"}') ->> 'total')::int = 0, '4.12 a typed percent sign is matched literally');
select pg_temp.check_true(jsonb_array_length(api.users_list('{"limit":1}') -> 'items') = 1, '4.13 limit is honoured');
select pg_temp.check_true((api.users_list('{"limit":999999}') ->> 'limit')::int = 1000, '4.14 limit is capped at 1,000');
select pg_temp.expect_error($$select api.users_list('{"sort":"password; drop table staff"}')$$, '22023', '4.15 an unknown sort field is refused');
select pg_temp.check_true((api.roles_list() -> 'items' -> 0 ->> 'key') = 'admin', '4.16 an admin lists roles');

select api.user_set_role((select id from public.profiles where auth_user_id = '00000000-0000-0000-0000-0000000000a2'), 'manager');
select pg_temp.check_true((select role_key from public.profiles where auth_user_id = '00000000-0000-0000-0000-0000000000a2') = 'manager', '4.17 an admin can change another user''s role');
select pg_temp.check_true(exists (select 1 from public.audit_log where action = 'user_role_changed' and entity_id = (select id::text from public.profiles where auth_user_id = '00000000-0000-0000-0000-0000000000a2')), '4.18 the role change is audited');
select pg_temp.expect_error($$select api.user_set_role((select id from public.profiles where auth_user_id = '00000000-0000-0000-0000-0000000000a2'), 'no_such_role')$$, '22023', '4.19 an unknown role is refused');
select pg_temp.expect_error($$select api.user_set_role('00000000-0000-0000-0000-0000000000ff', 'agent')$$, 'P0002', '4.20 an unknown user is refused');
select pg_temp.expect_error($$select api.user_set_role((select id from public.profiles where auth_user_id = '00000000-0000-0000-0000-0000000000a1'), 'agent')$$, '42501', '4.21 nobody changes their own role');
select pg_temp.expect_error($$select api.user_set_status((select id from public.profiles where auth_user_id = '00000000-0000-0000-0000-0000000000a1'), 'deactivated')$$, '42501', '4.22 nobody deactivates themselves');
select pg_temp.as_owner();

select pg_temp.as_user('00000000-0000-0000-0000-0000000000a2');
select pg_temp.check_true(public.authorize('dashboard.view') and not public.authorize('users.manage'), '4.23 a manager holds dashboard.view but not users.manage');
select pg_temp.as_owner();

-- ---------------------------------------------------------------------------
-- 5. Deactivation locks a user out at once, and the last admin cannot go
-- ---------------------------------------------------------------------------
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a1');
select api.user_set_status((select id from public.profiles where auth_user_id = '00000000-0000-0000-0000-0000000000a4'), 'deactivated');
select pg_temp.as_owner();

select pg_temp.as_user('00000000-0000-0000-0000-0000000000a4');
select pg_temp.check_true(not public.authorize('referral.view'), '5.1 a deactivated user holds no permission');
select pg_temp.check_true((api.app_bootstrap() ->> 'state') = 'deactivated', '5.2 bootstrap reports deactivated');
select pg_temp.check_true((select count(*) from public.clinics) = 0, '5.3 a deactivated user reads no rows');
select pg_temp.as_owner();

-- Make a1 the only active admin (any real admins are demoted inside this rolled back transaction).
update public.profiles set role_key = 'agent'
where role_key = 'admin' and status = 'active' and auth_user_id is distinct from '00000000-0000-0000-0000-0000000000a1';

select pg_temp.expect_error($$update public.profiles set role_key = 'agent' where auth_user_id = '00000000-0000-0000-0000-0000000000a1'$$, '42501', '5.4 the last active admin cannot be demoted, even by SQL');
select pg_temp.expect_error($$update public.profiles set status = 'deactivated' where auth_user_id = '00000000-0000-0000-0000-0000000000a1'$$, '42501', '5.5 the last active admin cannot be deactivated');
select pg_temp.expect_error($$delete from public.profiles where auth_user_id = '00000000-0000-0000-0000-0000000000a1'$$, '42501', '5.6 the last active admin profile cannot be deleted');
select pg_temp.expect_error($$delete from auth.users where id = '00000000-0000-0000-0000-0000000000a1'$$, '42501', '5.7 deleting the last admin auth user is blocked (the profile would lose its login)');

-- With a second admin, the first can be demoted by SQL, and the flag stays set.
update public.profiles set role_key = 'admin' where auth_user_id = '00000000-0000-0000-0000-0000000000a2';
update public.profiles set role_key = 'agent' where auth_user_id = '00000000-0000-0000-0000-0000000000a1';
select pg_temp.check_true((select role_key from public.profiles where auth_user_id = '00000000-0000-0000-0000-0000000000a1') = 'agent', '5.8 with another admin present an admin can be demoted');
select pg_temp.check_true((select bootstrap_completed from public.app_settings where id = 'default'), '5.9 bootstrap_completed stays set');

-- ---------------------------------------------------------------------------
-- 6. Email sync (a2 is admin again)
-- ---------------------------------------------------------------------------
update auth.users set email = 'bea.renamed@ethosorthodontics.com.au' where id = '00000000-0000-0000-0000-0000000000a2';
select pg_temp.check_true((select email from public.profiles where auth_user_id = '00000000-0000-0000-0000-0000000000a2') = 'bea.renamed@ethosorthodontics.com.au', '6.5 a changed sign in email is copied to the profile');

-- ---------------------------------------------------------------------------
-- 7. The audit log is append only
-- ---------------------------------------------------------------------------
select pg_temp.expect_error($$update public.audit_log set summary = 'changed'$$, '42501', '7.1 audit rows cannot be updated, even by the table owner');
select pg_temp.expect_error($$delete from public.audit_log$$, '42501', '7.2 audit rows cannot be deleted');
select pg_temp.expect_error($$truncate public.audit_log$$, '42501', '7.3 the audit log cannot be truncated');

-- ---------------------------------------------------------------------------
-- 8. Catalogue checks: privileges, ownership, search paths, RLS, policy permission names
-- ---------------------------------------------------------------------------
select pg_temp.check_true(
  not exists (
    select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname in ('public', 'api', 'internal')
      and not exists (select 1 from pg_depend d where d.objid = p.oid and d.deptype = 'e')
      and (has_function_privilege('anon', p.oid, 'execute') or p.proacl is null
           or exists (select 1 from aclexplode(p.proacl) a where a.grantee = 0))
  ),
  '8.1 no function in public, api or internal is executable by anon or PUBLIC');

select pg_temp.check_true(
  not exists (
    select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public'
      and has_function_privilege('authenticated', p.oid, 'execute')
      and p.proname <> 'authorize'
      and not exists (select 1 from pg_depend d where d.objid = p.oid and d.deptype = 'e')
  ),
  '8.2 authenticated can execute only public.authorize among the public functions');

select pg_temp.check_true(
  not exists (
    select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'api' and not has_function_privilege('authenticated', p.oid, 'execute')
  ),
  '8.3 authenticated can execute every api function');

select pg_temp.check_true(
  not exists (
    select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'internal' and has_function_privilege('authenticated', p.oid, 'execute')
  ),
  '8.4 authenticated cannot execute any internal function');

select pg_temp.check_true(
  not exists (
    select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname in ('public', 'api', 'internal')
      and p.prosecdef
      and not exists (select 1 from unnest(coalesce(p.proconfig, '{}')) c where c like 'search_path=%')
  ),
  '8.5 every SECURITY DEFINER function has a fixed search_path');

select pg_temp.check_true(
  not exists (
    select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname in ('public', 'api', 'internal')
      and not exists (select 1 from pg_depend d where d.objid = p.oid and d.deptype = 'e')
      and not exists (select 1 from unnest(coalesce(p.proconfig, '{}')) c where c = 'search_path=""')
  ),
  '8.6 every function sets search_path to an empty path');

select pg_temp.check_true(
  not exists (select 1 from pg_class c join pg_namespace n on n.oid = c.relnamespace
              where n.nspname = 'public' and c.relkind = 'r' and not c.relrowsecurity),
  '8.7 RLS is enabled on every public table');

select pg_temp.check_true(
  not exists (select 1 from pg_class c join pg_namespace n on n.oid = c.relnamespace
              where n.nspname = 'public' and c.relkind in ('r', 'v')
                and (has_table_privilege('anon', c.oid, 'select')
                     or has_table_privilege('anon', c.oid, 'insert')
                     or has_table_privilege('anon', c.oid, 'update')
                     or has_table_privilege('anon', c.oid, 'delete'))),
  '8.8 anon has no privilege on any public table');

select pg_temp.check_true(
  not exists (select 1 from pg_class c join pg_namespace n on n.oid = c.relnamespace
              where n.nspname = 'public' and c.relkind = 'r'
                and (has_table_privilege('authenticated', c.oid, 'insert')
                     or has_table_privilege('authenticated', c.oid, 'update')
                     or has_table_privilege('authenticated', c.oid, 'delete')
                     or has_table_privilege('authenticated', c.oid, 'truncate'))),
  '8.9 authenticated has no write privilege on any public table');

select pg_temp.check_true(
  not exists (
    select 1 from pg_policies pol
    cross join lateral regexp_matches(coalesce(pol.qual, '') || ' ' || coalesce(pol.with_check, ''), 'authorize\(''([^'']+)''', 'g') as m(perm)
    where pol.schemaname in ('public', 'storage')
      and not exists (select 1 from public.permissions p where p.key = m.perm[1])
  ),
  '8.10 every permission named in a policy exists in the catalogue (no silent typos)');

select pg_temp.check_true(
  not exists (
    select 1 from pg_class c join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public' and c.relkind = 'r' and c.relname not in ('reference_counters', 'coax_locations', 'coax_enquiries', 'sms_message_events')
      and not exists (select 1 from pg_policies pol where pol.schemaname = 'public' and pol.tablename = c.relname and pol.cmd = 'SELECT')
  ),
  '8.11 every public table except the counter and the server only Coax tables (0033, RLS on, no policy) has a SELECT policy');

select pg_temp.check_true(
  not exists (select 1 from pg_policies pol where pol.schemaname = 'public' and pol.cmd <> 'SELECT'),
  '8.12 no write policy exists on public tables (writes go through functions only)');

select pg_temp.check_true(
  exists (select 1 from storage.buckets where id = 'referral-attachments' and not public and file_size_limit = 52428800),
  '8.13 the attachments bucket is private with a 50 MB limit');

-- The migrations may be applied by the CLI under a different connection role than this test uses.
select pg_temp.check_true(
  not exists (select 1 from pg_class c join pg_namespace n on n.oid = c.relnamespace
              where n.nspname in ('public', 'api', 'internal') and c.relkind in ('r', 'v', 'S') and pg_get_userbyid(c.relowner) <> 'postgres')
  and not exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
              where n.nspname in ('public', 'api', 'internal')
                and not exists (select 1 from pg_depend d where d.objid = p.oid and d.deptype = 'e')
                and pg_get_userbyid(p.proowner) <> 'postgres'),
  '8.14 every table, view, sequence and function is owned by postgres');

select pg_temp.check_true(
  has_function_privilege('supabase_auth_admin', 'public.hook_before_user_created(jsonb)', 'execute')
  and has_schema_privilege('supabase_auth_admin', 'public', 'usage'),
  '8.15 the auth service can run the before user created hook');

select pg_temp.check_true(
  not has_function_privilege('authenticated', 'public.hook_before_user_created(jsonb)', 'execute')
  and not has_function_privilege('anon', 'public.hook_before_user_created(jsonb)', 'execute'),
  '8.16 the browser roles cannot run the hook function');
