-- 0039_user_first_last_name_and_sms_fields.sql
-- 1. A person has a first name and a last name, managed separately. The combined name stays as a column so every
--    existing reader keeps working: a trigger keeps name = first name + last name, and a writer that only knows the
--    full name (the sign up form, the import, older tests) is split into first name (first word) and last name (the rest).
-- 2. Three more merge fields for SMS templates: {referrerTitle}, {referrerLastName} and {userFirstName}
--    (the first name of the person sending). They are rendered here, so a text sent from the server matches the preview.

alter table public.profiles
  add column first_name text not null default '',
  add column last_name text not null default '',
  alter column name set default '';

create or replace function public.profiles_sync_names()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  m text[];
begin
  if tg_op = 'INSERT' and btrim(new.first_name) = '' and btrim(new.last_name) = '' then
    m := regexp_match(btrim(coalesce(new.name, '')), '^(\S+)\s*(.*)$');
    new.first_name := coalesce(m[1], '');
    new.last_name := coalesce(m[2], '');
  elsif tg_op = 'UPDATE' and (new.first_name, new.last_name) is not distinct from (old.first_name, old.last_name)
        and new.name is distinct from old.name then
    m := regexp_match(btrim(coalesce(new.name, '')), '^(\S+)\s*(.*)$');
    new.first_name := coalesce(m[1], '');
    new.last_name := coalesce(m[2], '');
  end if;
  new.first_name := btrim(new.first_name);
  new.last_name := btrim(new.last_name);
  new.name := btrim(new.first_name || ' ' || new.last_name);
  return new;
end;
$$;

create trigger profiles_names
  before insert or update of name, first_name, last_name on public.profiles
  for each row execute function public.profiles_sync_names();

-- Existing people: split the name they have now. An administrator can correct any that split wrongly.
update public.profiles
set first_name = coalesce((regexp_match(btrim(name), '^(\S+)\s*(.*)$'))[1], ''),
    last_name = coalesce((regexp_match(btrim(name), '^(\S+)\s*(.*)$'))[2], '');

