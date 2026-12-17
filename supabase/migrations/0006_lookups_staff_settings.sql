-- 0006_lookups_staff_settings.sql
-- Phase 2a: reference data the whole app reads (clinics, orthodontists, roster, staff, settings, templates)
-- and the audit list. Reads are SECURITY INVOKER, so row level security still filters them. Writes are
-- SECURITY DEFINER, check the permission first, validate in plain language and write one audit row.
-- Nothing in this file touches patient data.
--
-- Shapes are camelCase and match src/domain/entities.ts, so the app can parse them with the same schemas.

-- ---------------------------------------------------------------------------
-- Housekeeping from the advisor and the timeline query
-- ---------------------------------------------------------------------------
-- reference_counters is only ever touched by next_reference_number() (a definer function). An explicit deny
-- policy says so and silences the "RLS enabled, no policy" notice.
create policy select_reference_counters on public.reference_counters
  for select to authenticated using (false);

-- The record timeline asks for one entity's history, newest first.
create index audit_log_entity_id on public.audit_log (entity_id, at desc);

-- ---------------------------------------------------------------------------
-- Lookups: one request returns every collection the screens need
-- ---------------------------------------------------------------------------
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
      select jsonb_agg(jsonb_build_object('id', c.id, 'code', c.code, 'name', c.name, 'openedOn', c.opened_on, 'active', c.active)
                       order by c.name, c.code)
      from public.clinics c), '[]'::jsonb),
    'clinicAliases', coalesce((
      select jsonb_agg(jsonb_build_object('alias', a.alias, 'clinicId', a.clinic_id) order by lower(a.alias))
      from public.clinic_aliases a), '[]'::jsonb),
    'orthodontists', coalesce((
      select jsonb_agg(jsonb_build_object('id', o.id, 'shortCode', o.short_code, 'fullName', o.full_name,
                                          'startDate', o.start_date, 'active', o.active, 'notes', o.notes)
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

-- ---------------------------------------------------------------------------
-- Lookups: save. The editor sends whole collections. For each collection that is present:
--   clinics, orthodontists  add and update by id. Never deleted here: turn them off with `active`.
--   aliases, roster         replaced exactly (rows missing from the list are removed).
-- A row with a temporary id ("new_...") is added and given a real id. Aliases and roster rows in the same
-- request may point at a temporary id, and are pointed at the real one. Returns the saved lookups.
-- ---------------------------------------------------------------------------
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
            active = coalesce((r.value ->> 'active')::boolean, true)
        where id = v_key::uuid;
        if not found then
          raise exception 'A clinic in the list could not be found. Reload the page and try again.' using errcode = '22023';
        end if;
      else
        insert into public.clinics (code, name, opened_on, active)
        values (v_code, v_name, nullif(r.value ->> 'openedOn', '')::date, coalesce((r.value ->> 'active')::boolean, true))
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
      v_key := r.value ->> 'id';
      if v_key ~ c_uuid then
        update public.orthodontists
        set short_code = v_code, full_name = v_name,
            start_date = nullif(r.value ->> 'startDate', '')::date,
            active = coalesce((r.value ->> 'active')::boolean, true),
            notes = nullif(btrim(coalesce(r.value ->> 'notes', '')), '')
        where id = v_key::uuid;
        if not found then
          raise exception 'An orthodontist in the list could not be found. Reload the page and try again.' using errcode = '22023';
        end if;
      else
        insert into public.orthodontists (short_code, full_name, start_date, active, notes)
        values (v_code, v_name, nullif(r.value ->> 'startDate', '')::date, coalesce((r.value ->> 'active')::boolean, true),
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

-- ---------------------------------------------------------------------------
-- Staff (the people on referrals and contacts, including tracker staff who never sign in)
-- Logins are managed on the Users screen. Initials never change after they are created.
-- ---------------------------------------------------------------------------
create or replace function api.staff_list()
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
  return coalesce((
    select jsonb_agg(jsonb_build_object('id', s.id, 'initials', s.initials, 'name', s.name, 'active', s.active) order by s.initials)
    from public.staff s), '[]'::jsonb);
end;
$$;
revoke all on function api.staff_list() from public, anon;
grant execute on function api.staff_list() to authenticated;

create or replace function api.staff_create(p_name text, p_initials text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_name text := btrim(coalesce(p_name, ''));
  v_initials text := upper(btrim(coalesce(p_initials, '')));
  v_row public.staff;
begin
  perform public.require_permission('staff.edit');
  if v_name = '' then raise exception 'Enter the name.' using errcode = '22023'; end if;
  if v_initials !~ '^[A-Z]{1,8}$' then
    raise exception 'Initials are one to eight letters, for example JM.' using errcode = '22023';
  end if;
  if exists (select 1 from public.staff where initials = v_initials) then
    raise exception 'The initials % are already used.', v_initials using errcode = '23505';
  end if;

  insert into public.staff (initials, name) values (v_initials, v_name) returning * into v_row;
  perform public.write_audit('create', 'staff', v_row.id::text, 'Staff member added');
  return jsonb_build_object('id', v_row.id, 'initials', v_row.initials, 'name', v_row.name, 'active', v_row.active);
end;
$$;
revoke all on function api.staff_create(text, text) from public, anon;
grant execute on function api.staff_create(text, text) to authenticated;

-- Patch keys: name, active.
create or replace function api.staff_update(p_id uuid, p_patch jsonb)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_row public.staff;
  v_name text;
  v_active boolean;
begin
  perform public.require_permission('staff.edit');
  select * into v_row from public.staff where id = p_id;
  if not found then
    raise exception 'That staff member could not be found.' using errcode = 'P0002';
  end if;

  v_name := case when p_patch ? 'name' then btrim(coalesce(p_patch ->> 'name', '')) else v_row.name end;
  v_active := case when p_patch ? 'active' then (p_patch ->> 'active')::boolean else v_row.active end;
  if v_name = '' then raise exception 'Enter the name.' using errcode = '22023'; end if;
  if v_active is null then raise exception 'Active must be true or false.' using errcode = '22023'; end if;
  if not v_active and v_row.active and p_id = public.current_staff_id() then
    raise exception 'You cannot deactivate yourself.' using errcode = '22023';
  end if;

  update public.staff set name = v_name, active = v_active where id = p_id returning * into v_row;
  perform public.write_audit('update', 'staff', p_id::text, 'Staff member updated');
  return jsonb_build_object('id', v_row.id, 'initials', v_row.initials, 'name', v_row.name, 'active', v_row.active);
end;
$$;
revoke all on function api.staff_update(uuid, jsonb) from public, anon;
grant execute on function api.staff_update(uuid, jsonb) to authenticated;

-- ---------------------------------------------------------------------------
-- App settings (one row), cadence steps and referrer email wording
-- ---------------------------------------------------------------------------
create or replace function api.settings_get()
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
  return (
    select jsonb_build_object(
      'id', 'default',
      'cadence', jsonb_build_object(
        'steps', coalesce((
          select jsonb_agg(jsonb_build_object('step', cs.step, 'label', cs.label, 'offsetAmount', cs.offset_amount,
                                              'offsetUnit', cs.offset_unit, 'templateKey', cs.template_key) order by cs.step)
          from public.cadence_steps cs), '[]'::jsonb),
        'closeUnsuccessfulAfterFinal', a.close_unsuccessful_after_final,
        'notifyReferrerOnUnsuccessful', a.notify_referrer_on_unsuccessful),
      'idleLockMinutes', a.idle_lock_minutes,
      'clinicTimezone', a.clinic_timezone,
      'demoClockEnabled', a.demo_clock_enabled,
      'queueCutoverDate', a.queue_cutover_date,
      'noticeTemplates', coalesce((
        select jsonb_agg(jsonb_build_object('kind', n.kind, 'name', n.name, 'subject', n.subject, 'body', n.body) order by n.kind)
        from public.notice_templates n), '[]'::jsonb))
    from public.app_settings a
    where a.id = 'default');
end;
$$;
revoke all on function api.settings_get() from public, anon;
grant execute on function api.settings_get() to authenticated;

-- Patch keys (all optional):
--   cadence { steps[4], closeUnsuccessfulAfterFinal, notifyReferrerOnUnsuccessful }  needs cadence.edit
--   noticeTemplates [{ kind, name, subject, body }]                                needs templates.edit
--   idleLockMinutes, demoClockEnabled, queueCutoverDate                            needs settings.edit
create or replace function api.settings_update(p_patch jsonb)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_cadence jsonb := p_patch -> 'cadence';
  v_idle integer;
  v_summary text := 'Settings updated';
  r record;
  v_step integer;
  v_seen integer[] := '{}';
  v_unit text;
  v_tpl text;
  v_kind text;
begin
  if p_patch is null or jsonb_typeof(p_patch) <> 'object' then
    raise exception 'There is nothing to save.' using errcode = '22023';
  end if;
  if p_patch ? 'cadence' then perform public.require_permission('cadence.edit'); end if;
  if p_patch ? 'noticeTemplates' then perform public.require_permission('templates.edit'); end if;
  if p_patch ?| array['idleLockMinutes', 'demoClockEnabled', 'queueCutoverDate'] then
    perform public.require_permission('settings.edit');
  end if;

  -- Simple settings
  if p_patch ? 'idleLockMinutes' then
    v_idle := (p_patch ->> 'idleLockMinutes')::integer;
    if v_idle is null or v_idle not between 1 and 120 then
      raise exception 'The idle lock is between 1 and 120 minutes.' using errcode = '22023';
    end if;
    update public.app_settings set idle_lock_minutes = v_idle where id = 'default';
  end if;
  if p_patch ? 'demoClockEnabled' then
    update public.app_settings set demo_clock_enabled = coalesce((p_patch ->> 'demoClockEnabled')::boolean, false) where id = 'default';
  end if;
  if p_patch ? 'queueCutoverDate' then
    update public.app_settings set queue_cutover_date = nullif(p_patch ->> 'queueCutoverDate', '')::date where id = 'default';
  end if;

  -- Cadence
  if p_patch ? 'cadence' then
    v_summary := 'Cadence settings updated';
    if jsonb_typeof(v_cadence) <> 'object' then
      raise exception 'The cadence settings are not valid.' using errcode = '22023';
    end if;
    if v_cadence ? 'closeUnsuccessfulAfterFinal' then
      update public.app_settings set close_unsuccessful_after_final = coalesce((v_cadence ->> 'closeUnsuccessfulAfterFinal')::boolean, true) where id = 'default';
    end if;
    if v_cadence ? 'notifyReferrerOnUnsuccessful' then
      update public.app_settings set notify_referrer_on_unsuccessful = coalesce((v_cadence ->> 'notifyReferrerOnUnsuccessful')::boolean, true) where id = 'default';
    end if;
    if v_cadence ? 'steps' then
      if jsonb_typeof(v_cadence -> 'steps') <> 'array' or jsonb_array_length(v_cadence -> 'steps') <> 4 then
        raise exception 'The cadence needs exactly four steps.' using errcode = '22023';
      end if;
      for r in select e.value from jsonb_array_elements(v_cadence -> 'steps') as e(value) loop
        v_step := (r.value ->> 'step')::integer;
        if v_step is null or v_step not between 0 and 3 or v_step = any (v_seen) then
          raise exception 'The cadence steps must be numbered 0 to 3, once each.' using errcode = '22023';
        end if;
        v_seen := v_seen || v_step;
        if btrim(coalesce(r.value ->> 'label', '')) = '' then
          raise exception 'Every cadence step needs a name.' using errcode = '22023';
        end if;
        if (r.value ->> 'offsetAmount')::integer is null or (r.value ->> 'offsetAmount')::integer < 0 then
          raise exception 'A cadence delay cannot be negative.' using errcode = '22023';
        end if;
        v_unit := r.value ->> 'offsetUnit';
        if v_unit is null or v_unit not in ('day', 'month') then
          raise exception 'A cadence delay is in days or months.' using errcode = '22023';
        end if;
        v_tpl := nullif(r.value ->> 'templateKey', '');
        if v_tpl is not null and not exists (select 1 from public.sms_templates where key = v_tpl) then
          raise exception 'A cadence step points at a text template that does not exist.' using errcode = '22023';
        end if;
        update public.cadence_steps
        set label = btrim(r.value ->> 'label'),
            offset_amount = (r.value ->> 'offsetAmount')::integer,
            offset_unit = v_unit::public.offset_unit,
            template_key = v_tpl
        where step = v_step;
      end loop;
    end if;
  end if;

  -- Referrer email wording
  if p_patch ? 'noticeTemplates' then
    if jsonb_typeof(p_patch -> 'noticeTemplates') <> 'array' then
      raise exception 'The referrer email wording is not valid.' using errcode = '22023';
    end if;
    if not (p_patch ? 'cadence') then v_summary := 'Referrer email wording updated'; end if;
    for r in select e.value from jsonb_array_elements(p_patch -> 'noticeTemplates') as e(value) loop
      v_kind := r.value ->> 'kind';
      if v_kind is null or v_kind not in (select unnest(enum_range(null::public.referrer_notification_kind))::text) then
        raise exception 'A referrer email type is not recognised.' using errcode = '22023';
      end if;
      if btrim(coalesce(r.value ->> 'name', '')) = '' then
        raise exception 'Every referrer email needs a name.' using errcode = '22023';
      end if;
      insert into public.notice_templates (kind, name, subject, body)
      values (v_kind::public.referrer_notification_kind, btrim(r.value ->> 'name'),
              coalesce(r.value ->> 'subject', ''), coalesce(r.value ->> 'body', ''))
      on conflict (kind) do update set name = excluded.name, subject = excluded.subject, body = excluded.body;
    end loop;
  end if;

  perform public.write_audit('settings_updated', 'settings', 'default', v_summary);
  return api.settings_get();
end;
$$;
revoke all on function api.settings_update(jsonb) from public, anon;
grant execute on function api.settings_update(jsonb) to authenticated;

-- ---------------------------------------------------------------------------
-- Text message templates (the keys are fixed: only the name and the wording change)
-- ---------------------------------------------------------------------------
create or replace function api.sms_templates_list()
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
  return coalesce((
    select jsonb_agg(jsonb_build_object('key', t.key, 'name', t.name, 'step', t.step, 'body', t.body, 'description', t.description)
                     order by t.step nulls last, t.key)
    from public.sms_templates t), '[]'::jsonb);
end;
$$;
revoke all on function api.sms_templates_list() from public, anon;
grant execute on function api.sms_templates_list() to authenticated;

create or replace function api.sms_template_save(p_key text, p_name text, p_body text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_row public.sms_templates;
begin
  perform public.require_permission('templates.edit');
  if btrim(coalesce(p_name, '')) = '' then raise exception 'Give the template a name.' using errcode = '22023'; end if;
  if btrim(coalesce(p_body, '')) = '' then raise exception 'The text message cannot be empty.' using errcode = '22023'; end if;

  update public.sms_templates set name = btrim(p_name), body = p_body where key = p_key returning * into v_row;
  if not found then
    raise exception 'That text template could not be found.' using errcode = 'P0002';
  end if;
  perform public.write_audit('settings_updated', 'sms_template', p_key, 'Text message template updated');
  return jsonb_build_object('key', v_row.key, 'name', v_row.name, 'step', v_row.step, 'body', v_row.body, 'description', v_row.description);
end;
$$;
revoke all on function api.sms_template_save(text, text, text) from public, anon;
grant execute on function api.sms_template_save(text, text, text) to authenticated;

-- ---------------------------------------------------------------------------
-- Audit list. Query: { entityId, entityType, limit }. Newest first, default 100, never more than 1,000.
-- ---------------------------------------------------------------------------
create or replace function api.audit_list(p_query jsonb default '{}'::jsonb)
returns jsonb
language plpgsql
stable
security invoker
set search_path = ''
as $$
declare
  v_entity_id text := nullif(btrim(p_query ->> 'entityId'), '');
  v_entity_type text := nullif(btrim(p_query ->> 'entityType'), '');
  v_limit integer := greatest(1, least(coalesce(nullif(p_query ->> 'limit', '')::integer, 100), 1000));
begin
  if not public.authorize('audit.view') then
    raise exception 'You do not have permission to do that.' using errcode = '42501';
  end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object('id', z.id, 'at', z.at, 'actorId', z.actor_id, 'actorName', z.actor_name,
                                        'action', z.action, 'entityType', z.entity_type, 'entityId', z.entity_id,
                                        'summary', z.summary) order by z.at desc, z.id)
    from (
      select a.*
      from public.audit_log a
      where (v_entity_id is null or a.entity_id = v_entity_id)
        and (v_entity_type is null or a.entity_type = v_entity_type)
      order by a.at desc, a.id
      limit v_limit
    ) z), '[]'::jsonb);
end;
$$;
revoke all on function api.audit_list(jsonb) from public, anon;
grant execute on function api.audit_list(jsonb) to authenticated;
