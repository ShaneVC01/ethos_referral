-- phase2a_reference.test.sql
-- Reference data functions: lookups, staff, settings, text templates and the audit list (migration 0006).
-- Self contained, rolled back, safe on a populated database. See scripts/db-test.mjs.

-- ---------------------------------------------------------------------------
-- Setup (as the table owner)
-- ---------------------------------------------------------------------------
do $$
begin
  if not (select bootstrap_completed from public.app_settings where id = 'default') then
    insert into auth.users (id, email, raw_user_meta_data)
    values ('00000000-0000-0000-0000-0000000000f1', 'founder2@fixture.test', '{"full_name":"Fixture Founder Two"}');
  end if;
end $$;

insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-0000000000c1', 'mia.manager@ethosorthodontics.com.au', '{"full_name":"Mia Manager"}'),
  ('00000000-0000-0000-0000-0000000000c2', 'ann.agent@ethosorthodontics.com.au', '{"full_name":"Ann Agent"}'),
  ('00000000-0000-0000-0000-0000000000c3', 'dee.off@ethosorthodontics.com.au', '{"full_name":"Dee Off"}');
update public.profiles set role_key = 'manager' where auth_user_id = '00000000-0000-0000-0000-0000000000c1';
update public.profiles set role_key = 'agent' where auth_user_id in ('00000000-0000-0000-0000-0000000000c2', '00000000-0000-0000-0000-0000000000c3');
update public.profiles set status = 'deactivated' where auth_user_id = '00000000-0000-0000-0000-0000000000c3';

-- ---------------------------------------------------------------------------
-- 9. Who may call what
-- ---------------------------------------------------------------------------
select pg_temp.as_anon();
select pg_temp.expect_error($$select api.lookups_get()$$, '42501', '9.1 anon cannot read lookups');
select pg_temp.expect_error($$select api.settings_get()$$, '42501', '9.2 anon cannot read settings');
select pg_temp.expect_error($$select api.audit_list()$$, '42501', '9.3 anon cannot read the audit list');
select pg_temp.expect_error($$select api.users_create('X', 'Y', 'x@example.test', 'agent')$$, '42501', '9.4 anon cannot create users');
select pg_temp.as_owner();

select pg_temp.as_user('00000000-0000-0000-0000-0000000000c3');
select pg_temp.expect_error($$select api.lookups_get()$$, '42501', '9.5 a deactivated user reads nothing');
select pg_temp.expect_error($$select api.settings_get()$$, '42501', '9.6 a deactivated user cannot read settings');
select pg_temp.as_owner();

select pg_temp.as_user('00000000-0000-0000-0000-0000000000c2');
select pg_temp.check_true(jsonb_typeof(api.lookups_get() -> 'staff') = 'array', '9.7 an agent reads the lookups');
select pg_temp.check_true(jsonb_array_length(api.settings_get() -> 'cadence' -> 'steps') = 4, '9.8 an agent reads the four cadence steps');
select pg_temp.check_true(position('bootstrap' in api.settings_get()::text) = 0 and position('allowedEmail' in api.settings_get()::text) = 0,
  '9.9 settings do not expose the registration fields');
select pg_temp.check_true(jsonb_array_length(api.sms_templates_list()) >= 1, '9.10 an agent reads the text templates');
select pg_temp.check_true(jsonb_typeof(api.staff_list()) = 'array', '9.11 an agent reads the staff list');
select pg_temp.check_true(jsonb_typeof(api.audit_list()) = 'array', '9.12 an agent reads the audit list');
select pg_temp.expect_error($$select api.lookups_update('{"clinics":[]}'::jsonb)$$, '42501', '9.13 an agent cannot change lookups');
select pg_temp.expect_error($$select api.users_create('Nope', 'Nope', 'nope@example.test', 'agent')$$, '42501', '9.14 an agent cannot create users');
select pg_temp.expect_error($$select api.settings_update('{"idleLockMinutes":5}'::jsonb)$$, '42501', '9.15 an agent cannot change settings');
select pg_temp.expect_error($$select api.settings_update('{"cadence":{}}'::jsonb)$$, '42501', '9.16 an agent cannot change the cadence');
select pg_temp.expect_error($$select api.settings_update('{"noticeTemplates":[]}'::jsonb)$$, '42501', '9.17 an agent cannot change referrer email wording');
select pg_temp.expect_error($$select api.sms_template_save('coax_2', 'N', 'B')$$, '42501', '9.18 an agent cannot change a text template');
select pg_temp.as_owner();

