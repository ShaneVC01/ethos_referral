-- 0029_orthodontist_email.sql
-- An orthodontist can have an email address, for notifications later. Additive: one nullable column, and the two lookups
-- functions are replaced with the same bodies as 0028 plus email (checked for a plausible shape when one is given).

alter table public.orthodontists add column if not exists email text;

create or replace function api.lookups_get()
returns jsonb
language plpgsql
stable
security invoker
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

create or replace function api.lookups_update(p_patch jsonb)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  c_uuid constant text := '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$';
  v_clinic_map jsonb := '{}'::jsonb;   -- temporary id -> real id
  v_ortho_map jsonb := '{}'::jsonb;
  r record;
  v_id uuid;
  v_key text;
  v_code text;
  v_name text;
  v_email text;
  v_clinic uuid;
  v_ortho uuid;
  v_alias text;
  v_aliases text[];
  v_kept uuid[];
  v_day integer;
begin
  perform public.require_permission('lookups.edit');
  if p_patch is null or jsonb_typeof(p_patch) <> 'object' then
    raise exception 'There is nothing to save.' using errcode = '22023';
  end if;

  -- Clinics
  if p_patch ? 'clinics' then
    for r in select e.value from jsonb_array_elements(p_patch -> 'clinics') as e(value) loop
      v_code := btrim(coalesce(r.value ->> 'code', ''));
      v_name := btrim(coalesce(r.value ->> 'name', ''));
      if v_code = '' or v_name = '' then
        raise exception 'Every clinic needs a code and a name.' using errcode = '22023';
      end if;
      v_key := r.value ->> 'id';
      if v_key ~ c_uuid then
        update public.clinics
        set code = v_code, name = v_name,
            opened_on = nullif(r.value ->> 'openedOn', '')::date,
            -- An older client that does not send phone or address leaves them as they are.
            phone = case when r.value ? 'phone' then nullif(btrim(r.value ->> 'phone'), '') else phone end,
            address = case when r.value ? 'address' then nullif(btrim(r.value ->> 'address'), '') else address end,
            active = coalesce((r.value ->> 'active')::boolean, true)
        where id = v_key::uuid;
        if not found then
          raise exception 'A clinic in the list could not be found. Reload the page and try again.' using errcode = '22023';
        end if;
      else
        insert into public.clinics (code, name, opened_on, phone, address, active)
        values (v_code, v_name, nullif(r.value ->> 'openedOn', '')::date, nullif(btrim(r.value ->> 'phone'), ''),
                nullif(btrim(r.value ->> 'address'), ''), coalesce((r.value ->> 'active')::boolean, true))
        returning id into v_id;
        if v_key is not null then v_clinic_map := v_clinic_map || jsonb_build_object(v_key, v_id); end if;
      end if;
    end loop;
  end if;

  -- Orthodontists
  if p_patch ? 'orthodontists' then
    for r in select e.value from jsonb_array_elements(p_patch -> 'orthodontists') as e(value) loop
      v_code := btrim(coalesce(r.value ->> 'shortCode', ''));
      v_name := btrim(coalesce(r.value ->> 'fullName', ''));
      if v_code = '' or v_name = '' then
        raise exception 'Every orthodontist needs a name and a short code.' using errcode = '22023';
      end if;
      v_email := nullif(btrim(coalesce(r.value ->> 'email', '')), '');
      if v_email is not null and v_email !~ '^[^@[:space:]]+@[^@[:space:]]+[.][^@[:space:]]+$' then
        raise exception 'Check the email address.' using errcode = '22023';
      end if;
      v_key := r.value ->> 'id';
      if v_key ~ c_uuid then
        update public.orthodontists
        set short_code = v_code, full_name = v_name,
            start_date = nullif(r.value ->> 'startDate', '')::date,
            -- An older client that does not send email leaves it as it is.
            email = case when r.value ? 'email' then v_email else email end,
            active = coalesce((r.value ->> 'active')::boolean, true),
            notes = nullif(btrim(coalesce(r.value ->> 'notes', '')), '')
        where id = v_key::uuid;
        if not found then
          raise exception 'An orthodontist in the list could not be found. Reload the page and try again.' using errcode = '22023';
        end if;
      else
        insert into public.orthodontists (short_code, full_name, start_date, email, active, notes)
        values (v_code, v_name, nullif(r.value ->> 'startDate', '')::date, v_email, coalesce((r.value ->> 'active')::boolean, true),
                nullif(btrim(coalesce(r.value ->> 'notes', '')), ''))
        returning id into v_id;
        if v_key is not null then v_ortho_map := v_ortho_map || jsonb_build_object(v_key, v_id); end if;
      end if;
    end loop;
  end if;

  -- Clinic aliases (replaced exactly)
  if p_patch ? 'clinicAliases' then
    v_aliases := '{}';
    for r in select e.value from jsonb_array_elements(p_patch -> 'clinicAliases') as e(value) loop
      v_alias := btrim(coalesce(r.value ->> 'alias', ''));
      if v_alias = '' then raise exception 'An alias cannot be empty.' using errcode = '22023'; end if;
      if lower(v_alias) = any (select lower(x) from unnest(v_aliases) as x) then
        raise exception 'The alias "%" is listed twice.', v_alias using errcode = '22023';
      end if;
      v_key := r.value ->> 'clinicId';
      v_clinic := coalesce((v_clinic_map ->> v_key)::uuid, case when v_key ~ c_uuid then v_key::uuid end);
      if v_clinic is null or not exists (select 1 from public.clinics where id = v_clinic) then
        raise exception 'The alias "%" points at a clinic that could not be found.', v_alias using errcode = '22023';
      end if;
      v_aliases := v_aliases || v_alias;
      -- Remove the rows that differ only by letter case first, so the case insensitive index cannot clash.
      delete from public.clinic_aliases where lower(alias) = lower(v_alias) and alias <> v_alias;
      insert into public.clinic_aliases (alias, clinic_id) values (v_alias, v_clinic)
      on conflict (alias) do update set clinic_id = excluded.clinic_id;
    end loop;
    delete from public.clinic_aliases where alias <> all (v_aliases);
  end if;

  -- Orthodontist aliases (replaced exactly)
  if p_patch ? 'orthoAliases' then
    v_aliases := '{}';
    for r in select e.value from jsonb_array_elements(p_patch -> 'orthoAliases') as e(value) loop
      v_alias := btrim(coalesce(r.value ->> 'alias', ''));
      if v_alias = '' then raise exception 'An alias cannot be empty.' using errcode = '22023'; end if;
      if lower(v_alias) = any (select lower(x) from unnest(v_aliases) as x) then
        raise exception 'The alias "%" is listed twice.', v_alias using errcode = '22023';
      end if;
      v_key := r.value ->> 'orthodontistId';
      v_ortho := coalesce((v_ortho_map ->> v_key)::uuid, case when v_key ~ c_uuid then v_key::uuid end);
      if v_ortho is null or not exists (select 1 from public.orthodontists where id = v_ortho) then
        raise exception 'The alias "%" points at an orthodontist that could not be found.', v_alias using errcode = '22023';
      end if;
      v_aliases := v_aliases || v_alias;
      delete from public.ortho_aliases where lower(alias) = lower(v_alias) and alias <> v_alias;
      insert into public.ortho_aliases (alias, orthodontist_id, confirmed)
      values (v_alias, v_ortho, coalesce((r.value ->> 'confirmed')::boolean, true))
      on conflict (alias) do update set orthodontist_id = excluded.orthodontist_id, confirmed = excluded.confirmed;
    end loop;
    delete from public.ortho_aliases where alias <> all (v_aliases);
  end if;

  -- Roster (replaced exactly)
  if p_patch ? 'roster' then
    v_kept := '{}';
    for r in select e.value from jsonb_array_elements(p_patch -> 'roster') as e(value) loop
      v_key := r.value ->> 'clinicId';
      v_clinic := coalesce((v_clinic_map ->> v_key)::uuid, case when v_key ~ c_uuid then v_key::uuid end);
      v_key := r.value ->> 'orthodontistId';
      v_ortho := coalesce((v_ortho_map ->> v_key)::uuid, case when v_key ~ c_uuid then v_key::uuid end);
      v_day := (r.value ->> 'weekday')::integer;
      if v_day is null or v_day not between 1 and 5 then
        raise exception 'The roster days are Monday to Friday.' using errcode = '22023';
      end if;
      if v_clinic is null or not exists (select 1 from public.clinics where id = v_clinic)
         or v_ortho is null or not exists (select 1 from public.orthodontists where id = v_ortho) then
        raise exception 'A roster entry points at a clinic or orthodontist that could not be found.' using errcode = '22023';
      end if;
      v_key := r.value ->> 'id';
      v_id := null;
      if v_key ~ c_uuid then
        update public.clinic_roster
        set clinic_id = v_clinic, weekday = v_day, orthodontist_id = v_ortho,
            notes = nullif(btrim(coalesce(r.value ->> 'notes', '')), '')
        where id = v_key::uuid
        returning id into v_id;
      end if;
      if v_id is null then
        insert into public.clinic_roster (clinic_id, weekday, orthodontist_id, notes)
        values (v_clinic, v_day, v_ortho, nullif(btrim(coalesce(r.value ->> 'notes', '')), ''))
        returning id into v_id;
      end if;
      v_kept := v_kept || v_id;
    end loop;
    delete from public.clinic_roster where id <> all (v_kept);
  end if;

  perform public.write_audit('settings_updated', 'lookups', null, 'Clinics, orthodontists or roster updated');
  return api.lookups_get();
exception
  when unique_violation then
    raise exception 'A clinic code, orthodontist code or alias is already used by another row.' using errcode = '23505';
end;
$$;
revoke all on function api.lookups_update(jsonb) from public, anon;
grant execute on function api.lookups_update(jsonb) to authenticated;
