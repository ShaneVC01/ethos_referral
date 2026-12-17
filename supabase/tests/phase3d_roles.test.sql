-- phase3d_roles.test.sql
-- Role management (migration 0014). Self contained, rolled back, safe on a populated database.
-- Fixture ids end in 97, 98, 99 and f8. Role grants start from the shipped defaults (see _helpers.sql).

-- ---------------------------------------------------------------------------
-- Setup (as the table owner)
-- ---------------------------------------------------------------------------
do $$
begin
  if not (select bootstrap_completed from public.app_settings where id = 'default') then
    insert into auth.users (id, email, raw_user_meta_data)
    values ('00000000-0000-0000-0000-0000000000f8', 'founder9@fixture.test', '{"full_name":"Fixture Founder Nine"}');
  end if;
end $$;

insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-000000000097', 'zzrole.admin@ethosorthodontics.com.au', '{"full_name":"Zzrole Admin"}'),
  ('00000000-0000-0000-0000-000000000098', 'zzrole.manager@ethosorthodontics.com.au', '{"full_name":"Zzrole Manager"}'),
  ('00000000-0000-0000-0000-000000000099', 'zzrole.agent@ethosorthodontics.com.au', '{"full_name":"Zzrole Agent"}');
update public.profiles set role_key = 'admin' where auth_user_id = '00000000-0000-0000-0000-000000000097';
update public.profiles set role_key = 'manager' where auth_user_id = '00000000-0000-0000-0000-000000000098';
update public.profiles set role_key = 'agent' where auth_user_id = '00000000-0000-0000-0000-000000000099';

create function pg_temp.err_of(p_sql text) returns text language plpgsql as $$
begin
  execute p_sql;
  return null;
exception when others then
  return sqlerrm;
end $$;
grant execute on function pg_temp.err_of(text) to public;

create function pg_temp.agent_has(p_key text) returns boolean language sql stable as $$
  select exists (select 1 from public.role_permissions where role_key = 'agent' and permission_key = p_key)
$$;
grant execute on function pg_temp.agent_has(text) to public;

-- ---------------------------------------------------------------------------
-- 50. Who may read the grid and change it
-- ---------------------------------------------------------------------------
select pg_temp.as_anon();
select pg_temp.expect_error($$select api.roles_matrix()$$, '42501', '50.1 anon cannot read the role grid');
select pg_temp.expect_error($$select api.role_permissions_set('agent', array['referral.view'])$$, '42501', '50.2 anon cannot change a role');
select pg_temp.as_owner();

select pg_temp.as_user('00000000-0000-0000-0000-000000000099');
select pg_temp.expect_error($$select api.roles_matrix()$$, '42501', '50.3 an agent cannot read the role grid');
select pg_temp.expect_error($$select api.role_permissions_set('agent', array['referral.view', 'users.manage'])$$, '42501', '50.4 an agent cannot give their own role more');
select pg_temp.as_owner();

select pg_temp.as_user('00000000-0000-0000-0000-000000000098');
select pg_temp.expect_error($$select api.roles_matrix()$$, '42501', '50.5 a manager cannot read the role grid by default');
select pg_temp.expect_error($$select api.role_permissions_set('agent', array['referral.view'])$$, '42501', '50.6 a manager cannot change a role by default');
select pg_temp.as_owner();

-- ---------------------------------------------------------------------------
-- 51. The grid and the catalogue
-- ---------------------------------------------------------------------------
select pg_temp.as_user('00000000-0000-0000-0000-000000000097');
select pg_temp.check_true(jsonb_array_length(api.roles_matrix() -> 'permissions') = (select count(*) from public.permissions), '51.1 the grid lists every permission');
select pg_temp.check_true(
  (select count(*) from jsonb_array_elements(api.roles_matrix() -> 'roles') r where r ->> 'key' in ('admin', 'manager', 'agent')) = 3,
  '51.2 the grid lists the three roles');
select pg_temp.check_true(
  (select jsonb_array_length(r -> 'permissions') from jsonb_array_elements(api.roles_matrix() -> 'roles') r where r ->> 'key' = 'admin')
    = (select count(*) from public.permissions),
  '51.3 the Administrator role holds every permission');
select pg_temp.check_true(
  (select (r ->> 'userCount')::int from jsonb_array_elements(api.roles_matrix() -> 'roles') r where r ->> 'key' = 'agent') >= 1,
  '51.4 the grid counts active people per role');
select pg_temp.check_true((api.roles_matrix() -> 'roles' -> 0 ->> 'key') = 'admin', '51.5 roles come in their set order');
select pg_temp.as_owner();

select pg_temp.check_true(
  not exists (select 1 from public.permissions p, unnest(p.requires) r
              where r = p.key or not exists (select 1 from public.permissions q where q.key = r)),
  '51.6 every "needs" link names a real permission and never itself');
