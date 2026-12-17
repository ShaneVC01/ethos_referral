-- 0014_role_management.sql
-- Role management: an Administrator chooses what each role may do, from Settings.
-- Depends on 0002 (roles, permissions, role_permissions, authorize) and 0004 (the catalogue).
--
-- Design:
--   * The permission keys do not change. This migration only improves how they are described and grouped
--     (label, category, description, sort) and records which permissions need another one (requires), so a role
--     can never be saved in a state that breaks a page (for example "edit a referral" without "open referrals").
--   * api.roles_matrix() reads the grid. api.role_permissions_set() replaces what one role holds.
--     Both need roles.manage (Administrators only by default).
--   * The Administrator role always holds every permission and cannot be edited, so nobody can lock the
--     organisation out of Settings. A permission added in a later migration is granted to Administrator by a
--     trigger, so that guarantee holds without anyone remembering.
--   * Nobody edits the role they hold themselves, and nobody grants a permission they do not hold themselves.
--   * Changes are audited in plain language (permission names only, no patient details).
--   * Enforcement is unchanged: public.authorize() reads role_permissions on every request, so an edit applies to
--     the very next call. A signed in screen only learns the new list when the person reloads or signs in again.

-- ---------------------------------------------------------------------------
-- Catalogue: display order and "needs" links
-- ---------------------------------------------------------------------------
alter table permissions
  add column requires text[] not null default '{}',
  add column sort smallint not null default 0;

update permissions p
set label = v.label,
    category = v.category,
    description = v.description,
    requires = v.requires,
    sort = v.sort
from (values
  ('referral.view',       'Open the work queue and referrals', 'Work queue and referrals', 'Work queue, All referrals, Do not contact and every referral record with its timeline. Most other permissions need this one.', array[]::text[], 10),
  ('contact.log',         'Process the work queue',            'Work queue and referrals', 'Log calls and texts, move a referral to its next step and mark Coax as sent.', array['referral.view'], 11),
  ('referral.create',     'Create referrals',                  'Work queue and referrals', 'The New referral button and booking at reception.', array['referral.view'], 12),
  ('referral.edit',       'Edit referral details',             'Work queue and referrals', 'Patient details, status, flags, urgent and age group.', array['referral.view'], 13),
  ('referral.batch',      'Run batch actions',                 'Work queue and referrals', 'Act on many referrals at once: send, log, assign, to call us and close.', array['referral.view'], 14),
  ('attachment.manage',   'Manage attachments',                'Work queue and referrals', 'Upload and remove files on a referral.', array['referral.view'], 15),
  ('sms.review',          'Use the inbox',                     'Messages and inbox',       'Inbox page: resolve failed texts and link replies to referrals.', array['referral.view'], 20),
  ('sms.send',            'Send texts',                        'Messages and inbox',       'Send and resend texts through Coax once texting is connected.', array['referral.view'], 21),
  ('notice.manage',       'Manage referrer notices',           'Messages and inbox',       'Referrer notices page: create, mark sent or dismiss notices to referrers.', array['referral.view'], 22),
  ('referrer.view',       'View referrers and practices',      'Referrers and practices',  'Referrers page, referral history and practices. Also used to match referrers on import.', array[]::text[], 30),
  ('referrer.create',     'Add referrers',                     'Referrers and practices',  'Add a new referrer.', array['referrer.view'], 31),
  ('referrer.edit',       'Edit referrers',                    'Referrers and practices',  'Contact details, practice, clinics, type and segment.', array['referrer.view'], 32),
  ('referrer.deactivate', 'Deactivate referrers',              'Referrers and practices',  'Switch a referrer off and back on.', array['referrer.view'], 33),
  ('practice.edit',       'Add and edit practices',            'Referrers and practices',  'Practice names, addresses and contact details.', array['referrer.view'], 34),
  ('dashboard.view',      'View the dashboard',                'Dashboard and history',    'Dashboard page: totals, funnel and workload.', array['referral.view'], 40),
  ('audit.view',          'See the activity history',          'Dashboard and history',    'Who did what and when, shown on each record. Plain language with no patient details.', array['referral.view'], 41),
  ('import.run',          'Run imports',                       'Import',                   'Import page: load a tracker file, commit it and roll a batch back.', array['referral.view', 'referrer.view'], 50),
  ('lookups.view',        'View reference data',               'Settings',                 'Read only access to clinics, orthodontists, roster, staff, templates and cadence. Most screens need it.', array[]::text[], 60),
  ('cadence.edit',        'Edit the cadence',                  'Settings',                 'Settings, Cadence: follow up timing and close rules.', array['lookups.view'], 61),
  ('templates.edit',      'Edit message wording',              'Settings',                 'Settings, SMS templates and Referrer emails.', array['lookups.view'], 62),
  ('lookups.edit',        'Edit clinics and orthodontists',    'Settings',                 'Settings, Clinics and orthodontists: names, codes, aliases and the weekly roster.', array['lookups.view'], 63),
  ('staff.edit',          'Edit staff records',                'Settings',                 'Settings, Staff: names, initials and the active flag, including people who do not sign in.', array['lookups.view'], 64),
  ('settings.edit',       'Edit general settings',             'Settings',                 'Idle lock and the queue cut over date.', array['lookups.view'], 65),
  ('users.manage',        'Manage users',                      'Security',                 'Settings, Users and roles: change a role, deactivate or reactivate an account, link to a staff record.', array[]::text[], 70),
  ('roles.manage',        'Manage roles and permissions',      'Security',                 'Settings, Roles and permissions: choose what each role can do.', array[]::text[], 71)
) as v(key, label, category, description, requires, sort)
where p.key = v.key;

