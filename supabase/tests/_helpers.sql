-- _helpers.sql
-- Shared by every test file. scripts/db-test.mjs puts this first. Not a test itself.
--
-- All tests run inside ONE transaction that always rolls back (see scripts/db-test.mjs), so fixture rows, role
-- changes and anything else a test does vanish with it. Nothing is ever written to the database.

create temp table t_log (n serial, msg text);
create temp table t_vars (k text primary key, v bigint);
-- The helpers log while a test is impersonating authenticated or anon, so those roles must be able to write.
grant all on t_log, t_vars to public;
grant all on sequence t_log_n_seq to public;

create function pg_temp.check_true(p_ok boolean, p_msg text) returns void language plpgsql as $$
begin
  if p_ok is not true then raise exception 'FAILED: %', p_msg; end if;
  insert into t_log (msg) values (p_msg);
end $$;

-- Run a statement and require it to fail with the given SQLSTATE.
create function pg_temp.expect_error(p_sql text, p_state text, p_msg text) returns void language plpgsql as $$
declare v_state text;
begin
  begin
    execute p_sql;
  exception when others then
    get stacked diagnostics v_state = returned_sqlstate;
    if v_state <> p_state then
      raise exception 'FAILED: % (expected SQLSTATE %, got % : %)', p_msg, p_state, v_state, sqlerrm;
    end if;
    insert into t_log (msg) values (p_msg);
    return;
  end;
  raise exception 'FAILED: % (the statement succeeded but should have failed with %)', p_msg, p_state;
end $$;

-- Act as a signed in user, as the signed out role, or as the table owner again.
create function pg_temp.as_user(p_uid uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', json_build_object('sub', p_uid, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', p_uid::text, true);
  execute 'set local role authenticated';
end $$;

create function pg_temp.as_anon() returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', '{"role":"anon"}', true);
  perform set_config('request.jwt.claim.sub', '', true);
  execute 'set local role anon';
end $$;

create function pg_temp.as_owner() returns void language plpgsql as $$
begin
  execute 'reset role';
  perform set_config('request.jwt.claims', '', true);
  perform set_config('request.jwt.claim.sub', '', true);
end $$;

-- Migration 0003 removes the default PUBLIC execute on new functions, so the helpers need explicit grants.
grant execute on function pg_temp.check_true(boolean, text), pg_temp.expect_error(text, text, text),
  pg_temp.as_user(uuid), pg_temp.as_anon(), pg_temp.as_owner() to public;

-- Role management (migration 0014) lets an administrator edit what Manager and Agent may do, live. Tests must not
-- depend on those edits, so inside this rolled back transaction put both roles back to the shipped defaults.
-- Keep these lists in step with 0004_reference_data.sql (npm run check:permissions compares them).
delete from public.role_permissions where role_key in ('agent', 'manager');

insert into public.role_permissions (role_key, permission_key)
select 'agent', k from unnest(array[
  'referral.view', 'referral.create', 'referral.edit', 'referral.batch', 'contact.log',
  'sms.send', 'sms.review', 'notice.manage', 'attachment.manage',
  'referrer.view', 'referrer.create', 'referrer.edit', 'practice.edit',
  'audit.view', 'lookups.view'
]) as k;

insert into public.role_permissions (role_key, permission_key)
select 'manager', k from unnest(array[
  'referral.view', 'referral.create', 'referral.edit', 'referral.batch', 'contact.log',
  'sms.send', 'sms.review', 'notice.manage', 'attachment.manage',
  'referrer.view', 'referrer.create', 'referrer.edit', 'practice.edit',
  'audit.view', 'lookups.view',
  'dashboard.view', 'referrer.deactivate', 'lookups.edit', 'templates.edit', 'cadence.edit',
  'settings.edit', 'import.run', 'staff.edit'
]) as k;
