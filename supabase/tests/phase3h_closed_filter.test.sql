-- phase3h_closed_filter.test.sql
-- The closedFrom and closedTo filter keys (migration 0021) on the shared referral filter. Self contained and rolled back.
-- Fixture user ...c5, clinic ZZC, patient surname "Zzclosed". Every count is taken with the fixture clinic selected.

create temp table if not exists t_ids (k text primary key, v text);
grant all on t_ids to public;

do $$
begin
  if not (select bootstrap_completed from public.app_settings where id = 'default') then
    insert into auth.users (id, email, raw_user_meta_data)
    values ('00000000-0000-0000-0000-0000000000c4', 'founder13@fixture.test', '{"full_name":"Fixture Founder Thirteen"}');
  end if;
end $$;
insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-0000000000c5', 'zzclosed.admin@ethosorthodontics.com.au', '{"full_name":"Zzclosed Admin"}');
update public.profiles set role_key = 'admin' where auth_user_id = '00000000-0000-0000-0000-0000000000c5';

insert into public.clinics (code, name) values ('ZZC', 'Zzclosed Clinic');
insert into t_ids select 'c_clinic', id::text from public.clinics where code = 'ZZC';

create function pg_temp.ccand(p_first text, p_phone text) returns jsonb language sql stable as $$
  select jsonb_build_object(
    'receivedAt', to_char(now() at time zone 'Australia/Brisbane', 'YYYY-MM-DD"T"HH24:MI:SS"+10:00"'), 'source', 'other', 'submissionType', 'new_appointment',
    'patientFirstName', p_first, 'patientLastName', 'Zzclosed', 'dob', null, 'phone', p_phone,
    'contactPerson', null, 'email', null, 'address', null,
    'preferredClinicId', (select v from t_ids where k = 'c_clinic'), 'preferredClinicIsNearest', false,
    'preferredOrthodontistId', null, 'preferredOrthodontistIsNextAvailable', false,
    'referrerId', null, 'referrerText', null, 'comments', null, 'ageGroup', null,
    'flags', jsonb_build_object('urgent', false, 'existingPatient', false, 'sibling', false, 'hcf', false,
                                'languageSupport', false, 'femaleOrthoRequested', false))
$$;
grant execute on function pg_temp.ccand(text, text) to public;

-- Three do not contact referrals closed on 2026-01-10, 2026-01-31 and 2026-02-01, and one open referral with no closed date.
select public.insert_referral(public.referral_clean_input(pg_temp.ccand('C1', '0400000501')), 'do_not_contact', 1, null, null, 'do_not_contact', null);
select public.insert_referral(public.referral_clean_input(pg_temp.ccand('C2', '0400000502')), 'do_not_contact', 1, null, null, 'do_not_contact', null);
select public.insert_referral(public.referral_clean_input(pg_temp.ccand('C3', '0400000503')), 'do_not_contact', 1, null, null, 'do_not_contact', null);
select public.insert_referral(public.referral_clean_input(pg_temp.ccand('C4', '0400000504')), 'contacting', 1, null, null, null, null);
update public.referrals set closed_at = '2026-01-10 09:00+10' where patient_first_name = 'C1' and patient_last_name = 'Zzclosed';
update public.referrals set closed_at = '2026-01-31 23:30+10' where patient_first_name = 'C2' and patient_last_name = 'Zzclosed';
update public.referrals set closed_at = '2026-02-01 00:30+10' where patient_first_name = 'C3' and patient_last_name = 'Zzclosed';

create temp table t_cf (k text primary key, j jsonb);
grant all on t_cf to public;

select pg_temp.as_user('00000000-0000-0000-0000-0000000000c5');
insert into t_cf select 'january', api.referrals_list(jsonb_build_object('statuses', jsonb_build_array('do_not_contact'), 'clinicId', (select v from t_ids where k = 'c_clinic'), 'closedFrom', '2026-01-01', 'closedTo', '2026-01-31'));
insert into t_cf select 'from', api.referrals_list(jsonb_build_object('statuses', jsonb_build_array('do_not_contact'), 'clinicId', (select v from t_ids where k = 'c_clinic'), 'closedFrom', '2026-02-01'));
insert into t_cf select 'none', api.referrals_list(jsonb_build_object('clinicId', (select v from t_ids where k = 'c_clinic')));
insert into t_cf select 'summary', api.referrals_summary(jsonb_build_object('clinicId', (select v from t_ids where k = 'c_clinic'), 'closedFrom', '2026-01-01', 'closedTo', '2026-01-31', 'asOf', now()::text));
select pg_temp.as_owner();

select pg_temp.check_true((select (j ->> 'total')::int = 2 from t_cf where k = 'january'), '90.1 a closed month keeps the two referrals closed in January, last day included');
select pg_temp.check_true((select (j ->> 'total')::int = 1 from t_cf where k = 'from' ), '90.2 closedFrom alone keeps the referral closed on 1 February');
select pg_temp.check_true((select (j ->> 'total')::int = 4 from t_cf where k = 'none'), '90.3 without a closed date the open referral is still listed');
select pg_temp.check_true((select (j ->> 'total')::int = 2 from t_cf where k = 'summary'), '90.4 the summary reads the same closed filter');

select pg_temp.as_user('00000000-0000-0000-0000-0000000000c5');
select pg_temp.expect_error($$select api.referrals_list('{"closedFrom":"31/01/2026"}')$$, '22023', '90.5 a badly written closed date is refused');
select pg_temp.as_owner();
