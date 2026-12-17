-- phase3g_dashboard.test.sql
-- api.dashboard_overview (migration 0056): one year at a time. Self contained and rolled back. The fixtures sit in 2001 and 2002,
-- years nobody has real referrals in, so every exact count is safe on a populated database. Fixture ids end in b5, b6, b7 and b8;
-- patient surname "Zzdash".

create temp table if not exists t_ids (k text primary key, v text);
grant all on t_ids to public;
create temp table t_dash (k text primary key, j jsonb);
grant all on t_dash to public;

do $$
begin
  if not (select bootstrap_completed from public.app_settings where id = 'default') then
    insert into auth.users (id, email, raw_user_meta_data)
    values ('00000000-0000-0000-0000-0000000000b8', 'founder12@fixture.test', '{"full_name":"Fixture Founder Twelve"}');
  end if;
end $$;
insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-0000000000b5', 'zzdash.admin@ethosorthodontics.com.au', '{"full_name":"Zzdash Admin"}'),
  ('00000000-0000-0000-0000-0000000000b6', 'zzdash.agent@ethosorthodontics.com.au', '{"full_name":"Zzdash Agent"}'),
  ('00000000-0000-0000-0000-0000000000b7', 'zzdash.manager@ethosorthodontics.com.au', '{"full_name":"Zzdash Manager"}');
update public.profiles set role_key = 'admin' where auth_user_id = '00000000-0000-0000-0000-0000000000b5';
update public.profiles set role_key = 'agent' where auth_user_id = '00000000-0000-0000-0000-0000000000b6';
update public.profiles set role_key = 'manager' where auth_user_id = '00000000-0000-0000-0000-0000000000b7';
-- Earlier files in the same run edit role grants (phase3d). Put back what this file relies on: agents have no dashboard, managers have it.
delete from public.role_permissions where role_key = 'agent' and permission_key = 'dashboard.view';
insert into public.role_permissions (role_key, permission_key) values ('manager', 'dashboard.view') on conflict do nothing;

insert into public.clinics (code, name) values ('ZZG', 'Zzdash Clinic');
insert into t_ids select 'd_clinic', id::text from public.clinics where code = 'ZZG';

create function pg_temp.dcand(p_first text, p_phone text, p_at timestamptz, p_extra jsonb default '{}'::jsonb) returns jsonb language sql stable as $$
  select jsonb_build_object(
    'receivedAt', to_char(p_at at time zone 'Australia/Brisbane', 'YYYY-MM-DD"T"HH24:MI:SS"+10:00"'), 'source', 'other', 'submissionType', 'new_appointment',
    'patientFirstName', p_first, 'patientLastName', 'Zzdash', 'dob', null, 'phone', p_phone,
    'contactPerson', null, 'email', null, 'address', null,
    'preferredClinicId', (select v from t_ids where k = 'd_clinic'), 'preferredClinicIsNearest', false,
    'preferredOrthodontistId', null, 'preferredOrthodontistIsNextAvailable', false,
    'referrerId', null, 'referrerText', null, 'comments', null, 'ageGroup', null,
    'flags', jsonb_build_object('urgent', false, 'existingPatient', false, 'sibling', false, 'hcf', false,
                                'languageSupport', false, 'femaleOrthoRequested', false)) || p_extra
$$;
grant execute on function pg_temp.dcand(text, text, timestamptz, jsonb) to public;

insert into public.referrers (id, first_name, last_name, type, segment, primary_clinic_id, total_referrals, total_started) values
  ('R9300001', 'Zzdash', 'Doc', 'Dental Surgeon', 'Active', (select id from public.clinics where code = 'ZZG'), 10, 8),
  ('R9300003', 'Zzpatd', 'Person', 'Patient referrer', 'Active', null, 1, 1);

-- Selected year 2002. Brisbane is UTC+10, so 31 January 23:59 Brisbane is January and 1 March 00:30 Brisbane is March.
select public.insert_referral(public.referral_clean_input(pg_temp.dcand('D1', '0400000401', '2002-01-31T13:59:00Z', '{"referrerId":"R9300001"}'::jsonb)), 'booked', 2, 'EDGE-D1', '2002-02-02T01:00:00Z', 'booked', null);
select public.insert_referral(public.referral_clean_input(pg_temp.dcand('D2', '0400000402', '2002-02-28T14:30:00Z', '{"referrerId":"R9300001"}'::jsonb)), 'booked', 3, 'EDGE-D2', '2002-03-05T01:00:00Z', 'booked', null);
select public.insert_referral(public.referral_clean_input(pg_temp.dcand('D3', '0400000403', '2002-03-15T02:00:00Z', '{"referrerId":"R9300001"}'::jsonb)), 'declined', 4, null, null, 'declined', null);
select public.insert_referral(public.referral_clean_input(pg_temp.dcand('D4', '0400000404', '2002-06-10T02:00:00Z', '{"referrerId":"R9300003"}'::jsonb)), 'contacting', 1, null, null, null, null);
-- Previous year 2001: March has two referrals and one is booked.
select public.insert_referral(public.referral_clean_input(pg_temp.dcand('D5', '0400000405', '2001-03-10T02:00:00Z')), 'booked', 2, 'EDGE-D5', '2001-03-12T01:00:00Z', 'booked', null);
select public.insert_referral(public.referral_clean_input(pg_temp.dcand('D6', '0400000406', '2001-03-12T02:00:00Z')), 'contacting', 1, null, null, null, null);

