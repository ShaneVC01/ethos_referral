-- 0038_merge_staff_into_profiles.sql
-- One table for people. The old staff table becomes profiles: it keeps its ids (every foreign key and the audit
-- history stay valid) and its initials (the key the tracker import and the work queues use to find a person).
-- A profile no longer needs a login to exist. auth_user_id is null until the person registers with the email an
-- administrator preloaded, and then the login is attached to the same profile (no duplicate).
--
-- Order: copy login data onto the staff rows, drop the old profiles table, rename staff to profiles,
-- then rewrite every function that matched profiles.id to auth.uid().

-- ---------------------------------------------------------------------------
-- 1. Extend staff with the login columns and copy the data across
-- ---------------------------------------------------------------------------
alter table public.staff
  add column auth_user_id uuid,
  add column email text,
  add column role_key text,
  add column status public.profile_status;

-- A login with no staff row (should not exist) gets one so nobody is lost.
do $$
declare
  r record;
  v_id uuid;
begin
  for r in select p.id, p.email from public.profiles p where p.staff_id is null loop
    insert into public.staff (initials, name)
    values (public.make_unique_initials(split_part(r.email, '@', 1)), split_part(r.email, '@', 1))
    returning id into v_id;
    update public.profiles set staff_id = v_id where id = r.id;
  end loop;
end $$;

update public.staff s
set auth_user_id = p.id, email = lower(p.email), role_key = p.role_key, status = p.status
from public.profiles p
where p.staff_id = s.id;

-- Tracker people who never sign in: agent, with their old active flag as the status.
update public.staff
set role_key = 'agent',
    status = (case when active then 'active' else 'deactivated' end)::public.profile_status
where role_key is null;

alter table public.staff
  alter column role_key set not null,
  alter column role_key set default 'agent',
  alter column status set not null,
  alter column status set default 'active',
  add constraint profiles_role_key_fkey foreign key (role_key) references public.roles (key),
  add constraint profiles_auth_user_id_fkey foreign key (auth_user_id) references auth.users (id) on delete set null,
  add constraint profiles_auth_user_id_key unique (auth_user_id),
  drop column active;

-- ---------------------------------------------------------------------------
-- 2. Retire the old profiles table, then rename staff into its place
-- ---------------------------------------------------------------------------
drop table public.profiles;
alter table public.staff rename to profiles;
alter trigger staff_updated_at on public.profiles rename to profiles_updated_at;

create unique index profiles_email_lower on public.profiles (lower(email)) where email is not null;
create index profiles_role on public.profiles (role_key);

comment on table public.profiles is
  'People: tracker staff, preloaded users and registered users. initials is the key the import and queues use. auth_user_id is null until the person registers.';

-- Reads go through api functions. A person reads their own row. users.manage reads every row (email included).
drop policy if exists select_staff on public.profiles;
revoke all on public.profiles from anon, authenticated;
grant select on public.profiles to authenticated;
create policy select_profiles on public.profiles for select to authenticated
  using (auth_user_id = (select auth.uid()) or (select public.authorize('users.manage')));

-- shortcut: this read only view keeps the 14 older function bodies that say public.staff working (id, initials,
-- name, active). Replace those references with public.profiles when each function is next touched, then drop the view.
-- No grants: only security definer functions read it, so it never exposes email or role.
create view public.staff as
  select id, initials, name, (status = 'active') as active from public.profiles;
revoke all on public.staff from anon, authenticated;

-- ---------------------------------------------------------------------------
-- 3. Core functions: the caller is the profile whose auth_user_id is auth.uid()
-- ---------------------------------------------------------------------------
create or replace function public.make_unique_initials(p_name text)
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
  while exists (select 1 from public.profiles p where p.initials = v_cand) loop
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

create or replace function public.authorize(p_permission text)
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
    where p.auth_user_id = (select auth.uid())
      and p.status = 'active'
      and rp.permission_key = p_permission
  );
$$;