select pg_temp.check_true(
  not exists (select 1 from public.permissions where coalesce(category, '') = '' or coalesce(label, '') = '' or coalesce(description, '') = ''),
  '51.7 every permission has a label, an area and a description');
select pg_temp.check_true(
  not exists (
    select 1 from public.role_permissions rp
    join public.permissions p on p.key = rp.permission_key
    cross join lateral unnest(p.requires) as need(k)
    where not exists (select 1 from public.role_permissions x where x.role_key = rp.role_key and x.permission_key = need.k)
  ),
  '51.8 the shipped grants already satisfy every "needs" link');

-- A permission added later reaches the Administrator role without anyone remembering.
insert into public.permissions (key, label, category, description) values ('zzfixture.check', 'Fixture permission', 'Fixture', 'Fixture only');
select pg_temp.check_true(
  exists (select 1 from public.role_permissions where role_key = 'admin' and permission_key = 'zzfixture.check')
  and not exists (select 1 from public.role_permissions where role_key in ('manager', 'agent') and permission_key = 'zzfixture.check'),
  '51.9 a new permission is granted to Administrator only');
delete from public.permissions where key = 'zzfixture.check';

-- ---------------------------------------------------------------------------
-- 52. Changing a role (an administrator, acting on Agent)
-- ---------------------------------------------------------------------------
insert into t_vars (k, v) values ('audit_before', (select count(*) from public.audit_log where action = 'user_role_changed' and entity_type = 'role'));

select pg_temp.as_user('00000000-0000-0000-0000-000000000097');
select api.role_permissions_set('agent', (select array_agg(permission_key) from public.role_permissions where role_key = 'agent' and permission_key <> 'sms.send'));
select pg_temp.as_owner();

select pg_temp.check_true(not pg_temp.agent_has('sms.send') and pg_temp.agent_has('sms.review'), '52.1 only the removed permission left the role');
select pg_temp.check_true(
  (select count(*) from public.audit_log where action = 'user_role_changed' and entity_type = 'role') = (select v from t_vars where k = 'audit_before') + 1,
  '52.2 the change is audited once');
select pg_temp.check_true(
  exists (select 1 from public.audit_log where action = 'user_role_changed' and entity_type = 'role' and entity_id = 'agent'
          and summary like 'Permissions for Agent changed.%' and summary like '%Removed: Send texts.%' and summary not like '%Added:%'),
  '52.3 the audit summary says what was removed in plain words');
select pg_temp.as_user('00000000-0000-0000-0000-000000000097');
select pg_temp.check_true(
  (select (r ->> 'permissionCount')::int from jsonb_array_elements(api.roles_list() -> 'items') r where r ->> 'key' = 'agent') = 14,
  '52.4 the role list count follows the change');
select pg_temp.as_owner();

-- It takes effect on the very next request, no sign in needed.
select pg_temp.as_user('00000000-0000-0000-0000-000000000099');
select pg_temp.check_true(not public.authorize('sms.send') and public.authorize('referral.view'), '52.5 the agent loses the permission at once');
select pg_temp.check_true(not ((api.app_bootstrap() -> 'permissions') ? 'sms.send'), '52.6 bootstrap no longer lists it');
select pg_temp.as_owner();

-- Saving the same set again changes nothing and writes no second audit row.
insert into t_vars (k, v) values ('audit_mid', (select count(*) from public.audit_log where action = 'user_role_changed' and entity_type = 'role'));
select pg_temp.as_user('00000000-0000-0000-0000-000000000097');
select api.role_permissions_set('agent', (select array_agg(permission_key) from public.role_permissions where role_key = 'agent'));
select api.role_permissions_set('agent', (select array_agg(permission_key) from public.role_permissions where role_key = 'agent') || array['referral.view']);
select pg_temp.as_owner();
select pg_temp.check_true(
  (select count(*) from public.audit_log where action = 'user_role_changed' and entity_type = 'role') = (select v from t_vars where k = 'audit_mid'),
  '52.7 an unchanged save writes no audit row (duplicates in the list are ignored)');

-- Give it back.
select pg_temp.as_user('00000000-0000-0000-0000-000000000097');
select api.role_permissions_set('agent', (select array_agg(permission_key) from public.role_permissions where role_key = 'agent') || array['sms.send']);
select pg_temp.as_owner();
select pg_temp.check_true(pg_temp.agent_has('sms.send'), '52.8 the permission can be given back');
select pg_temp.check_true(
  exists (select 1 from public.audit_log where action = 'user_role_changed' and entity_type = 'role' and summary like '%Added: Send texts.%'),
  '52.9 an addition is audited too');