-- 1. Who may look
select pg_temp.as_user('00000000-0000-0000-0000-0000000000b6');
select pg_temp.expect_error($$select api.dashboard_overview('{"year":2002}'::jsonb)$$, '42501', '1.1 an agent has no dashboard');
select pg_temp.as_anon();
select pg_temp.expect_error($$select api.dashboard_overview('{"year":2002}'::jsonb)$$, '42501', '1.2 anon has no dashboard');

select pg_temp.as_user('00000000-0000-0000-0000-0000000000b7');
select pg_temp.expect_error($$select api.dashboard_overview('{"year":"abc"}'::jsonb)$$, '22023', '2.1 a year that is not a number is refused');
select pg_temp.expect_error($$select api.dashboard_overview('{"year":1999}'::jsonb)$$, '22023', '2.2 a year before 2000 is refused');
select pg_temp.expect_error($$select api.dashboard_overview('{"year":9999}'::jsonb)$$, '22023', '2.3 a future year is refused');

-- 3. The numbers (a manager holds dashboard.view)
insert into t_dash select 'y2002', api.dashboard_overview('{"year":2002}'::jsonb);
insert into t_dash select 'dflt', api.dashboard_overview('{}'::jsonb);
select pg_temp.as_owner();

select pg_temp.check_true(
  (select j ->> 'year' from t_dash where k = 'y2002') = '2002' and (select j ->> 'previousYear' from t_dash where k = 'y2002') = '2001'
  and jsonb_array_length((select j -> 'months' from t_dash where k = 'y2002')) = 12,
  '3.1 the selected year, the year before and twelve months');
select pg_temp.check_true(
  (select (j -> 'months' -> 0 ->> 'received')::int from t_dash where k = 'y2002') = 1
  and (select (j -> 'months' -> 0 ->> 'booked')::int from t_dash where k = 'y2002') = 1
  and (select (j -> 'months' -> 1 ->> 'received')::int from t_dash where k = 'y2002') = 0,
  '3.2 31 January 23:59 Brisbane counts in January, and February is empty');
select pg_temp.check_true(
  (select (j -> 'months' -> 2 ->> 'received')::int from t_dash where k = 'y2002') = 2
  and (select (j -> 'months' -> 2 ->> 'booked')::int from t_dash where k = 'y2002') = 1,
  '3.3 1 March 00:30 Brisbane (still 28 February in UTC) counts in March, with one of the two booked');
select pg_temp.check_true(
  (select (j -> 'months' -> 2 ->> 'previousReceived')::int from t_dash where k = 'y2002') = 2
  and (select (j -> 'months' -> 2 ->> 'previousBooked')::int from t_dash where k = 'y2002') = 1
  and (select (j -> 'months' -> 0 ->> 'previousReceived')::int from t_dash where k = 'y2002') = 0,
  '3.4 the previous year is the same month a year earlier');
select pg_temp.check_true(
  (select count(*) from t_dash d, jsonb_array_elements(d.j -> 'statusByMonth') e where d.k = 'y2002' and (e ->> 'month')::int = 3 and e ->> 'status' = 'booked' and (e ->> 'count')::int = 1) = 1
  and (select count(*) from t_dash d, jsonb_array_elements(d.j -> 'statusByMonth') e where d.k = 'y2002' and (e ->> 'month')::int = 3 and e ->> 'status' = 'declined' and (e ->> 'count')::int = 1) = 1
  and (select count(*) from t_dash d, jsonb_array_elements(d.j -> 'statusByMonth') e where d.k = 'y2002' and (e ->> 'month')::int = 6 and e ->> 'status' = 'contacting') = 1
  and (select coalesce(sum((e ->> 'count')::int), 0) from t_dash d, jsonb_array_elements(d.j -> 'statusByMonth') e where d.k = 'y2002') = 4,
  '3.5 status by month covers the selected year only');
select pg_temp.check_true(
  (select (j -> 'byClinic' -> 0 ->> 'label') from t_dash where k = 'y2002') = 'Zzdash Clinic'
  and (select (j -> 'byClinic' -> 0 ->> 'received')::int from t_dash where k = 'y2002') = 4
  and (select (j -> 'byClinic' -> 0 ->> 'booked')::int from t_dash where k = 'y2002') = 2
  and (select (j -> 'byOrtho' -> 0 ->> 'label') from t_dash where k = 'y2002') = 'Not set'
  and (select (j -> 'byOrtho' -> 0 ->> 'received')::int from t_dash where k = 'y2002') = 4,
  '3.6 by clinic and by orthodontist count the selected year');
select pg_temp.check_true(
  (select j ->> 'year' from t_dash where k = 'dflt') = extract(year from now() at time zone 'Australia/Brisbane')::int::text
  and (select (j -> 'years' ->> 0) from t_dash where k = 'dflt') = extract(year from now() at time zone 'Australia/Brisbane')::int::text
  and (select j -> 'years' from t_dash where k = 'dflt') @> '[2002, 2001]'::jsonb,
  '3.7 the year defaults to the current year and the list runs from it back past the earliest referral');
select pg_temp.check_true(
  jsonb_array_length((select j -> 'topReferrers' from t_dash where k = 'y2002')) = 1
  and (select j -> 'topReferrers' -> 0 ->> 'label' from t_dash where k = 'y2002') = 'Zzdash Doc'
  and (select (j -> 'topReferrers' -> 0 ->> 'received')::int from t_dash where k = 'y2002') = 3
  and (select (j -> 'topReferrers' -> 0 ->> 'booked')::int from t_dash where k = 'y2002') = 2,
  '3.9 top referrers name professionals only, with received and booked');
select pg_temp.check_true(to_regprocedure('api.dashboard_metrics(jsonb)') is null, '3.8 the old dashboard function is gone');