-- ---------------------------------------------------------------------------
-- Sign in state and the people list now carry the first and last name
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

  select p.id, p.email, p.name, p.first_name, p.initials, p.role_key, p.status, r.label as role_label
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

  v_staff := jsonb_build_object('id', v_profile.id, 'initials', v_profile.initials, 'name', v_profile.name, 'firstName', v_profile.first_name);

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
        'id', q.id, 'email', q.email, 'name', q.name, 'firstName', q.first_name, 'lastName', q.last_name, 'initials', q.initials,
        'role', q.role_key, 'status', q.status, 'pending', q.auth_user_id is null,
        'createdAt', q.created_at, 'lastSignInAt', q.last_sign_in_at
      ) as item
      from (
        select p.id, p.email, p.name, p.first_name, p.last_name, p.initials, p.role_key, p.status, p.auth_user_id, p.created_at,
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

-- ---------------------------------------------------------------------------
-- Adding and editing a person: first and last name are separate. Last name may be empty (a tracker person known by
-- initials only). The signature changes, so the old function goes.
-- ---------------------------------------------------------------------------
drop function api.users_create(text, text, text, text);
create function api.users_create(p_first_name text, p_last_name text, p_email text, p_role text, p_initials text default null)
returns uuid
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_first text := btrim(coalesce(p_first_name, ''));
  v_last text := btrim(coalesce(p_last_name, ''));
  v_email text := lower(btrim(coalesce(p_email, '')));
  v_initials text := upper(btrim(coalesce(p_initials, '')));
  v_id uuid;
begin
  perform public.require_permission('users.manage');

  if v_first = '' then raise exception 'Enter the first name.' using errcode = '22023'; end if;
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
    v_initials := public.make_unique_initials(v_first || ' ' || v_last);
  elsif v_initials !~ '^[A-Z]{1,8}$' then
    raise exception 'Initials are one to eight letters, for example JM.' using errcode = '22023';
  elsif exists (select 1 from public.profiles p where p.initials = v_initials) then
    raise exception 'The initials % are already used.', v_initials using errcode = '23505';
  end if;

  insert into public.profiles (email, first_name, last_name, initials, role_key)
  values (v_email, v_first, v_last, v_initials, p_role)
  returning id into v_id;

  perform public.write_audit('create', 'user', v_id::text, 'User added before registration');
  return v_id;
end;
$$;
revoke all on function api.users_create(text, text, text, text, text) from public, anon;
grant execute on function api.users_create(text, text, text, text, text) to authenticated;

-- Patch keys: firstName, lastName, initials, email. The email can only change while the person has not registered.
create or replace function api.users_update(p_id uuid, p_patch jsonb)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_row public.profiles;
  v_first text;
  v_last text;
  v_initials text;
  v_email text;
begin
  perform public.require_permission('users.manage');
  select * into v_row from public.profiles where id = p_id;
  if not found then
    raise exception 'User not found.' using errcode = 'P0002';
  end if;

  v_first := case when p_patch ? 'firstName' then btrim(coalesce(p_patch ->> 'firstName', '')) else v_row.first_name end;
  v_last := case when p_patch ? 'lastName' then btrim(coalesce(p_patch ->> 'lastName', '')) else v_row.last_name end;
  v_initials := case when p_patch ? 'initials' then upper(btrim(coalesce(p_patch ->> 'initials', ''))) else v_row.initials end;
  v_email := case when p_patch ? 'email' then nullif(lower(btrim(coalesce(p_patch ->> 'email', ''))), '') else v_row.email end;

  if v_first = '' then raise exception 'Enter the first name.' using errcode = '22023'; end if;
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

  update public.profiles set first_name = v_first, last_name = v_last, initials = v_initials, email = v_email where id = p_id;
  perform public.write_audit('update', 'user', p_id::text, 'User details updated');
end;
$$;

-- ---------------------------------------------------------------------------
-- SMS merge fields. One set is rendered (mirrors cadenceMergeValues and renderSmsBody in src/domain/templates.ts).
-- userFirstName is the person sending (the caller). It is empty when no one is signed in, and an empty value leaves no gap.
-- ---------------------------------------------------------------------------
create or replace function public.sms_merge_values(p_referral uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $f$
  select jsonb_build_object(
    'patientFirstName', coalesce(nullif(btrim(r.patient_first_name), ''), 'there'),
    'clinicName', coalesce(btrim(c.name), ''),
    'clinicPhone', coalesce(btrim(c.phone), ''),
    'orthoName', coalesce(btrim(o.full_name), ''),
    'referrerName', coalesce(nullif(btrim(rf.first_name || ' ' || rf.last_name), ''), nullif(btrim(r.referrer_text ->> 'name'), ''), ''),
    'referrerTitle', coalesce(btrim(rf.title), ''),
    'referrerLastName', coalesce(btrim(rf.last_name), ''),
    'userFirstName', coalesce((select p.first_name from public.profiles p where p.id = public.current_staff_id()), ''),
    'reference', coalesce(r.reference_number, ''))
  from public.referrals r
  left join public.clinics c on c.id = r.preferred_clinic_id
  left join public.orthodontists o on o.id = r.preferred_orthodontist_id
  left join public.referrers rf on rf.id = r.referrer_id
  where r.id = p_referral
$f$;

create or replace function public.render_sms_body(p_body text, p_values jsonb)
returns text
language plpgsql
immutable
set search_path = ''
as $f$
declare
  v_rest text := coalesce(p_body, '');
  v_out text := '';
  m text[];
  v_pos integer;
  v_name text;
  v_token text;
begin
  loop
    m := regexp_match(v_rest, '(\{\{\s*(\w+)\s*\}\}|\{(\w+)\})');
    exit when m is null;
    v_pos := strpos(v_rest, m[1]);
    v_name := coalesce(m[2], m[3]);
    v_token := case v_name
      when 'first_name' then 'patientFirstName'
      when 'clinic' then 'clinicName'
      when 'ortho' then 'orthoName'
      when 'referrer' then 'referrerName'
      when 'patientFirstName' then v_name when 'clinicName' then v_name when 'clinicPhone' then v_name
      when 'orthoName' then v_name when 'referrerName' then v_name when 'reference' then v_name
      when 'referrerTitle' then v_name when 'referrerLastName' then v_name when 'userFirstName' then v_name
      else null
    end;
    v_out := v_out || left(v_rest, v_pos - 1) || coalesce(btrim(p_values ->> v_token), '');
    v_rest := substr(v_rest, v_pos + length(m[1]));
  end loop;
  v_out := v_out || v_rest;
  v_out := regexp_replace(v_out, '[ \t]{2,}', ' ', 'g');
  v_out := regexp_replace(v_out, ' ([,.])', '\1', 'g');
  return btrim(v_out);
end;
$f$;