-- ---------------------------------------------------------------------------
-- 10. Lookups (a manager)
-- ---------------------------------------------------------------------------
select pg_temp.as_user('00000000-0000-0000-0000-0000000000c1');

select api.lookups_update(jsonb_build_object(
  'clinics', jsonb_build_array(jsonb_build_object('id', 'new_c1', 'code', 'ZZ1', 'name', 'Zed Clinic', 'openedOn', '2026-01-05', 'active', true)),
  'orthodontists', jsonb_build_array(jsonb_build_object('id', 'new_o1', 'shortCode', 'ZO', 'fullName', 'Zed Ortho', 'startDate', null, 'active', true, 'notes', null)),
  'clinicAliases', jsonb_build_array(jsonb_build_object('alias', 'ZEDCLIN', 'clinicId', 'new_c1')),
  'orthoAliases', jsonb_build_array(jsonb_build_object('alias', 'ZO1', 'orthodontistId', 'new_o1', 'confirmed', false)),
  'roster', jsonb_build_array(jsonb_build_object('id', 'ros_x', 'clinicId', 'new_c1', 'weekday', 2, 'orthodontistId', 'new_o1', 'notes', 'Tuesdays'))
));

select pg_temp.check_true((select count(*) from public.clinics where code = 'ZZ1' and name = 'Zed Clinic') = 1, '10.1 a new clinic is added');
select pg_temp.check_true((select count(*) from public.clinic_aliases a join public.clinics c on c.id = a.clinic_id where a.alias = 'ZEDCLIN' and c.code = 'ZZ1') = 1,
  '10.2 an alias that named a temporary clinic id points at the real clinic');
select pg_temp.check_true((select count(*) from public.clinic_roster r join public.clinics c on c.id = r.clinic_id join public.orthodontists o on o.id = r.orthodontist_id
                           where c.code = 'ZZ1' and o.short_code = 'ZO' and r.weekday = 2 and r.notes = 'Tuesdays') = 1,
  '10.3 a roster entry that named temporary ids points at the real rows');
select pg_temp.check_true((select not confirmed from public.ortho_aliases where alias = 'ZO1'), '10.4 an unconfirmed orthodontist alias keeps its flag');
select pg_temp.check_true((select count(*) from public.clinic_aliases) = 1 and (select count(*) from public.clinic_roster) = 1,
  '10.5 aliases and the roster are replaced exactly');

do $$
declare
  v jsonb;
  c jsonb;
  cid text;