create or replace function public.current_staff_id()
returns uuid
language sql
stable
security definer
set search_path = ''
as $$
  select p.id from public.profiles p where p.auth_user_id = (select auth.uid()) and p.status = 'active';
$$;

create or replace function public.write_audit(
  p_action public.audit_action,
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
  select p.id, p.name into v_staff, v_name
  from public.profiles p
  where p.auth_user_id = (select auth.uid());

  insert into public.audit_log (actor_id, actor_name, action, entity_type, entity_id, summary)
  values (v_staff, coalesce(v_name, 'System'), p_action, p_entity_type, p_entity_id, p_summary);
end;
$$;

create or replace function public.write_audit_many(p_action public.audit_action, p_entity_type text, p_ids uuid[], p_summary text)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_staff uuid;
  v_name text;
begin
  select p.id, p.name into v_staff, v_name
  from public.profiles p
  where p.auth_user_id = (select auth.uid());

  insert into public.audit_log (actor_id, actor_name, action, entity_type, entity_id, summary)
  select v_staff, coalesce(v_name, 'System'), p_action, p_entity_type, x::text, p_summary from unnest(p_ids) x;
end;
$$;

-- ---------------------------------------------------------------------------
-- 4. Registration. A preloaded email may register from any domain (an administrator chose it on purpose).
-- ---------------------------------------------------------------------------
create or replace function public.registration_refusal(p_email text)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_boot boolean;
  v_email text := lower(btrim(coalesce(p_email, '')));
begin
  select s.bootstrap_completed into v_boot from public.app_settings s where s.id = 'default';

  if v_email = '' or position('@' in v_email) = 0 then
    return 'A valid email address is required.';
  end if;
  if exists (select 1 from public.profiles p where lower(p.email) = v_email and p.auth_user_id is null and p.status = 'active') then
    return null;                                           -- preloaded by an administrator (a removed login is deactivated)
  end if;
  if not coalesce(v_boot, false) then
    return null;                                           -- the very first user, from any domain
  end if;
  if not exists (select 1 from public.registration_domains d where d.domain = split_part(v_email, '@', 2)) then
    return 'Registration is limited to approved email domains. Ask your administrator if yours should be added.';
  end if;
  return null;
end;
$$;

-- Attaches a login to the profile preloaded for that email. Returns the profile id, or null when none was waiting.
create or replace function public.claim_profile(p_auth uuid, p_email text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id uuid;
  v_name text;
begin
  update public.profiles
  set auth_user_id = p_auth
  where lower(email) = lower(btrim(coalesce(p_email, ''))) and auth_user_id is null
  returning id, name into v_id, v_name;

  if v_id is not null then
    insert into public.audit_log (actor_id, actor_name, action, entity_type, entity_id, summary)
    values (v_id, v_name, 'user_registered', 'user', v_id::text, 'Preloaded user registered and linked to their profile');
  end if;
  return v_id;
end;
$$;
revoke all on function public.claim_profile(uuid, text) from public, anon, authenticated;

-- Trigger on auth.users insert. A waiting profile is claimed (only once the email is confirmed, so nobody can take
-- a profile with an address they do not own). Otherwise a new profile is created: first user admin, then agent.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_refusal text;
  v_role text;
  v_name text;
  v_id uuid;
  v_email text := lower(btrim(coalesce(new.email, '')));
begin
  perform pg_advisory_xact_lock(hashtextextended('ethos.registration', 0));

  if exists (select 1 from public.profiles p where lower(p.email) = v_email and p.auth_user_id is null) then
    if new.email_confirmed_at is not null then
      perform public.claim_profile(new.id, v_email);
    end if;                                                -- otherwise handle_user_confirmed claims it later
    return new;
  end if;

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

  insert into public.profiles (auth_user_id, email, name, initials, role_key)
  values (new.id, v_email, v_name, public.make_unique_initials(v_name), v_role)
  returning id into v_id;

  insert into public.audit_log (actor_id, actor_name, action, entity_type, entity_id, summary)
  values (v_id, v_name, 'user_registered', 'user', new.id::text,
          case when v_role = 'admin' then 'First user registered and became administrator'
               else 'New user registered as ' || v_role end);

  return new;
end;
$$;

create or replace function public.handle_user_confirmed()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public.claim_profile(new.id, new.email);
  return new;
end;
$$;

create trigger on_auth_user_confirmed
  after update of email_confirmed_at on auth.users
  for each row
  when (old.email_confirmed_at is null and new.email_confirmed_at is not null)
  execute function public.handle_user_confirmed();

create or replace function public.sync_profile_email()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.email is distinct from old.email and new.email is not null then
    update public.profiles set email = lower(btrim(new.email)) where auth_user_id = new.id;
  end if;
  return new;
end;
$$;

-- Nobody changes their own role or access, and an active administrator who can sign in always remains.
-- Losing the login counts: deleting an auth user sets auth_user_id to null on its profile (the profile stays).
create or replace function public.guard_profile_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_was_active_admin boolean := old.role_key = 'admin' and old.status = 'active' and old.auth_user_id is not null;
  v_still_active_admin boolean;
begin
  if tg_op = 'UPDATE' then
    if new.role_key is not distinct from old.role_key and new.status is not distinct from old.status
       and not (old.auth_user_id is not null and new.auth_user_id is null) then
      return new;
    end if;
    if (new.role_key is distinct from old.role_key or new.status is distinct from old.status)
       and (select auth.uid()) is not null and old.auth_user_id = (select auth.uid()) then
      raise exception 'You cannot change your own role or access.' using errcode = '42501';
    end if;
    v_still_active_admin := new.role_key = 'admin' and new.status = 'active' and new.auth_user_id is not null;
  else
    v_still_active_admin := false;
  end if;

  if v_was_active_admin and not v_still_active_admin then
    if not exists (
      select 1 from public.profiles p
      where p.id <> old.id and p.role_key = 'admin' and p.status = 'active' and p.auth_user_id is not null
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
  before update or delete on public.profiles
  for each row execute function public.guard_profile_change();

-- A profile whose login was removed (auth user deleted) looks like a preloaded one: same email, no login. Without this,
-- that email could register again and quietly get the old role (even Administrator) and skip the domain check.
-- Deactivating it means a returning login lands on a deactivated profile until an administrator reactivates it.
create or replace function public.deactivate_on_login_removed()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.status := 'deactivated';
  return new;
end;
$$;

create trigger profiles_login_removed
  before update of auth_user_id on public.profiles
  for each row
  when (old.auth_user_id is not null and new.auth_user_id is null)
  execute function public.deactivate_on_login_removed();

-- ---------------------------------------------------------------------------
-- 5. API
-- ---------------------------------------------------------------------------
create or replace function api.app_bootstrap()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_profile record;
  v_perms text[];
  v_staff jsonb;
  v_settings jsonb;
begin
  if v_uid is null then
    raise exception 'You are not signed in.' using errcode = '28000';
  end if;

  select p.id, p.email, p.name, p.initials, p.role_key, p.status, r.label as role_label
  into v_profile
  from public.profiles p
  join public.roles r on r.key = p.role_key
  where p.auth_user_id = v_uid;

  if not found then
    return jsonb_build_object('state', 'no_profile');
  end if;
  if v_profile.status <> 'active' then
    return jsonb_build_object('state', 'deactivated');
  end if;

  select coalesce(array_agg(rp.permission_key order by rp.permission_key), '{}')
  into v_perms
  from public.role_permissions rp
  where rp.role_key = v_profile.role_key;

  v_staff := jsonb_build_object('id', v_profile.id, 'initials', v_profile.initials, 'name', v_profile.name);

  select jsonb_build_object(
    'idleLockMinutes', a.idle_lock_minutes,
    'demoClockEnabled', a.demo_clock_enabled,
    'clinicTimezone', a.clinic_timezone
  )
  into v_settings
  from public.app_settings a
  where a.id = 'default';

  return jsonb_build_object(
    'state', 'active',
    'user', jsonb_build_object('id', v_uid, 'email', v_profile.email),
    'role', jsonb_build_object('key', v_profile.role_key, 'label', v_profile.role_label),
    'staff', v_staff,
    'permissions', to_jsonb(v_perms),
    'settings', coalesce(v_settings, '{}'::jsonb)
  );
end;
$$;

-- Query: { search, role, status, sort, desc, offset, limit }. Sort fields: name | email | role | status | created | lastSignIn
create or replace function api.users_list(p_query jsonb default '{}'::jsonb)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_search text := nullif(btrim(p_query ->> 'search'), '');
  v_role text := nullif(p_query ->> 'role', '');
  v_status text := nullif(p_query ->> 'status', '');
  v_sort text := coalesce(nullif(p_query ->> 'sort', ''), 'name');
  v_dir text := case when coalesce((p_query ->> 'desc')::boolean, false) then 'desc' else 'asc' end;
  v_limit integer := public.clamp_limit(nullif(p_query ->> 'limit', '')::integer);
  v_offset integer := greatest(0, coalesce(nullif(p_query ->> 'offset', '')::integer, 0));
  v_order text;
  v_pattern text;
  v_result jsonb;
begin
  perform public.require_permission('users.manage');

  if v_status is not null and v_status not in ('active', 'deactivated') then
    raise exception 'Unknown status.' using errcode = '22023';
  end if;

  v_order := case v_sort
    when 'name' then 'lower(p.name)'
    when 'email' then 'lower(p.email)'
    when 'role' then 'p.role_key'
    when 'status' then 'p.status::text'
    when 'created' then 'p.created_at'
    when 'lastSignIn' then 'u.last_sign_in_at'
    else null
  end;
  if v_order is null then
    raise exception 'Unknown sort field.' using errcode = '22023';
  end if;

  v_pattern := case when v_search is null then null else '%' || public.like_escape(v_search) || '%' end;

  execute format($q$
    select jsonb_build_object(
      'items', coalesce(jsonb_agg(z.item order by z.rn), '[]'::jsonb),
      'total', coalesce(max(z.total), 0),
      'offset', $4,
      'limit', $5
    )
    from (
      select q.rn, q.total, jsonb_build_object(
        'id', q.id, 'email', q.email, 'name', q.name, 'initials', q.initials,
        'role', q.role_key, 'status', q.status, 'pending', q.auth_user_id is null,
        'createdAt', q.created_at, 'lastSignInAt', q.last_sign_in_at
      ) as item
      from (
        select p.id, p.email, p.name, p.initials, p.role_key, p.status, p.auth_user_id, p.created_at,
               u.last_sign_in_at,
               count(*) over () as total,
               row_number() over (order by %s %s nulls last, p.id) as rn
        from public.profiles p
        left join auth.users u on u.id = p.auth_user_id
        where ($1::text is null or p.email ilike $1 or p.name ilike $1 or p.initials ilike $1)
          and ($2::text is null or p.role_key = $2)
          and ($3::text is null or p.status::text = $3)
      ) q
      where q.rn > $4 and q.rn <= $4 + $5
    ) z
  $q$, v_order, v_dir)
  into v_result
  using v_pattern, v_role, v_status, v_offset, v_limit;

  return v_result;
end;
$$;

create or replace function api.user_set_role(p_user uuid, p_role text)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_name text;
  v_label text;
begin
  perform public.require_permission('users.manage');

  select r.label into v_label from public.roles r where r.key = p_role;
  if v_label is null then
    raise exception 'Unknown role.' using errcode = '22023';
  end if;

  update public.profiles set role_key = p_role where id = p_user returning name into v_name;
  if not found then
    raise exception 'User not found.' using errcode = 'P0002';
  end if;

  perform public.write_audit('user_role_changed', 'user', p_user::text,
    'Role for ' || coalesce(v_name, 'a user') || ' changed to ' || v_label);
end;
$$;

-- Returns the login (auth user id) so the admin-set-user-status Edge Function can block or allow sign in.
-- Null for a preloaded person who has not registered: there is no login to block yet.
drop function api.user_set_status(uuid, text);
create function api.user_set_status(p_user uuid, p_status text)
returns uuid
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_name text;
  v_auth uuid;
begin
  perform public.require_permission('users.manage');

  if p_status not in ('active', 'deactivated') then
    raise exception 'Unknown status.' using errcode = '22023';
  end if;

  update public.profiles set status = p_status::public.profile_status where id = p_user
  returning name, auth_user_id into v_name, v_auth;
  if not found then
    raise exception 'User not found.' using errcode = 'P0002';
  end if;

  perform public.write_audit('user_status_changed', 'user', p_user::text,
    coalesce(v_name, 'A user') || case when p_status = 'active' then ' reactivated' else ' deactivated' end);
  return v_auth;
end;
$$;
revoke all on function api.user_set_status(uuid, text) from public, anon;
grant execute on function api.user_set_status(uuid, text) to authenticated;

drop function api.user_link_staff(uuid, uuid);

-- Add a person before they register. Initials are the import and queue key: given by the administrator (for example
-- JM, matching the tracker) or generated from the name. Returns the new profile id.
create or replace function api.users_create(p_name text, p_email text, p_role text, p_initials text default null)
returns uuid
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_name text := btrim(coalesce(p_name, ''));
  v_email text := lower(btrim(coalesce(p_email, '')));
  v_initials text := upper(btrim(coalesce(p_initials, '')));
  v_id uuid;
begin
  perform public.require_permission('users.manage');

  if v_name = '' then raise exception 'Enter the name.' using errcode = '22023'; end if;
  if v_email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then
    raise exception 'Enter a valid email address.' using errcode = '22023';
  end if;
  if not exists (select 1 from public.roles r where r.key = p_role) then
    raise exception 'Unknown role.' using errcode = '22023';
  end if;
  if exists (select 1 from public.profiles p where lower(p.email) = v_email) then
    raise exception 'Someone with that email is already in the system.' using errcode = '23505';
  end if;

  if v_initials = '' then
    v_initials := public.make_unique_initials(v_name);
  elsif v_initials !~ '^[A-Z]{1,8}$' then
    raise exception 'Initials are one to eight letters, for example JM.' using errcode = '22023';
  elsif exists (select 1 from public.profiles p where p.initials = v_initials) then
    raise exception 'The initials % are already used.', v_initials using errcode = '23505';
  end if;

  insert into public.profiles (email, name, initials, role_key)
  values (v_email, v_name, v_initials, p_role)
  returning id into v_id;

  perform public.write_audit('create', 'user', v_id::text, 'User added before registration');
  return v_id;
end;
$$;
revoke all on function api.users_create(text, text, text, text) from public, anon;
grant execute on function api.users_create(text, text, text, text) to authenticated;

-- Patch keys: name, initials, email. The email can only change while the person has not registered (after that it
-- follows their sign in). Changing initials affects future imports and assignments, not history (history uses the id).
create or replace function api.users_update(p_id uuid, p_patch jsonb)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_row public.profiles;
  v_name text;
  v_initials text;
  v_email text;
begin
  perform public.require_permission('users.manage');
  select * into v_row from public.profiles where id = p_id;
  if not found then
    raise exception 'User not found.' using errcode = 'P0002';
  end if;

  v_name := case when p_patch ? 'name' then btrim(coalesce(p_patch ->> 'name', '')) else v_row.name end;
  v_initials := case when p_patch ? 'initials' then upper(btrim(coalesce(p_patch ->> 'initials', ''))) else v_row.initials end;
  v_email := case when p_patch ? 'email' then nullif(lower(btrim(coalesce(p_patch ->> 'email', ''))), '') else v_row.email end;

  if v_name = '' then raise exception 'Enter the name.' using errcode = '22023'; end if;
  if v_initials !~ '^[A-Z]{1,8}$' then
    raise exception 'Initials are one to eight letters, for example JM.' using errcode = '22023';
  end if;
  if v_initials <> v_row.initials and exists (select 1 from public.profiles p where p.initials = v_initials) then
    raise exception 'The initials % are already used.', v_initials using errcode = '23505';
  end if;
  if v_email is distinct from v_row.email then
    if v_row.auth_user_id is not null then
      raise exception 'This person has already registered. Their email follows their sign in.' using errcode = '22023';
    end if;
    if v_email is not null and v_email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then
      raise exception 'Enter a valid email address.' using errcode = '22023';
    end if;
    if v_email is not null and exists (select 1 from public.profiles p where lower(p.email) = v_email and p.id <> p_id) then
      raise exception 'Someone with that email is already in the system.' using errcode = '23505';
    end if;
  end if;

  update public.profiles set name = v_name, initials = v_initials, email = v_email where id = p_id;
  perform public.write_audit('update', 'user', p_id::text, 'User details updated');
end;
$$;
revoke all on function api.users_update(uuid, jsonb) from public, anon;
grant execute on function api.users_update(uuid, jsonb) to authenticated;

-- Everyone who can sign in reads the full people list (id, initials, name, active): pickers, queue owners, import mapping.
create or replace function api.staff_list()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not public.authorize('lookups.view') then
    raise exception 'You do not have permission to do that.' using errcode = '42501';
  end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object('id', s.id, 'initials', s.initials, 'name', s.name, 'active', s.active) order by s.initials)
    from public.staff s), '[]'::jsonb);