-- A requirement must name a real permission, and a permission never needs itself.
do $$
begin
  if exists (
    select 1 from public.permissions p, unnest(p.requires) r
    where r = p.key or not exists (select 1 from public.permissions q where q.key = r)
  ) then
    raise exception 'A permission needs a permission that does not exist.';
  end if;
end $$;

-- ---------------------------------------------------------------------------
-- Administrator always holds every permission, including ones added later.
-- ---------------------------------------------------------------------------
create or replace function public.grant_permission_to_admin()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.role_permissions (role_key, permission_key) values ('admin', new.key)
  on conflict do nothing;
  return new;
end;
$$;
revoke all on function public.grant_permission_to_admin() from public, anon, authenticated;

create trigger permissions_grant_admin after insert on permissions
for each row execute function public.grant_permission_to_admin();

-- ---------------------------------------------------------------------------
-- api.roles_matrix: the grid. Every role with the permissions it holds, and the catalogue in display order.
-- ---------------------------------------------------------------------------
create or replace function api.roles_matrix()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public.require_permission('roles.manage');

  return jsonb_build_object(
    'roles', coalesce((
      select jsonb_agg(jsonb_build_object(
        'key', r.key,
        'label', r.label,
        'description', r.description,
        'isSystem', r.is_system,
        'userCount', (select count(*) from public.profiles p where p.role_key = r.key and p.status = 'active'),
        'permissions', coalesce((
          select jsonb_agg(rp.permission_key order by rp.permission_key)
          from public.role_permissions rp where rp.role_key = r.key
        ), '[]'::jsonb)
      ) order by r.sort, r.key)
      from public.roles r
    ), '[]'::jsonb),
    'permissions', coalesce((
      select jsonb_agg(jsonb_build_object(
        'key', p.key,
        'label', p.label,
        'category', p.category,
        'description', p.description,
        'requires', to_jsonb(p.requires)
      ) order by p.sort, p.key)
      from public.permissions p
    ), '[]'::jsonb)
  );
end;
$$;
revoke all on function api.roles_matrix() from public, anon;
grant execute on function api.roles_matrix() to authenticated;

