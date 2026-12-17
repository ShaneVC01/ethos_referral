-- phase4b_timeline.test.sql
-- Contact timeline and actions (migration 0041): a contact for the current or a later step moves the cadence past it,
-- an earlier step or an extra text does not, and staff can add and delete their own text templates.
-- Self contained. Fixture ids f6 and f7, patient surname Zzfourb.

do $$
begin
  if not (select bootstrap_completed from public.app_settings where id = 'default') then
    insert into auth.users (id, email, raw_user_meta_data)
    values ('00000000-0000-0000-0000-0000000000f0', 'founder4b@fixture.test', '{"full_name":"Fixture Founder"}');
  end if;
end $$;

insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-0000000000f6', 'adm4b.fixture@ethosorthodontics.com.au', '{"full_name":"Adm FourB"}'),
  ('00000000-0000-0000-0000-0000000000f7', 'agt4b.fixture@ethosorthodontics.com.au', '{"full_name":"Agt FourB"}');
update public.profiles set role_key = 'admin' where auth_user_id = '00000000-0000-0000-0000-0000000000f6';
update public.profiles set role_key = 'agent' where auth_user_id = '00000000-0000-0000-0000-0000000000f7';

create temp table t_b (k text, v text);
grant all on t_b to public;

select pg_temp.as_user('00000000-0000-0000-0000-0000000000f6');
insert into t_b select 'r1', (api.referral_create(jsonb_build_object('source', 'email', 'receivedAt', '2030-03-10T01:00:00Z',
  'patientFirstName', 'Ava', 'patientLastName', 'Zzfourb')) ->> 'id');
select api.contact_log(jsonb_build_object('referralId', (select v from t_b where k = 'r1'), 'step', 1, 'channel', 'call', 'outcome', 'lm_coax_sent', 'sendSms', false));
select pg_temp.as_owner();
select pg_temp.check_true((select current_step from public.referrals where id = (select v from t_b where k = 'r1')::uuid) = 2,
  '1.1 logging the Day 1 call with the SMS step missed moves the cadence past both');

select pg_temp.as_user('00000000-0000-0000-0000-0000000000f6');
select api.contact_log(jsonb_build_object('referralId', (select v from t_b where k = 'r1'), 'step', 0, 'channel', 'sms', 'outcome', 'coax_sent', 'sendSms', false));
select api.contact_log(jsonb_build_object('referralId', (select v from t_b where k = 'r1'), 'step', 1, 'channel', 'call', 'outcome', 'spoke_pt_parent', 'sendSms', false));
select pg_temp.as_owner();
select pg_temp.check_true((select current_step from public.referrals where id = (select v from t_b where k = 'r1')::uuid) = 2
  and (select count(*) from public.contact_attempts where referral_id = (select v from t_b where k = 'r1')::uuid) = 3,
  '1.2 an extra text or an updated earlier call is recorded and does not move the cadence');

select pg_temp.as_user('00000000-0000-0000-0000-0000000000f7');
select pg_temp.expect_error($$select api.sms_template_create('Mine', 'Hello')$$, '42501', '2.1 an agent cannot add a template');
select pg_temp.as_user('00000000-0000-0000-0000-0000000000f6');
insert into t_b select 't1', api.sms_template_create(' SMS mine ', 'Hi {patientFirstName}') ->> 'key';
select pg_temp.as_owner();
select pg_temp.check_true((select name from public.sms_templates where key = (select v from t_b where k = 't1')) = 'SMS mine',
  '2.2 an administrator adds a template with a trimmed name');
select pg_temp.as_user('00000000-0000-0000-0000-0000000000f6');
select pg_temp.expect_error($$select api.sms_template_delete('coax_1_standard')$$, '22023', '2.3 a template a cadence step sends cannot be deleted');
select api.sms_template_delete((select v from t_b where k = 't1'));
select pg_temp.as_owner();
select pg_temp.check_true(not exists (select 1 from public.sms_templates where key = (select v from t_b where k = 't1')),
  '2.4 an unused template is deleted');

-- 3. {referralMonth} is the month name in clinic time (migration 0043).
select pg_temp.check_true(
  (public.sms_merge_values((select v from t_b where k = 'r1')::uuid) ->> 'referralMonth') = 'March'
  and public.render_sms_body('Referred in {referralMonth}.', public.sms_merge_values((select v from t_b where k = 'r1')::uuid)) = 'Referred in March.',
  '3.1 the referral month renders as the month name');
update public.referrals set received_at = '2030-03-31T15:00:00Z' where id = (select v from t_b where k = 'r1')::uuid;
select pg_temp.check_true((public.sms_merge_values((select v from t_b where k = 'r1')::uuid) ->> 'referralMonth') = 'April',
  '3.2 the month follows clinic time, not UTC');
