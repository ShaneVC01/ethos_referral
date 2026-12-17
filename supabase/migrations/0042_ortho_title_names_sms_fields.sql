-- Orthodontists have a title (default Dr), a first name and a last name, managed separately. full_name stays as the
-- combined name so lists, the importer and reports are unchanged; a trigger keeps it in step (a writer that only knows
-- the full name is split: first word, then the rest).
-- New text merge fields: {patientLastName}, {orthoTitle}, {orthoLastName}. {orthoName} stays the full name without the title.

alter table public.orthodontists
  add column if not exists title text not null default 'Dr',
  add column if not exists first_name text not null default '',
  add column if not exists last_name text not null default '';

create or replace function public.orthodontists_sync_names()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  m text[];
begin
  if tg_op = 'INSERT' then
    if btrim(new.first_name || new.last_name) = '' then
      m := regexp_match(btrim(new.full_name), '^(\S+)\s*(.*)$');
      if m is not null then new.first_name := m[1]; new.last_name := btrim(m[2]); end if;
    else
      new.full_name := btrim(new.first_name || ' ' || new.last_name);
    end if;
  elsif (new.first_name, new.last_name) is distinct from (old.first_name, old.last_name) then
    new.full_name := btrim(new.first_name || ' ' || new.last_name);
  elsif new.full_name is distinct from old.full_name then
    m := regexp_match(btrim(new.full_name), '^(\S+)\s*(.*)$');
    if m is not null then new.first_name := m[1]; new.last_name := btrim(m[2]); end if;
  end if;
  return new;
end;
$$;

drop trigger if exists orthodontists_names on public.orthodontists;
create trigger orthodontists_names before insert or update on public.orthodontists
  for each row execute function public.orthodontists_sync_names();

update public.orthodontists set
  first_name = coalesce((regexp_match(btrim(full_name), '^(\S+)\s*(.*)$'))[1], ''),
  last_name = btrim(coalesce((regexp_match(btrim(full_name), '^(\S+)\s*(.*)$'))[2], ''))
where first_name = '' and last_name = '';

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
      select jsonb_agg(jsonb_build_object('id', o.id, 'shortCode', o.short_code, 'fullName', o.full_name, 'title', o.title, 'firstName', o.first_name, 'lastName', o.last_name,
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
      v_name := btrim(coalesce(nullif(btrim(coalesce(r.value ->> 'firstName', '') || ' ' || coalesce(r.value ->> 'lastName', '')), ''), r.value ->> 'fullName', ''));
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
            title = case when r.value ? 'title' then coalesce(nullif(btrim(r.value ->> 'title'), ''), 'Dr') else title end,
            first_name = case when r.value ? 'firstName' then btrim(r.value ->> 'firstName') else first_name end,
            last_name = case when r.value ? 'lastName' then btrim(r.value ->> 'lastName') else last_name end,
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
        insert into public.orthodontists (short_code, full_name, title, first_name, last_name, start_date, email, active, notes)
        values (v_code, v_name, coalesce(nullif(btrim(r.value ->> 'title'), ''), 'Dr'), btrim(coalesce(r.value ->> 'firstName', '')), btrim(coalesce(r.value ->> 'lastName', '')), nullif(r.value ->> 'startDate', '')::date, v_email, coalesce((r.value ->> 'active')::boolean, true),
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

create or replace function public.sms_merge_values(p_referral uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $f$
  select jsonb_build_object(
    'patientFirstName', coalesce(nullif(btrim(r.patient_first_name), ''), 'there'),
    'patientLastName', coalesce(btrim(r.patient_last_name), ''),
    'clinicName', coalesce(btrim(c.name), ''),
    'clinicPhone', coalesce(btrim(c.phone), ''),
    'orthoTitle', coalesce(btrim(o.title), ''),
    'orthoName', coalesce(btrim(o.full_name), ''),
    'orthoLastName', coalesce(btrim(o.last_name), ''),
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
      when 'patientLastName' then v_name when 'orthoTitle' then v_name when 'orthoLastName' then v_name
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
