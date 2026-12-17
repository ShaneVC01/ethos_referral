-- phase4g_owner.test.sql
-- One definition of owner (migration 0059): the assigned person, otherwise the person who logged the latest contact.
-- Self contained. Fixture ids e1 to e3, patient surname Zzown.

do $$
begin
  if not (select bootstrap_completed from public.app_settings where id = 'default') then
    insert into auth.users (id, email, raw_user_meta_data)
    values ('00000000-0000-0000-0000-0000000000e0', 'founder4g@fixture.test', '{"full_name":"Fixture Founder"}');
  end if;
end $$;

insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-0000000000e1', 'adm4g.fixture@ethosorthodontics.com.au', '{"full_name":"Adm FourG"}'),
  ('00000000-0000-0000-0000-0000000000e2', 'one4g.fixture@ethosorthodontics.com.au', '{"full_name":"One FourG"}'),
  ('00000000-0000-0000-0000-0000000000e3', 'two4g.fixture@ethosorthodontics.com.au', '{"full_name":"Two FourG"}');
update public.profiles set role_key = 'admin' where auth_user_id = '00000000-0000-0000-0000-0000000000e1';
update public.profiles set role_key = 'agent' where auth_user_id in ('00000000-0000-0000-0000-0000000000e2', '00000000-0000-0000-0000-0000000000e3');

create temp table t_g (k text, v text);
grant all on t_g to public;
insert into t_g select 'one', id::text from public.profiles where auth_user_id = '00000000-0000-0000-0000-0000000000e2';
insert into t_g select 'two', id::text from public.profiles where auth_user_id = '00000000-0000-0000-0000-0000000000e3';

select pg_temp.as_user('00000000-0000-0000-0000-0000000000e1');
insert into t_g select 'r1', api.referral_create(jsonb_build_object('source', 'email', 'receivedAt', '2030-03-10T01:00:00Z', 'patientFirstName', 'One', 'patientLastName', 'Zzown')) ->> 'id';

-- 1. Nobody assigned and no contact: no owner.
select pg_temp.check_true((api.referral_get((select v from t_g where k = 'r1')::uuid) ->> 'ownerId') is null, '1.1 no owner when nobody is assigned and nothing is logged');
select pg_temp.check_true((api.referrals_list(jsonb_build_object('search', 'Zzown')) -> 'items' -> 0 ->> 'ownerId') is null, '1.2 the list shows no owner either');

-- 2. The latest contact's staff member is the owner.
select pg_temp.as_owner();
insert into public.contact_attempts (referral_id, step, channel, outcome, staff_id, at)
select (select v from t_g where k = 'r1')::uuid, 0, 'call', 'spoke_pt_parent', (select v from t_g where k = 'one')::uuid, now() - interval '2 days';
insert into public.contact_attempts (referral_id, step, channel, outcome, staff_id, at)
select (select v from t_g where k = 'r1')::uuid, 1, 'call', 'spoke_pt_parent', (select v from t_g where k = 'two')::uuid, now() - interval '1 day';
select pg_temp.as_user('00000000-0000-0000-0000-0000000000e1');
select pg_temp.check_true((api.referral_get((select v from t_g where k = 'r1')::uuid) ->> 'ownerId') = (select v from t_g where k = 'two'), '2.1 referral_get returns the latest contact staff as owner');
select pg_temp.check_true((api.referrals_list(jsonb_build_object('search', 'Zzown')) -> 'items' -> 0 ->> 'ownerId') = (select v from t_g where k = 'two'), '2.2 the list returns the same owner');
select pg_temp.check_true((api.referrals_list(jsonb_build_object('search', 'Zzown')) -> 'items' -> 0 ->> 'ownerInitials') is not null, '2.3 the list returns the owner initials');

-- 3. An assigned person wins over the latest contact.
select pg_temp.as_owner();
update public.referrals set assigned_to = (select v from t_g where k = 'one')::uuid where id = (select v from t_g where k = 'r1')::uuid;
select pg_temp.as_user('00000000-0000-0000-0000-0000000000e1');
select pg_temp.check_true((api.referral_get((select v from t_g where k = 'r1')::uuid) ->> 'ownerId') = (select v from t_g where k = 'one'), '3.1 an assigned person is the owner');
select pg_temp.check_true((api.referrals_list(jsonb_build_object('search', 'Zzown')) -> 'items' -> 0 ->> 'ownerId') = (select v from t_g where k = 'one'), '3.2 the list agrees');