end;
$$;

drop function api.staff_create(text, text);
drop function api.staff_update(uuid, jsonb);

-- ---------------------------------------------------------------------------
-- 6. Copies of existing functions with one change each (generated from their last definition)
--    api.role_permissions_set (0014): the caller is matched by auth_user_id.
--    api.lookups_get (0029): security definer, because public.staff (the view) has no grants.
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

  select p.role_key into v_caller_role from public.profiles p where p.auth_user_id = (select auth.uid());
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

create or replace function api.lookups_get()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not public.authorize('lookups.view') then
    raise exception 'You do not have permission to do that.' using errcode = '42501';
  end if;

  return jsonb_build_object(
    'clinics', coalesce((
      select jsonb_agg(jsonb_build_object('id', c.id, 'code', c.code, 'name', c.name, 'openedOn', c.opened_on, 'phone', c.phone, 'address', c.address,
                                          'active', c.active)
                       order by c.name, c.code)
      from public.clinics c), '[]'::jsonb),
    'clinicAliases', coalesce((
      select jsonb_agg(jsonb_build_object('alias', a.alias, 'clinicId', a.clinic_id) order by lower(a.alias))
      from public.clinic_aliases a), '[]'::jsonb),
    'orthodontists', coalesce((
      select jsonb_agg(jsonb_build_object('id', o.id, 'shortCode', o.short_code, 'fullName', o.full_name,
                                          'startDate', o.start_date, 'email', o.email, 'active', o.active, 'notes', o.notes)
                       order by o.full_name, o.short_code)
      from public.orthodontists o), '[]'::jsonb),
    'orthoAliases', coalesce((
      select jsonb_agg(jsonb_build_object('alias', a.alias, 'orthodontistId', a.orthodontist_id, 'confirmed', a.confirmed)
                       order by lower(a.alias))
      from public.ortho_aliases a), '[]'::jsonb),
    'roster', coalesce((
      select jsonb_agg(jsonb_build_object('id', r.id, 'clinicId', r.clinic_id, 'weekday', r.weekday,
                                          'orthodontistId', r.orthodontist_id, 'notes', r.notes)
                       order by r.weekday, r.clinic_id, r.id)
      from public.clinic_roster r), '[]'::jsonb),
    'staff', coalesce((
      select jsonb_agg(jsonb_build_object('id', s.id, 'initials', s.initials, 'name', s.name, 'active', s.active)
                       order by s.initials)
      from public.staff s), '[]'::jsonb)
  );
end;
$$;
revoke all on function api.lookups_get() from public, anon;
grant execute on function api.lookups_get() to authenticated;
