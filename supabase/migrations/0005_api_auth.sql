-- 0005_api_auth.sql
-- Browser facing functions for sign in state and user administration. Schema api only.
-- Depends on 0001 to 0004.
--
-- Rules every api function follows:
--   * Called by role authenticated only. anon cannot execute anything in api.
--   * SECURITY DEFINER functions set search_path = '' and check public.require_permission() on the first line.
--   * The actor is always auth.uid(), never an argument.
--   * Inputs are validated. Sort fields come from a fixed list, never from client text.
--   * Lists return { items, total, offset, limit } with limit at most 1,000 (public.clamp_limit).

-- Escapes % _ and \ so a typed search term is matched literally by ILIKE.
create or replace function public.like_escape(p_text text)
returns text
language sql
immutable
set search_path = ''
as $$
  select replace(replace(replace(p_text, '\', '\\'), '%', '\%'), '_', '\_');
$$;
revoke all on function public.like_escape(text) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- api.app_bootstrap: everything the app shell needs after sign in, in one request.
-- Returns a state instead of failing, so the screen can say why access is missing.
--   state: active | deactivated | no_profile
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

  select p.email, p.role_key, p.status, p.staff_id, r.label as role_label
  into v_profile
  from public.profiles p
  join public.roles r on r.key = p.role_key
  where p.id = v_uid;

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

  select jsonb_build_object('id', s.id, 'initials', s.initials, 'name', s.name)
  into v_staff
  from public.staff s
  where s.id = v_profile.staff_id;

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
revoke all on function api.app_bootstrap() from public, anon;
grant execute on function api.app_bootstrap() to authenticated;

-- ---------------------------------------------------------------------------
-- api.roles_list: roles for the role picker, with how many permissions each holds.
-- ---------------------------------------------------------------------------
create or replace function api.roles_list()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not (public.authorize('users.manage') or public.authorize('roles.manage')) then
    raise exception 'You do not have permission to do that.' using errcode = '42501';
  end if;

  return jsonb_build_object('items', coalesce((
    select jsonb_agg(jsonb_build_object(
      'key', r.key,
      'label', r.label,
      'description', r.description,
      'isSystem', r.is_system,
      'permissionCount', (select count(*) from public.role_permissions rp where rp.role_key = r.key)
    ) order by r.sort, r.key)
    from public.roles r
  ), '[]'::jsonb));
end;
$$;
revoke all on function api.roles_list() from public, anon;
grant execute on function api.roles_list() to authenticated;

-- ---------------------------------------------------------------------------
-- api.users_list: the Users and roles screen. Needs users.manage.
-- Query: { search, role, status, sort, desc, offset, limit }
-- Sort fields: name | email | role | status | created | lastSignIn
-- ---------------------------------------------------------------------------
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

  -- Fixed list. The fragment below is chosen here and never built from client text.
  v_order := case v_sort
    when 'name' then 'lower(coalesce(s.name, p.email))'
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
        'role', q.role_key, 'status', q.status, 'staffId', q.staff_id,
        'createdAt', q.created_at, 'lastSignInAt', q.last_sign_in_at
      ) as item
      from (
        select p.id, p.email, p.role_key, p.status, p.staff_id, p.created_at,
               s.name, s.initials, u.last_sign_in_at,
               count(*) over () as total,
               row_number() over (order by %s %s nulls last, p.id) as rn
        from public.profiles p
        left join public.staff s on s.id = p.staff_id
        left join auth.users u on u.id = p.id
        where ($1::text is null or p.email ilike $1 or s.name ilike $1 or s.initials ilike $1)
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
revoke all on function api.users_list(jsonb) from public, anon;
grant execute on function api.users_list(jsonb) to authenticated;

-- ---------------------------------------------------------------------------
-- api.user_set_role: change a user's role. The profiles guard stops self changes and removing the last admin.
-- ---------------------------------------------------------------------------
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

  update public.profiles set role_key = p_role where id = p_user;
  if not found then
    raise exception 'User not found.' using errcode = 'P0002';
  end if;

  select s.name into v_name
  from public.profiles p left join public.staff s on s.id = p.staff_id
  where p.id = p_user;

  perform public.write_audit('user_role_changed', 'user', p_user::text,
    'Role for ' || coalesce(v_name, 'a user') || ' changed to ' || v_label);
end;
$$;
revoke all on function api.user_set_role(uuid, text) from public, anon;
grant execute on function api.user_set_role(uuid, text) to authenticated;

-- ---------------------------------------------------------------------------
-- api.user_set_status: deactivate or reactivate. Takes effect at once because public.authorize() checks
-- the status. The Edge Function admin-set-user-status then bans the auth user and ends their sessions.
-- ---------------------------------------------------------------------------
create or replace function api.user_set_status(p_user uuid, p_status text)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_name text;
begin
  perform public.require_permission('users.manage');

  if p_status not in ('active', 'deactivated') then
    raise exception 'Unknown status.' using errcode = '22023';
  end if;

  update public.profiles set status = p_status::public.profile_status where id = p_user;
  if not found then
    raise exception 'User not found.' using errcode = 'P0002';
  end if;

  select s.name into v_name
  from public.profiles p left join public.staff s on s.id = p.staff_id
  where p.id = p_user;

  perform public.write_audit('user_status_changed', 'user', p_user::text,
    coalesce(v_name, 'A user') || case when p_status = 'active' then ' reactivated' else ' deactivated' end);
end;
$$;
revoke all on function api.user_set_status(uuid, text) from public, anon;
grant execute on function api.user_set_status(uuid, text) to authenticated;

-- ---------------------------------------------------------------------------
-- api.user_link_staff: point a login at an existing staff record (for example the tracker person JM).
-- The staff record the login was given at registration is removed, and only when it has no history.
-- ---------------------------------------------------------------------------
create or replace function api.user_link_staff(p_user uuid, p_staff uuid)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_old uuid;
  v_new_name text;
begin
  perform public.require_permission('users.manage');

  select p.staff_id into v_old from public.profiles p where p.id = p_user;
  if not found then
    raise exception 'User not found.' using errcode = 'P0002';
  end if;

  select s.name into v_new_name from public.staff s where s.id = p_staff;
  if v_new_name is null then
    raise exception 'Staff record not found.' using errcode = 'P0002';
  end if;
  if v_old = p_staff then
    return;
  end if;
  if exists (select 1 from public.profiles p where p.staff_id = p_staff) then
    raise exception 'That staff record is already linked to another user.' using errcode = '23505';
  end if;

  if v_old is not null and (
       exists (select 1 from public.contact_attempts c where c.staff_id = v_old)
    or exists (select 1 from public.referrals r where r.assigned_to = v_old or r.created_by = v_old)
    or exists (select 1 from public.attachments a where a.uploaded_by = v_old)
    or exists (select 1 from public.import_batches b where b.created_by = v_old)
    or exists (select 1 from public.referrer_notifications n where n.created_by = v_old or n.sent_by = v_old)
  ) then
    raise exception 'This user already has activity recorded, so their staff record cannot be replaced.' using errcode = '23503';
  end if;

  update public.profiles set staff_id = null where id = p_user;      -- frees the unique link first
  update public.profiles set staff_id = p_staff where id = p_user;
  if v_old is not null then
    delete from public.staff where id = v_old;
  end if;

  perform public.write_audit('user_linked_staff', 'user', p_user::text,
    'User linked to staff record ' || v_new_name);
end;
$$;
revoke all on function api.user_link_staff(uuid, uuid) from public, anon;
grant execute on function api.user_link_staff(uuid, uuid) to authenticated;
