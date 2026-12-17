-- phase4j_work_queue_rules.test.sql
-- The work queue holds only contact work still to do (migration 0068). Self contained. Fixture ids b0 to b1, patient surname Zzwq.

do $$
begin
  if not (select bootstrap_completed from public.app_settings where id = 'default') then
    insert into auth.users (id, email, raw_user_meta_data)
    values ('00000000-0000-0000-0000-0000000000b0', 'founder4j@fixture.test', '{"full_name":"Fixture Founder"}');
  end if;
end $$;

insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-0000000000b1', 'adm4j.fixture@ethosorthodontics.com.au', '{"full_name":"Adm FourJ"}');
update public.profiles set role_key = 'admin' where auth_user_id = '00000000-0000-0000-0000-0000000000b1';
update public.app_settings set close_unsuccessful_after_final = true where id = 'default';

create temp table t_j (k text, v text);
grant all on t_j to public;
create function pg_temp.mk(p_key text, p_first text, p_extra jsonb default '{}'::jsonb) returns void language plpgsql as $$
begin
  insert into t_j select p_key, api.referral_create(jsonb_build_object('source', 'email', 'receivedAt', now()::text, 'patientFirstName', p_first,
    'patientLastName', 'Zzwq', 'phone', '0412345' || lpad((floor(random() * 1000))::int::text, 3, '0')) || p_extra) ->> 'id';
end $$;
grant execute on function pg_temp.mk(text, text, jsonb) to public;
create function pg_temp.st(p_key text) returns text language sql as $$
  select status::text || '/' || coalesce(closed_reason::text, 'open') || '/' || current_step::text from public.referrals where id = (select v from t_j where k = p_key)::uuid
$$;
grant execute on function pg_temp.st(text) to public;

select pg_temp.as_user('00000000-0000-0000-0000-0000000000b1');
select pg_temp.mk('fresh', 'Fresh');
select pg_temp.mk('final', 'Final');
select pg_temp.mk('book', 'Book');
select pg_temp.mk('keep', 'Keep');
select pg_temp.mk('after', 'After');
select pg_temp.mk('tcu', 'Tcu', '{"status":"to_call_us","flags":{"urgent":true},"urgentReason":"Pain"}'::jsonb);
select pg_temp.mk('smsfinal', 'Smsfinal');
select pg_temp.as_owner();
update public.referrals set current_step = 3 where id in (select v::uuid from t_j where k in ('final', 'book', 'keep', 'after', 'tcu', 'smsfinal'));
select pg_temp.as_user('00000000-0000-0000-0000-0000000000b1');

-- 1. New until something is sent or logged.
select pg_temp.check_true(pg_temp.st('fresh') = 'new/open/0', '1.1 a referral nothing has been sent to is New');
select api.contact_log(jsonb_build_object('referralId', (select v from t_j where k = 'fresh'), 'step', 0, 'channel', 'sms', 'outcome', 'coax_sent', 'sendSms', false));
select pg_temp.check_true(pg_temp.st('fresh') = 'contacting/open/1', '1.2 the first SMS makes it Contacting and moves it to the 1st call');

-- 2. The 3rd call.
select api.contact_log(jsonb_build_object('referralId', (select v from t_j where k = 'final'), 'step', 3, 'channel', 'call', 'outcome', 'spoke_pt_parent'));
select pg_temp.check_true(pg_temp.st('final') = 'unsuccessful/unsuccessful/4', '2.1 a 3rd call with any outcome closes a Contacting referral as unsuccessful');
select api.contact_log(jsonb_build_object('referralId', (select v from t_j where k = 'book'), 'step', 3, 'channel', 'call', 'outcome', 'called_booked'));
select pg_temp.check_true(pg_temp.st('book') = 'contacting/open/4', '2.2 a booking outcome does not close it as unsuccessful (the booking status follows)');
select api.contact_log(jsonb_build_object('referralId', (select v from t_j where k = 'keep'), 'step', 3, 'channel', 'call', 'outcome', 'spoke_pt_parent', 'keepOpen', true));
select pg_temp.check_true(pg_temp.st('keep') = 'contacting/open/4', '2.3 keepOpen leaves it open for the referral outcome that follows');
select api.contact_log(jsonb_build_object('referralId', (select v from t_j where k = 'after'), 'step', 3, 'channel', 'call', 'outcome', 'spoke_pt_parent'));
select pg_temp.check_true(pg_temp.st('after') = 'unsuccessful/unsuccessful/4', '2.4 keepOpen does not carry over to the next contact');
select api.contact_log(jsonb_build_object('referralId', (select v from t_j where k = 'tcu'), 'step', 3, 'channel', 'call', 'outcome', 'spoke_pt_parent'));
select pg_temp.check_true(pg_temp.st('tcu') = 'to_call_us/open/4', '2.5 a To call us referral keeps its status after a 3rd call');
select api.contact_log(jsonb_build_object('referralId', (select v from t_j where k = 'smsfinal'), 'step', 3, 'channel', 'sms', 'outcome', 'coax_sent', 'sendSms', false));
select pg_temp.check_true(pg_temp.st('smsfinal') = 'unsuccessful/unsuccessful/4', '2.6 a text at the final step closes it too, as before');

-- 3. Only contact work is on the queue.
select pg_temp.check_true((api.queue_page('{"group":"all","search":"Zzwq","limit":1000}'::jsonb) ->> 'total')::int = 2, '3.1 the queue holds the referral still to contact and the Ready to book one, not the closed, booked-pending or To call us ones');
select pg_temp.check_true(not exists (select 1 from jsonb_array_elements(api.queue_page('{"group":"all","search":"Zzwq","limit":1000}'::jsonb) -> 'items') x
  where x -> 'referral' ->> 'patientFirstName' in ('Final', 'After', 'Smsfinal', 'Tcu')), '3.2 closed and To call us referrals are not on the queue');
select pg_temp.check_true((api.queue_page('{"group":"urgent","search":"Zzwq"}'::jsonb) ->> 'total')::int = 0, '3.3 an urgent To call us referral is not on the Urgent tab');
select pg_temp.check_true((api.referrals_list(jsonb_build_object('search', 'Zzwq', 'statuses', jsonb_build_array('to_call_us'))) ->> 'total')::int = 1, '3.4 the To call us referral is on All referrals under its status');
