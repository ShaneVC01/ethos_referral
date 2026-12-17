-- 0003_rls.sql
-- Access rules: the api and internal schemas, grants, Row Level Security on every table, storage policies.
-- Depends on 0001 and 0002.
--
-- Model (see supabase/README.md "Security model"):
--   * The browser can only call functions in schema api. PostgREST does not publish public at all
--     (supabase/config.jsonc: api.schemas). Edge Functions reach the database through schema internal, which
--     only service_role can use.
--   * authenticated can SELECT from tables (so SECURITY INVOKER read functions work) and nothing else.
--     No INSERT, UPDATE or DELETE grants exist, so every write goes through a SECURITY DEFINER function
--     that checks public.authorize() first. RLS still applies to every read, as the second layer.
--   * anon has no table grants and no function grants anywhere.
--   * Every policy calls (select public.authorize('permission')), so it is evaluated once per statement.

create schema if not exists api;
create schema if not exists internal;

grant usage on schema api to authenticated;
grant usage on schema internal to service_role;
grant usage on schema public to supabase_auth_admin;

-- ---------------------------------------------------------------------------
-- Stop Supabase's default grants reaching anything created from now on.
-- (The project default hands anon and authenticated full rights on every new public table and function,
-- and Postgres gives PUBLIC execute on every new function.)
-- ---------------------------------------------------------------------------
alter default privileges for role postgres revoke execute on functions from public;
alter default privileges for role postgres in schema public revoke all on tables from anon, authenticated;
alter default privileges for role postgres in schema public revoke all on sequences from anon, authenticated;
alter default privileges for role postgres in schema public revoke execute on functions from anon, authenticated;

-- Remove the same grants from everything that already exists (0001 and 0002 were created under the old defaults).
do $$
declare
  r record;
begin
  for r in
    select p.oid::regprocedure::text as sig
    from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public'
      and p.prokind in ('f', 'p')
      and not exists (select 1 from pg_depend d where d.objid = p.oid and d.deptype = 'e')
  loop
    execute format('revoke all on function %s from public, anon, authenticated', r.sig);
  end loop;
end $$;

revoke all on all tables in schema public from anon, authenticated;
revoke all on all sequences in schema public from anon, authenticated;

-- The only public function the browser role needs is the one RLS policies call.
grant execute on function public.authorize(text) to authenticated;
-- The Auth hook runs as supabase_auth_admin.
grant execute on function public.hook_before_user_created(jsonb) to supabase_auth_admin;

-- ---------------------------------------------------------------------------
-- Row Level Security on every table. Deny by default: no policy means no rows.
-- ---------------------------------------------------------------------------
do $$
declare
  t text;
begin
  for t in select tablename from pg_tables where schemaname = 'public' loop
    execute format('alter table public.%I enable row level security', t);
  end loop;
end $$;

-- SELECT policies, one per table, each keyed to a permission. No write policies exist on purpose:
-- authenticated has no write grants, and writes run in SECURITY DEFINER functions that call authorize().
do $$
declare
  m record;
begin
  for m in
    select * from (values
      -- reference data every signed in staff member needs to run the app
      ('clinics',                'lookups.view'),
      ('clinic_aliases',         'lookups.view'),
      ('orthodontists',          'lookups.view'),
      ('ortho_aliases',          'lookups.view'),
      ('clinic_roster',          'lookups.view'),
      ('staff',                  'lookups.view'),
      ('sms_templates',          'lookups.view'),
      ('notice_templates',       'lookups.view'),
      ('cadence_steps',          'lookups.view'),
      ('app_settings',           'lookups.view'),
      -- referrers and practices
      ('practices',              'referrer.view'),
      ('referrers',              'referrer.view'),
      ('referrer_history',       'referrer.view'),
      -- the working tables
      ('referrals',              'referral.view'),
      ('contact_attempts',       'referral.view'),
      ('sms_messages',           'referral.view'),
      ('attachments',            'referral.view'),
      ('referrer_notifications', 'referral.view'),
      -- admin areas
      ('import_batches',         'import.run'),
      ('import_rows',            'import.run'),
      ('audit_log',              'audit.view')
    ) as v(tbl, perm)
  loop
    execute format('grant select on public.%I to authenticated', m.tbl);
    execute format(
      'create policy %I on public.%I for select to authenticated using ((select public.authorize(%L)))',
      'select_' || m.tbl, m.tbl, m.perm
    );
  end loop;
end $$;

-- A person can always read their own profile. Administrators can read every profile.
grant select on public.profiles to authenticated;
create policy select_profiles on public.profiles for select to authenticated
  using (id = (select auth.uid()) or (select public.authorize('users.manage')));

-- The role and permission catalogue is readable by those who manage users or roles.
grant select on public.roles, public.permissions, public.role_permissions to authenticated;
create policy select_roles on public.roles for select to authenticated
  using ((select public.authorize('users.manage')) or (select public.authorize('roles.manage')));
create policy select_permissions on public.permissions for select to authenticated
  using ((select public.authorize('users.manage')) or (select public.authorize('roles.manage')));
create policy select_role_permissions on public.role_permissions for select to authenticated
  using ((select public.authorize('users.manage')) or (select public.authorize('roles.manage')));

-- reference_counters: RLS on, no policy, no grant. Only next_reference_number() touches it.

-- ---------------------------------------------------------------------------
-- The audit log is append only. Nobody, including the service role and the table owner, can change or
-- delete a row, or truncate the table, without first disabling these triggers on purpose.
-- ---------------------------------------------------------------------------
create or replace function audit_log_immutable()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  raise exception 'The audit log cannot be changed.' using errcode = '42501';
end;
$$;
revoke all on function public.audit_log_immutable() from public, anon, authenticated;

create trigger audit_log_no_change
  before update or delete on audit_log
  for each row execute function audit_log_immutable();
create trigger audit_log_no_truncate
  before truncate on audit_log
  for each statement execute function audit_log_immutable();

-- ---------------------------------------------------------------------------
-- Storage: private bucket for referral attachments (2 MB per file, pdf, jpeg, png).
-- Object path convention: <referral_id>/<uuid>. Reads need referral.view, writes need attachment.manage.
-- Downloads use short lived signed URLs created in the app.
-- ---------------------------------------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('referral-attachments', 'referral-attachments', false, 2097152, array['application/pdf', 'image/jpeg', 'image/png'])
on conflict (id) do nothing;

create policy attachments_select on storage.objects for select to authenticated
  using (bucket_id = 'referral-attachments' and (select public.authorize('referral.view')));

create policy attachments_insert on storage.objects for insert to authenticated
  with check (
    bucket_id = 'referral-attachments'
    and (select public.authorize('attachment.manage'))
    and (storage.foldername(name))[1] ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
  );

create policy attachments_delete on storage.objects for delete to authenticated
  using (bucket_id = 'referral-attachments' and (select public.authorize('attachment.manage')));

-- ---------------------------------------------------------------------------
-- Cap how long one request from a signed in user may run.
-- ---------------------------------------------------------------------------
alter role authenticated set statement_timeout = '15s';