begin
  v := api.lookups_get();
  select e into c from jsonb_array_elements(v -> 'clinics') as e where e ->> 'code' = 'ZZ1';
  perform pg_temp.check_true(c ->> 'id' ~ '^[0-9a-f]{8}-[0-9a-f]{4}-', '10.6 the returned lookups carry real ids');
  cid := c ->> 'id';

  -- Saving again with the real id updates the row. It must not add a second clinic.
  perform api.lookups_update(jsonb_build_object('clinics', jsonb_build_array(c || jsonb_build_object('name', 'Zed Clinic Renamed'))));
  perform pg_temp.check_true((select count(*) from public.clinics where code = 'ZZ1') = 1, '10.7 saving a clinic again does not add a duplicate');
  perform pg_temp.check_true((select name from public.clinics where id = cid::uuid) = 'Zed Clinic Renamed', '10.8 the clinic is renamed');
  perform pg_temp.check_true((select count(*) from public.clinic_aliases where alias = 'ZEDCLIN') = 1 and (select count(*) from public.clinic_roster) = 1,
    '10.9 collections that are not in the request are left alone');

  -- Duplicate aliases, ignoring letter case
  perform pg_temp.expect_error(
    format($f$select api.lookups_update(%L::jsonb)$f$,
      jsonb_build_object('clinicAliases', jsonb_build_array(jsonb_build_object('alias', 'abc', 'clinicId', cid), jsonb_build_object('alias', 'ABC', 'clinicId', cid)))::text),
    '22023', '10.10 the same alias twice, in different letter case, is refused');
  -- Case only change of an alias
  perform api.lookups_update(jsonb_build_object('clinicAliases', jsonb_build_array(jsonb_build_object('alias', 'ZedClin', 'clinicId', cid))));
  perform pg_temp.check_true((select count(*) from public.clinic_aliases) = 1 and (select alias from public.clinic_aliases) = 'ZedClin',
    '10.11 changing only the letter case of an alias works');
  -- An alias that points nowhere
  perform pg_temp.expect_error(
    $f$select api.lookups_update('{"clinicAliases":[{"alias":"GHOST","clinicId":"00000000-0000-0000-0000-00000000dead"}]}'::jsonb)$f$,
    '22023', '10.12 an alias for a clinic that does not exist is refused');
  perform pg_temp.expect_error(
    $f$select api.lookups_update('{"clinics":[{"id":"new_x","code":"Q","name":""}]}'::jsonb)$f$,
    '22023', '10.13 a clinic without a name is refused');
  perform pg_temp.expect_error(
    $f$select api.lookups_update('{"clinics":[{"id":"new_y","code":"ZZ1","name":"Same code"}]}'::jsonb)$f$,
    '23505', '10.14 a clinic code that is already used is refused');
  perform pg_temp.expect_error(
    format($f$select api.lookups_update(%L::jsonb)$f$,
      jsonb_build_object('roster', jsonb_build_array(jsonb_build_object('clinicId', cid, 'weekday', 6, 'orthodontistId', (select id from public.orthodontists where short_code = 'ZO'))))::text),
    '22023', '10.15 a roster day outside Monday to Friday is refused');
  perform pg_temp.expect_error(
    $f$select api.lookups_update('{"roster":[{"clinicId":"00000000-0000-0000-0000-00000000dead","weekday":1,"orthodontistId":"00000000-0000-0000-0000-00000000dead"}]}'::jsonb)$f$,
    '22023', '10.16 a roster entry for unknown rows is refused');
  perform pg_temp.expect_error($f$select api.lookups_update('[]'::jsonb)$f$, '22023', '10.17 a request that is not an object is refused');
end $$;

select api.lookups_update('{"clinicAliases":[],"roster":[],"orthoAliases":[]}'::jsonb);
select pg_temp.check_true((select count(*) from public.clinic_aliases) = 0 and (select count(*) from public.clinic_roster) = 0 and (select count(*) from public.ortho_aliases) = 0,
  '10.18 empty lists remove every alias and roster entry');
select pg_temp.check_true(exists (select 1 from jsonb_array_elements(api.audit_list('{"entityType":"lookups"}')) as e where e ->> 'summary' = 'Clinics, orthodontists or roster updated'),
  '10.19 saving lookups writes a plain language audit row');

-- 11. (moved) People are one table now. Adding, editing and registering them is covered by phase4_preload_users.test.sql.

-- ---------------------------------------------------------------------------
-- 12. Settings, cadence, referrer email wording and text templates (a manager)
-- ---------------------------------------------------------------------------
select api.settings_update('{"idleLockMinutes":30}'::jsonb);
select pg_temp.check_true((api.settings_get() ->> 'idleLockMinutes')::int = 30, '12.1 the idle lock is saved');
select pg_temp.expect_error($$select api.settings_update('{"idleLockMinutes":0}'::jsonb)$$, '22023', '12.2 an idle lock of 0 is refused');
select pg_temp.expect_error($$select api.settings_update('{"idleLockMinutes":121}'::jsonb)$$, '22023', '12.3 an idle lock over 120 is refused');
select pg_temp.expect_error($$select api.settings_update('[]'::jsonb)$$, '22023', '12.4 a settings request that is not an object is refused');

do $$
declare
  v jsonb;
  steps jsonb;
  first_kind text := (enum_range(null::public.referrer_notification_kind))[1]::text;
  tpl text := (select key from public.sms_templates order by key limit 1);