-- ---------------------------------------------------------------------------
-- api.role_permissions_set: replace the permissions one role holds.
-- Refused: the Administrator role, the caller's own role, a permission the caller does not hold (when adding),
-- an unknown permission, and a permission without the ones it needs.
-- ---------------------------------------------------------------------------
create or replace function api.role_permissions_set(p_role text, p_permissions text[])
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_label text;
  v_caller_role text;
  v_new text[];
  v_old text[];
  v_added text[];
  v_removed text[];
  v_bad text;
  v_message text;
  v_summary text;
begin
  perform public.require_permission('roles.manage');

  select r.label into v_label from public.roles r where r.key = p_role;
  if v_label is null then
    raise exception 'Unknown role.' using errcode = '22023';
  end if;
  if p_role = 'admin' then
    raise exception 'The Administrator role always holds every permission and cannot be changed.' using errcode = '42501';
  end if;

  select p.role_key into v_caller_role from public.profiles p where p.id = (select auth.uid());
  if p_role = v_caller_role then
    raise exception 'You cannot change the role you hold yourself. Ask an administrator.' using errcode = '42501';
  end if;

  -- An empty list is a real choice (a role that can do nothing). Null is a mistake, not a choice.
  if p_permissions is null then
    raise exception 'Choose the permissions for this role.' using errcode = '22023';
  end if;

  select coalesce(array_agg(distinct u.k order by u.k), '{}') into v_new
  from unnest(p_permissions) as u(k);

  select u.k into v_bad
  from unnest(v_new) as u(k)
  where not exists (select 1 from public.permissions p where p.key = u.k)
  limit 1;
  if v_bad is not null then
    raise exception 'Unknown permission.' using errcode = '22023';
  end if;

  -- Each chosen permission must come with the ones it needs. Name the first problem in plain words.
  select '"' || p.label || '" also needs "' || string_agg(q.label, '" and "' order by q.sort) || '".'
  into v_message
  from public.permissions p
  cross join lateral (
    select r.label, r.sort from public.permissions r
    where r.key = any (p.requires) and r.key <> all (v_new)
  ) q
  where p.key = any (v_new)
  group by p.key, p.label, p.sort
  order by p.sort
  limit 1;
  if v_message is not null then
    raise exception '%', v_message using errcode = '22023';
  end if;

  select coalesce(array_agg(rp.permission_key), '{}') into v_old
  from public.role_permissions rp where rp.role_key = p_role;

  v_added := array(select unnest(v_new) except select unnest(v_old));
  v_removed := array(select unnest(v_old) except select unnest(v_new));

  if cardinality(v_added) = 0 and cardinality(v_removed) = 0 then
    return;
  end if;

  select u.k into v_bad from unnest(v_added) as u(k) where not public.authorize(u.k) limit 1;
  if v_bad is not null then
    raise exception 'You can only give a role permissions that you hold yourself.' using errcode = '42501';
  end if;

  delete from public.role_permissions rp where rp.role_key = p_role and rp.permission_key = any (v_removed);
  insert into public.role_permissions (role_key, permission_key)
  select p_role, u.k from unnest(v_added) as u(k);

  v_summary := 'Permissions for ' || v_label || ' changed.'
    || case when cardinality(v_added) > 0
         then ' Added: ' || (select string_agg(p.label, ', ' order by p.sort) from public.permissions p where p.key = any (v_added)) || '.'
         else '' end
    || case when cardinality(v_removed) > 0
         then ' Removed: ' || (select string_agg(p.label, ', ' order by p.sort) from public.permissions p where p.key = any (v_removed)) || '.'
         else '' end;

  perform public.write_audit('user_role_changed', 'role', p_role, v_summary);
end;
$$;
revoke all on function api.role_permissions_set(text, text[]) from public, anon;
grant execute on function api.role_permissions_set(text, text[]) to authenticated;
