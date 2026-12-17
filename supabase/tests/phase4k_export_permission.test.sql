-- phase4k_export_permission.test.sql
-- CSV export is its own permission, referral.export (migration 0070). Self contained. Fixture ids c0 to c3, patient surname Zzexp.

do $$
begin
  if not (select bootstrap_completed from public.app_settings where id = 'default') then
    insert into auth.users (id, email, raw_user_meta_data)
    values ('00000000-0000-0000-0000-0000000000c0', 'founder4k@fixture.test', '{"full_name":"Fixture Founder"}');
  end if;
end $$;

insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-0000000000c1', 'adm4k.fixture@ethosorthodontics.com.au', '{"full_name":"Adm FourK"}'),
  ('00000000-0000-0000-0000-0000000000c2', 'mgr4k.fixture@ethosorthodontics.com.au', '{"full_name":"Mgr FourK"}'),
  ('00000000-0000-0000-0000-0000000000c3', 'agt4k.fixture@ethosorthodontics.com.au', '{"full_name":"Agt FourK"}');
update public.profiles set role_key = 'admin' where auth_user_id = '00000000-0000-0000-0000-0000000000c1';
update public.profiles set role_key = 'manager' where auth_user_id = '00000000-0000-0000-0000-0000000000c2';
update public.profiles set role_key = 'agent' where auth_user_id = '00000000-0000-0000-0000-0000000000c3';

create temp table t_k (k text, v text);
grant all on t_k to public;
create function pg_temp.breq(p_id text) returns jsonb language sql as $$
  select jsonb_build_object('selection', jsonb_build_object('kind', 'ids', 'ids', jsonb_build_array(p_id)), 'params', '{"action":"export_csv"}'::jsonb, 'dryRun', false)
$$;
grant execute on function pg_temp.breq(text) to public;

select pg_temp.as_user('00000000-0000-0000-0000-0000000000c1');
insert into t_k select 'r1', api.referral_create(jsonb_build_object('source', 'email', 'receivedAt', now()::text, 'patientFirstName', 'One', 'patientLastName', 'Zzexp', 'phone', '0412345678'))::jsonb ->> 'id';

-- 1. The catalogue and the default grants.
select pg_temp.as_owner();
select pg_temp.check_true(exists (select 1 from public.permissions where key = 'referral.export' and requires = array['referral.view']), '1.1 referral.export exists and needs referral.view');
select pg_temp.check_true(exists (select 1 from public.role_permissions where role_key = 'admin' and permission_key = 'referral.export'), '1.2 the Administrator role holds it');
select pg_temp.check_true(not exists (select 1 from public.role_permissions where role_key in ('manager', 'agent') and permission_key = 'referral.export'), '1.3 managers and agents do not hold it by default');

-- 2. The All referrals export.
select pg_temp.as_user('00000000-0000-0000-0000-0000000000c1');
select pg_temp.check_true(api.referrals_export_csv('{"search":"zzexp"}'::jsonb) like 'Reference,%', '2.1 an administrator can export');
select pg_temp.as_user('00000000-0000-0000-0000-0000000000c2');
select pg_temp.expect_error($$select api.referrals_export_csv('{"search":"zzexp"}'::jsonb)$$, '42501', '2.2 a manager cannot export');
select pg_temp.as_user('00000000-0000-0000-0000-0000000000c3');
select pg_temp.expect_error($$select api.referrals_export_csv('{"search":"zzexp"}'::jsonb)$$, '42501', '2.3 an agent cannot export');

-- 3. The batch menu export.
select pg_temp.as_user('00000000-0000-0000-0000-0000000000c3');
select pg_temp.expect_error(format($f$select api.batch_run(pg_temp.breq(%L))$f$, (select v from t_k where k = 'r1')), '42501', '3.1 an agent cannot export through a batch');
select pg_temp.as_user('00000000-0000-0000-0000-0000000000c1');
select pg_temp.check_true((api.batch_run(pg_temp.breq((select v from t_k where k = 'r1'))) ->> 'csv') like 'Reference,%', '3.2 an administrator can');

-- 4. Granting it to another role works, and the role can then export.
select api.role_permissions_set('manager', (select array_agg(permission_key) || array['referral.export'] from public.role_permissions where role_key = 'manager'));
select pg_temp.as_user('00000000-0000-0000-0000-0000000000c2');
select pg_temp.check_true(api.referrals_export_csv('{"search":"zzexp"}'::jsonb) like 'Reference,%', '4.1 a manager can export once the permission is ticked for the role');