-- ---------------------------------------------------------------------------
-- 53. What is refused
-- ---------------------------------------------------------------------------
select pg_temp.as_user('00000000-0000-0000-0000-000000000097');
select pg_temp.expect_error($$select api.role_permissions_set('admin', array['referral.view'])$$, '42501', '53.1 the Administrator role cannot be changed');
select pg_temp.expect_error($$select api.role_permissions_set('no_such_role', array['referral.view'])$$, '22023', '53.2 an unknown role is refused');
select pg_temp.expect_error($$select api.role_permissions_set('agent', array['referral.view', 'no.such_permission'])$$, '22023', '53.3 an unknown permission is refused');
select pg_temp.expect_error($$select api.role_permissions_set('agent', null)$$, '22023', '53.4 a missing list is refused, not read as "remove everything"');
select pg_temp.expect_error($$select api.role_permissions_set('agent', array['referral.edit'])$$, '22023', '53.5 a permission without the one it needs is refused');
select pg_temp.as_owner();

select pg_temp.as_user('00000000-0000-0000-0000-000000000097');
select pg_temp.check_true(
  pg_temp.err_of($$select api.role_permissions_set('agent', array['referral.edit', 'referral.batch'])$$) = '"Edit referral details" also needs "Open the work queue and referrals".',
  '53.6 the refusal names the problem in plain words');
select pg_temp.check_true(
  pg_temp.err_of($$select api.role_permissions_set('manager', array['import.run', 'referral.view', 'lookups.view'])$$) = '"Run imports" also needs "View referrers and practices".',
  '53.7 several needs are checked, the first problem is named');
select pg_temp.as_owner();
select pg_temp.check_true(
  (select count(*) from public.role_permissions where role_key = 'agent') = 15 and (select count(*) from public.role_permissions where role_key = 'manager') = 23,
  '53.8 a refused change leaves the role exactly as it was');

-- An empty role is allowed (a role that can do nothing), and can be rebuilt.
select pg_temp.as_user('00000000-0000-0000-0000-000000000097');
select api.role_permissions_set('agent', '{}');
select pg_temp.as_owner();
select pg_temp.check_true((select count(*) from public.role_permissions where role_key = 'agent') = 0, '53.9 a role can be emptied on purpose');
select pg_temp.as_user('00000000-0000-0000-0000-000000000099');
select pg_temp.check_true(not public.authorize('referral.view'), '53.10 an emptied role sees nothing');
select pg_temp.as_owner();
select pg_temp.as_user('00000000-0000-0000-0000-000000000097');
select api.role_permissions_set('agent', array['referral.view', 'referral.create', 'referral.edit', 'referral.batch', 'contact.log',
  'sms.send', 'sms.review', 'notice.manage', 'attachment.manage', 'referrer.view', 'referrer.create', 'referrer.edit',
  'practice.edit', 'audit.view', 'lookups.view']);
select pg_temp.as_owner();
select pg_temp.check_true((select count(*) from public.role_permissions where role_key = 'agent') = 15, '53.11 the defaults can be restored');

-- ---------------------------------------------------------------------------
-- 54. A manager who has been trusted with role management (granted inside this rolled back transaction)
-- ---------------------------------------------------------------------------
insert into public.role_permissions (role_key, permission_key) values ('manager', 'roles.manage');

select pg_temp.as_user('00000000-0000-0000-0000-000000000098');
select pg_temp.check_true(jsonb_array_length(api.roles_matrix() -> 'roles') >= 3, '54.1 the grid opens for that manager');
select pg_temp.expect_error($$select api.role_permissions_set('manager', array['referral.view'])$$, '42501', '54.2 nobody edits the role they hold themselves');
select pg_temp.expect_error($$select api.role_permissions_set('admin', array['referral.view'])$$, '42501', '54.3 still not the Administrator role');
select pg_temp.expect_error(
  $$select api.role_permissions_set('agent', (select array_agg(permission_key) from public.role_permissions where role_key = 'agent') || array['users.manage'])$$,
  '42501', '54.4 a permission the caller does not hold cannot be handed out');
select api.role_permissions_set('agent', (select array_agg(permission_key) from public.role_permissions where role_key = 'agent') || array['dashboard.view']);
select pg_temp.as_owner();
select pg_temp.check_true(pg_temp.agent_has('dashboard.view') and not pg_temp.agent_has('users.manage'), '54.5 a permission the caller does hold can be handed out');

-- A deactivated administrator is refused like anyone else.
update public.profiles set status = 'deactivated' where auth_user_id = '00000000-0000-0000-0000-000000000097';
select pg_temp.as_user('00000000-0000-0000-0000-000000000097');
select pg_temp.expect_error($$select api.roles_matrix()$$, '42501', '54.6 a deactivated administrator cannot read the grid');
select pg_temp.expect_error($$select api.role_permissions_set('agent', array['referral.view'])$$, '42501', '54.7 nor change a role');
select pg_temp.as_owner();