begin
  v := api.settings_get();
  steps := v -> 'cadence' -> 'steps';
  perform pg_temp.check_true(jsonb_array_length(steps) = 4, '12.5 four cadence steps come back');

  -- Change step 1 only: label and delay
  perform api.settings_update(jsonb_build_object('cadence', jsonb_build_object(
    'steps', (select jsonb_agg(case when (s ->> 'step')::int = 1 then s || '{"label":"Day 2 call","offsetAmount":2}'::jsonb else s end order by (s ->> 'step')::int)
              from jsonb_array_elements(steps) as s))));
  perform pg_temp.check_true((select label from public.cadence_steps where step = 1) = 'Day 2 call'
    and (select offset_amount from public.cadence_steps where step = 1) = 2, '12.6 a cadence step is saved');
  perform pg_temp.check_true((select count(*) from public.cadence_steps where label = 'Day 2 call') = 1, '12.7 only that step changed');

  perform pg_temp.expect_error($f$select api.settings_update('{"cadence":{"steps":[]}}'::jsonb)$f$, '22023', '12.8 a cadence with fewer than four steps is refused');
  perform pg_temp.expect_error(
    format($f$select api.settings_update(%L::jsonb)$f$,
      jsonb_build_object('cadence', jsonb_build_object('steps', (select jsonb_agg(s || '{"offsetUnit":"week"}'::jsonb) from jsonb_array_elements(steps) as s)))::text),
    '22023', '12.9 a delay in weeks is refused');
  perform pg_temp.expect_error(
    format($f$select api.settings_update(%L::jsonb)$f$,
      jsonb_build_object('cadence', jsonb_build_object('steps', (select jsonb_agg(s || '{"templateKey":"no_such_template"}'::jsonb) from jsonb_array_elements(steps) as s)))::text),
    '22023', '12.10 a cadence step pointing at a missing template is refused');
  perform pg_temp.check_true((select count(*) from public.cadence_steps where label = 'Day 2 call') = 1, '12.11 a refused cadence save changes nothing');

  -- Referrer email wording
  perform api.settings_update(jsonb_build_object('noticeTemplates', jsonb_build_array(
    jsonb_build_object('kind', first_kind, 'name', 'Test notice', 'subject', 'Subject', 'body', 'Body'))));
  perform pg_temp.check_true(exists (select 1 from jsonb_array_elements(api.settings_get() -> 'noticeTemplates') as t where t ->> 'name' = 'Test notice' and t ->> 'kind' = first_kind),
    '12.12 referrer email wording is saved');
  perform pg_temp.expect_error($f$select api.settings_update('{"noticeTemplates":[{"kind":"made_up","name":"X","subject":"","body":""}]}'::jsonb)$f$,
    '22023', '12.13 an unknown referrer email type is refused');

  -- Text templates
  perform api.sms_template_save(tpl, 'Renamed template', 'Hi {patientFirstName}');
  perform pg_temp.check_true((select body from public.sms_templates where key = tpl) = 'Hi {patientFirstName}', '12.14 a text template is saved');
  perform pg_temp.expect_error(format($f$select api.sms_template_save(%L, 'N', '   ')$f$, tpl), '22023', '12.15 an empty text message is refused');
  perform pg_temp.expect_error($f$select api.sms_template_save('no_such_key', 'N', 'B')$f$, 'P0002', '12.16 an unknown template key is not found');
end $$;

-- ---------------------------------------------------------------------------
-- 13. Audit list
-- ---------------------------------------------------------------------------
select pg_temp.check_true(jsonb_array_length(api.audit_list('{"entityType":"lookups"}')) >= 1, '13.1 the audit list filters by entity type');
select pg_temp.check_true(jsonb_array_length(api.audit_list('{"limit":1}')) = 1, '13.2 the audit list honours a limit');
select pg_temp.check_true(jsonb_array_length(api.audit_list('{"limit":999999}')) <= 1000, '13.3 the audit list never returns more than 1,000 rows');
select pg_temp.check_true(
  (select (e ->> 'at')::timestamptz from jsonb_array_elements(api.audit_list('{"limit":2}')) with ordinality as t(e, n) where n = 1)
  >= (select (e ->> 'at')::timestamptz from jsonb_array_elements(api.audit_list('{"limit":2}')) with ordinality as t(e, n) where n = 2),
  '13.4 the audit list is newest first');
select pg_temp.check_true(
  not exists (select 1 from jsonb_array_elements(api.audit_list('{"limit":1000}')) as e where (e ->> 'summary') ~* '(old|new) value|changed from'),
  '13.5 audit summaries carry no old or new values');

select pg_temp.as_owner();
