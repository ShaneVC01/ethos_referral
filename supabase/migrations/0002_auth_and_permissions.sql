-- 0002_auth_and_permissions.sql
-- Roles, permissions, login profiles, the single permission function, and the registration rules.
-- Depends on 0001_schema.sql.
--
-- Design:
--   roles, permissions and role_permissions are data. Adding a role or moving a permission needs no code change.
--   public.authorize(permission) is the ONE function that answers "may this person do this". Every RLS
--   policy and every write function calls it. A deactivated user gets false at once, even with a live token.
--   Registration: the first user, from any domain, becomes admin. After that only the allowed domain.

-- ---------------------------------------------------------------------------
-- Roles and permissions (data)
-- ---------------------------------------------------------------------------
create table roles (
  key text primary key check (key ~ '^[a-z][a-z0-9_]*$'),
  label text not null,
  description text,
  is_system boolean not null default false,   -- system roles cannot be deleted
  sort smallint not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger roles_updated_at before update on roles for each row execute function set_updated_at();

create table permissions (
  key text primary key check (key ~ '^[a-z_]+\.[a-z_]+$'),   -- area.action, e.g. referral.edit
  label text not null,
  category text not null,
  description text
);

create table role_permissions (
  role_key text not null references roles (key) on delete cascade,
  permission_key text not null references permissions (key) on delete cascade,
  primary key (role_key, permission_key)
);
create index role_permissions_permission on role_permissions (permission_key);

-- ---------------------------------------------------------------------------
-- Profiles: one per Supabase Auth user. The single source of a user's role.
-- ---------------------------------------------------------------------------
create type profile_status as enum ('active', 'deactivated');

create table profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  email text not null,
  role_key text not null references roles (key),
  staff_id uuid unique references staff (id) on delete set null,
  status profile_status not null default 'active',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create unique index profiles_email_lower on profiles (lower(email));
create index profiles_role on profiles (role_key);
create trigger profiles_updated_at before update on profiles for each row execute function set_updated_at();

-- ---------------------------------------------------------------------------
-- The permission function. Stable and security definer so policies can call it without
-- granting read access to profiles or role_permissions. Callers wrap it as (select public.authorize('x'))
-- so Postgres evaluates it once per statement, not once per row.
-- ---------------------------------------------------------------------------
create or replace function authorize(p_permission text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.profiles p
    join public.role_permissions rp on rp.role_key = p.role_key
    where p.id = (select auth.uid())
      and p.status = 'active'
      and rp.permission_key = p_permission
  );
$$;

-- Raises a plain language error (SQLSTATE 42501) when the caller lacks the permission.
-- Used as the first line of every write function. Not callable by the browser.
create or replace function require_permission(p_permission text, p_message text default null)
returns void
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not public.authorize(p_permission) then
    raise exception '%', coalesce(p_message, 'You do not have permission to do that.') using errcode = '42501';
  end if;
end;
$$;

-- The caller's staff id (the actor on every write). Null when signed out, deactivated or unlinked.
create or replace function current_staff_id()
returns uuid
language sql
stable
security definer
set search_path = ''
as $$
  select p.staff_id from public.profiles p where p.id = (select auth.uid()) and p.status = 'active';
$$;

-- ---------------------------------------------------------------------------
-- Audit writer. Actor comes from the session, never from an argument.
-- Summaries are plain language and must never hold patient names or old and new values.
-- ---------------------------------------------------------------------------
create or replace function write_audit(
  p_action audit_action,
  p_entity_type text,
  p_entity_id text,
  p_summary text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_staff uuid;
  v_name text;
begin
  select s.id, s.name into v_staff, v_name
  from public.profiles p
  join public.staff s on s.id = p.staff_id
  where p.id = (select auth.uid());

  insert into public.audit_log (actor_id, actor_name, action, entity_type, entity_id, summary)
  values (v_staff, coalesce(v_name, 'System'), p_action, p_entity_type, p_entity_id, p_summary);
end;
$$;

-- ---------------------------------------------------------------------------
-- Page size helper shared by every list function: 100 by default, never above 1,000 (SERVER_MAX_ROWS).
-- ---------------------------------------------------------------------------
create or replace function clamp_limit(p_limit integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  select greatest(1, least(coalesce(p_limit, 100), 1000));
$$;

-- ---------------------------------------------------------------------------
-- Staff initials for a new registrant. Letters only (the importer strips everything else), unique.
-- ---------------------------------------------------------------------------
create or replace function make_unique_initials(p_name text)
returns text
language plpgsql
set search_path = ''
as $$
declare
  v_base text;
  v_cand text;
  v_try integer := 0;
begin
  select string_agg(left(w, 1), '')
  into v_base
  from regexp_split_to_table(btrim(coalesce(p_name, '')), '\s+') as w
  where w ~ '^[A-Za-z]';

  v_base := left(upper(regexp_replace(coalesce(v_base, ''), '[^A-Za-z]', '', 'g')), 4);
  if v_base = '' then v_base := 'U'; end if;

  v_cand := v_base;
  while exists (select 1 from public.staff s where s.initials = v_cand) loop
    v_try := v_try + 1;
    if v_try <= 26 then
      v_cand := v_base || chr(64 + v_try);                 -- JMA, JMB ... (never digits)
    else
      v_cand := v_base || chr(65 + (random() * 25)::integer) || chr(65 + (random() * 25)::integer);
    end if;
    exit when v_try > 200;
  end loop;
  return v_cand;
end;
$$;

-- ---------------------------------------------------------------------------
-- Registration rule, shared by the Auth hook (friendly message) and the trigger (hard guarantee).
-- Returns null when the address may register, otherwise the message to show.
-- ---------------------------------------------------------------------------
create or replace function registration_refusal(p_email text)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_domain text;
  v_boot boolean;
  v_email text := lower(btrim(coalesce(p_email, '')));
begin
  select s.allowed_email_domain, s.bootstrap_completed into v_domain, v_boot
  from public.app_settings s where s.id = 'default';

  if v_domain is null then
    return 'Registration is not available yet. Please contact your administrator.';
  end if;
  if v_email = '' or position('@' in v_email) = 0 then
    return 'A valid email address is required.';
  end if;
  if not v_boot then
    return null;                                           -- the very first user, from any domain
  end if;
  if split_part(v_email, '@', 2) <> v_domain then          -- exact match, so evil-ethos.com never passes
    return 'Registration is limited to Ethos staff. Use your @' || v_domain || ' email address.';
  end if;
  return null;
end;
$$;

-- Auth Hook (before_user_created). Runs inside the auth service before the user row exists.
-- Configured in supabase/config.jsonc. The trigger below is the guarantee if the hook is ever off.
create or replace function hook_before_user_created(event jsonb)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_refusal text;
begin
  v_refusal := public.registration_refusal(event -> 'user' ->> 'email');
  if v_refusal is not null then
    return jsonb_build_object('error', jsonb_build_object('http_code', 403, 'message', v_refusal));
  end if;
  return '{}'::jsonb;
end;
$$;

-- ---------------------------------------------------------------------------
-- Trigger on auth.users: first user becomes admin, everyone else agent, wrong domain refused.
-- An advisory lock makes two simultaneous first signups impossible. The bootstrap_completed flag
-- (not "profiles is empty") is the test, so the any-domain rule can never re-arm.
-- ---------------------------------------------------------------------------
create or replace function handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_refusal text;
  v_role text;
  v_name text;
  v_staff uuid;
  v_email text := lower(btrim(coalesce(new.email, '')));
begin
  perform pg_advisory_xact_lock(hashtextextended('ethos.registration', 0));

  v_refusal := public.registration_refusal(v_email);
  if v_refusal is not null then
    raise exception '%', v_refusal using errcode = '42501';
  end if;

  if (select s.bootstrap_completed from public.app_settings s where s.id = 'default') then
    v_role := 'agent';
  else
    v_role := 'admin';
    update public.app_settings set bootstrap_completed = true where id = 'default';
  end if;

  v_name := coalesce(nullif(btrim(new.raw_user_meta_data ->> 'full_name'), ''), split_part(v_email, '@', 1));

  insert into public.staff (initials, name)
  values (public.make_unique_initials(v_name), v_name)
  returning id into v_staff;

  insert into public.profiles (id, email, role_key, staff_id)
  values (new.id, v_email, v_role, v_staff);

  insert into public.audit_log (actor_id, actor_name, action, entity_type, entity_id, summary)
  values (v_staff, v_name, 'user_registered', 'user', new.id::text,
          case when v_role = 'admin' then 'First user registered and became administrator'
               else 'New user registered as ' || v_role end);

  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function handle_new_user();

-- Keeps profiles.email in step when a user changes their sign in email, so the unique index and the
-- Users screen never go stale. Existing users keep access after an email change (the domain rule applies
-- to registration, and an administrator can deactivate anyone).
create or replace function sync_profile_email()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.email is distinct from old.email and new.email is not null then
    update public.profiles set email = lower(btrim(new.email)) where id = new.id;
  end if;
  return new;
end;
$$;

create trigger on_auth_user_email_changed
  after update of email on auth.users
  for each row execute function sync_profile_email();

-- ---------------------------------------------------------------------------
-- Guards on profiles: nobody changes their own role or access, and an active admin always remains.
-- Fires on UPDATE and on DELETE, including the cascade from deleting an auth.users row.
-- Recovery if it ever blocks a legitimate change: see "Recovering administrator access" in supabase/README.md.
-- ---------------------------------------------------------------------------
create or replace function guard_profile_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_was_active_admin boolean := old.role_key = 'admin' and old.status = 'active';
  v_still_active_admin boolean;
begin
  if tg_op = 'UPDATE' then
    if new.role_key is not distinct from old.role_key and new.status is not distinct from old.status then
      return new;
    end if;
    -- Signed in users cannot change themselves. The service role and SQL have no auth.uid() and are not blocked.
    if (select auth.uid()) is not null and old.id = (select auth.uid()) then
      raise exception 'You cannot change your own role or access.' using errcode = '42501';
    end if;
    v_still_active_admin := new.role_key = 'admin' and new.status = 'active';
  else
    v_still_active_admin := false;
  end if;

  if v_was_active_admin and not v_still_active_admin then
    if not exists (
      select 1 from public.profiles p
      where p.id <> old.id and p.role_key = 'admin' and p.status = 'active'
    ) then
      raise exception 'There must always be at least one active administrator.' using errcode = '42501';
    end if;
  end if;

  if tg_op = 'DELETE' then
    return old;
  end if;
  return new;
end;
$$;

create trigger profiles_guard
  before update or delete on profiles
  for each row execute function guard_profile_change();