-- 4. Owner filter (r1 is assigned to one, whose id is in t_g).
select pg_temp.check_true((api.referrals_list(jsonb_build_object('search', 'Zzown', 'ownerId', (select v from t_g where k = 'one'))) ->> 'total')::int = 1, '4.1 ownerId finds the assigned referral');
select pg_temp.check_true((api.referrals_list(jsonb_build_object('search', 'Zzown', 'ownerId', (select v from t_g where k = 'two'))) ->> 'total')::int = 0, '4.2 the earlier contact staff no longer owns it once someone is assigned');
select pg_temp.as_owner();
update public.referrals set assigned_to = null where id = (select v from t_g where k = 'r1')::uuid;
select pg_temp.as_user('00000000-0000-0000-0000-0000000000e1');
select pg_temp.check_true((api.referrals_list(jsonb_build_object('search', 'Zzown', 'ownerId', (select v from t_g where k = 'two'))) ->> 'total')::int = 1, '4.3 with nobody assigned the latest contact staff owns it');
select pg_temp.expect_error($$select api.referrals_list(jsonb_build_object('ownerId', 'not-a-uuid'))$$, '22023', '4.4 a bad owner id is refused');

-- 5. Type filter. r1 has no date of birth, so its type is not set.
select pg_temp.check_true((api.referrals_list(jsonb_build_object('search', 'Zzown', 'ageGroups', jsonb_build_array('none'))) ->> 'total')::int = 1, '5.1 none finds a referral with no type');
select pg_temp.check_true((api.referrals_list(jsonb_build_object('search', 'Zzown', 'ageGroups', jsonb_build_array('A', 'Y'))) ->> 'total')::int = 0, '5.2 other types do not match it');
select pg_temp.expect_error($$select api.referrals_list(jsonb_build_object('ageGroups', jsonb_build_array('X')))$$, '22023', '5.3 an unknown type is refused');

-- 6. Status counts ignore the status filter. r1 has the status new.
select pg_temp.check_true((api.referrals_summary(jsonb_build_object('search', 'Zzown', 'statuses', jsonb_build_array('booked'))) -> 'statuses' ->> 'new')::int = 1, '6.1 status counts ignore the status filter');
select pg_temp.check_true((api.referrals_summary(jsonb_build_object('search', 'Zzown', 'statuses', jsonb_build_array('booked'))) ->> 'total')::int = 0, '6.2 the total still follows the status filter');

-- 7. Owner counts ignore the owner filter. r1 now has no assignee, so the latest contact staff (two) owns it.
select pg_temp.check_true((api.referrals_summary(jsonb_build_object('search', 'Zzown', 'ownerId', (select v from t_g where k = 'one'))) -> 'owners' ->> (select v from t_g where k = 'two'))::int = 1, '7.1 owner counts ignore the owner filter');
select pg_temp.check_true((api.referrals_summary(jsonb_build_object('search', 'Zzown', 'ownerId', (select v from t_g where k = 'one'))) ->> 'total')::int = 0, '7.2 the total still follows the owner filter');
select pg_temp.check_true((api.queue_page(jsonb_build_object('search', 'Zzown', 'ownerId', (select v from t_g where k = 'one'), 'asOf', '2030-03-20T01:00:00Z')) -> 'ownerCounts') is not null, '7.3 the work queue returns owner counts');

-- 8. The audit trail says what changed, from what to what (migration 0064). r1 is owned by two (latest contact), no assignee.
select api.batch_run(jsonb_build_object('selection', jsonb_build_object('kind', 'ids', 'ids', jsonb_build_array((select v from t_g where k = 'r1'))),
  'params', jsonb_build_object('action', 'assign_owner', 'staffId', (select v from t_g where k = 'one'))));
select pg_temp.as_owner();
select pg_temp.check_true(exists (select 1 from public.audit_log where entity_id = (select v from t_g where k = 'r1') and summary = 'Owner changed from Two FourG to One FourG'), '8.1 an owner change says from whom to whom');
select pg_temp.check_true(not exists (select 1 from public.audit_log where entity_id = (select v from t_g where k = 'r1') and summary = 'Owner changed in batch'), '8.2 the vague batch entry is gone');

insert into public.clinics (code, name) values ('ZOC', 'Zzown Clinic');
insert into t_g select 'clinic', id::text from public.clinics where code = 'ZOC';
select pg_temp.as_user('00000000-0000-0000-0000-0000000000e1');
select api.referral_update_details((select v from t_g where k = 'r1')::uuid, jsonb_build_object('preferredClinicId', (select v from t_g where k = 'clinic')));
select pg_temp.as_owner();
select pg_temp.check_true(exists (select 1 from public.audit_log where entity_id = (select v from t_g where k = 'r1') and summary = 'Patient details updated: Preferred clinic changed from not set to Zzown Clinic'), '8.3 a clinic change says from and to');

select pg_temp.as_user('00000000-0000-0000-0000-0000000000e1');
select api.contact_log(jsonb_build_object('referralId', (select v from t_g where k = 'r1'), 'step', 0, 'channel', 'call', 'outcome', 'spoke_pt_parent'));
select pg_temp.as_owner();
select pg_temp.check_true(exists (select 1 from public.audit_log where entity_type = 'contact_attempt' and summary like 'Contact logged: spoke_pt_parent (call, SMS). Progress moved from SMS to 1st call%'), '8.4 a logged contact says how the progress moved');
