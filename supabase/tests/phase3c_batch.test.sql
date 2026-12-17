-- phase3c_batch.test.sql
-- Batch actions (migration 0012). Self contained, rolled back, safe on a populated database.
-- Fixture ids end in 95, 96 and f7. Fixture names carry "Zzbatch".

create temp table if not exists t_ids (k text primary key, v text);
grant all on t_ids to public;

-- ---------------------------------------------------------------------------
-- Setup (as the table owner)
-- ---------------------------------------------------------------------------
do $$
begin
  if not (select bootstrap_completed from public.app_settings where id = 'default') then
    insert into auth.users (id, email, raw_user_meta_data)
    values ('00000000-0000-0000-0000-0000000000f7', 'founder8@fixture.test', '{"full_name":"Fixture Founder Eight"}');
  end if;
end $$;

insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-000000000095', 'zzbatch.agent@ethosorthodontics.com.au', '{"full_name":"Zzbatch Agent"}'),
  ('00000000-0000-0000-0000-000000000096', 'zzbatch.off@ethosorthodontics.com.au', '{"full_name":"Zzbatch Off"}');
update public.profiles set role_key = 'agent' where auth_user_id in ('00000000-0000-0000-0000-000000000095', '00000000-0000-0000-0000-000000000096');
update public.profiles set status = 'deactivated' where auth_user_id = '00000000-0000-0000-0000-000000000096';

update public.cadence_steps set offset_amount = 0, offset_unit = 'day' where step = 0;
update public.cadence_steps set offset_amount = 1, offset_unit = 'day' where step = 1;
update public.cadence_steps set offset_amount = 14, offset_unit = 'day' where step = 2;
update public.cadence_steps set offset_amount = 3, offset_unit = 'month' where step = 3;
update public.app_settings set messaging_enabled = false, close_unsuccessful_after_final = true where id = 'default';

insert into public.profiles (initials, name, status) values ('ZBX', 'Zzbatch Gone', 'deactivated');
insert into t_ids select 'b_gone', id::text from public.staff where initials = 'ZBX';
insert into t_ids select 'b_owner', id::text from public.profiles where auth_user_id = '00000000-0000-0000-0000-000000000095';

-- Helpers
create function pg_temp.tid(p_key text) returns text language sql stable as $$ select v from t_ids where k = 'b_' || p_key $$;
grant execute on function pg_temp.tid(text) to public;

create function pg_temp.breq(p_ids text[], p_params jsonb, p_dry boolean default false) returns jsonb language sql as $$
  select jsonb_build_object('selection', jsonb_build_object('kind', 'ids', 'ids', to_jsonb(p_ids)), 'params', p_params, 'dryRun', p_dry)
$$;
grant execute on function pg_temp.breq(text[], jsonb, boolean) to public;

create function pg_temp.skip_of(p_key text, p_params jsonb) returns text language sql as $$
  select api.batch_run(pg_temp.breq(array[pg_temp.tid(p_key)], p_params, true)) -> 'skipped' -> 0 ->> 'reason'
$$;
grant execute on function pg_temp.skip_of(text, jsonb) to public;

-- A referral at a given step: p_steps contact attempts are logged for steps 0 .. p_steps - 1.
create function pg_temp.mk(p_key text, p_first text, p_extra jsonb, p_steps integer) returns void language plpgsql as $$
declare
  v_id text;
  i integer;
begin
  v_id := api.referral_create(jsonb_build_object('source', 'email', 'receivedAt', '2030-03-01T01:00:00Z', 'patientFirstName', p_first,
    'patientLastName', 'Zzbatch', 'phone', '0412 345 678') || p_extra) ->> 'id';
  insert into t_ids values ('b_' || p_key, v_id);
  for i in 0 .. p_steps - 1 loop
    perform api.contact_log(jsonb_build_object('referralId', v_id, 'step', i, 'channel', case when i = 0 then 'sms' else 'call' end,
      'outcome', case when i = 0 then 'coax_sent' else 'lm_coax_sent' end, 'at', '2030-03-02T02:00:00Z'));
  end loop;
end $$;
grant execute on function pg_temp.mk(text, text, jsonb, integer) to public;

create function pg_temp.timed(p_sql text) returns numeric language plpgsql as $$
declare t0 timestamptz := clock_timestamp();
begin
  execute p_sql;
  return extract(epoch from clock_timestamp() - t0);
end $$;
grant execute on function pg_temp.timed(text) to public;

-- Fixtures, created the way the app creates them (an agent, through the api)
select pg_temp.as_user('00000000-0000-0000-0000-000000000095');
select pg_temp.mk('s0', 'Sol', '{}', 0);
select pg_temp.mk('s1a', 'Sia', '{}', 1);
select pg_temp.mk('s1b', 'Sib', '{}', 1);
select pg_temp.mk('s1c', 'Sic', '{}', 1);
select pg_temp.mk('s2', 'Stu', '{}', 2);
select pg_temp.mk('s3a', 'Sve', '{}', 3);
select pg_temp.mk('s3b', 'Svi', '{}', 3);
select pg_temp.mk('dnc', 'Dan', '{}', 1);
select pg_temp.mk('clo', 'Cleo', '{}', 1);
select pg_temp.mk('hcf', 'Hal', '{"flags":{"hcf":true}}', 1);
select pg_temp.mk('nop', 'Nina', '{"phone":null}', 1);
select pg_temp.mk('bad', 'Bo', '{"phone":"12"}', 1);
select pg_temp.mk('tcu', 'Tess', '{"status":"to_call_us"}', 1);
select pg_temp.mk('urg', 'Ula', '{"flags":{"urgent":true},"urgentReason":"Pain"}', 0);
select pg_temp.mk('ca', 'Cal', '{}', 0);
select pg_temp.mk('cb', 'Cass', '{}', 1);
select pg_temp.mk('own', 'Ona', '{}', 1);
select pg_temp.mk('own2', 'Oli', '{}', 1);
select pg_temp.mk('s0u', 'Sue', '{}', 0);
select pg_temp.mk('s1s', 'Sam', '{}', 1);
select pg_temp.mk('x', '=SUM(1)', '{}', 0);
select api.referral_change_status(pg_temp.tid('dnc')::uuid, '{"status":"do_not_contact","reason":"Asked not to be contacted"}'::jsonb);
select api.referral_change_status(pg_temp.tid('clo')::uuid, '{"status":"booked","edgePatientId":"E1"}'::jsonb);
select pg_temp.as_owner();
-- CSV export is its own permission (0070). These suites export as a manager or an agent, so grant it for the run.
insert into public.role_permissions (role_key, permission_key) values ('manager', 'referral.export'), ('agent', 'referral.export') on conflict do nothing;

-- ---------------------------------------------------------------------------
-- 40. Who may run a batch
-- ---------------------------------------------------------------------------
select pg_temp.as_anon();
select pg_temp.expect_error(format($f$select api.batch_run(pg_temp.breq(array[%L], '{"action":"to_call_us"}', true))$f$, pg_temp.tid('s1a')), '42501', '40.1 anon cannot run a batch');
select pg_temp.as_owner();
select pg_temp.as_user('00000000-0000-0000-0000-000000000096');
select pg_temp.expect_error(format($f$select api.batch_run(pg_temp.breq(array[%L], '{"action":"to_call_us"}', true))$f$, pg_temp.tid('s1a')), '42501', '40.2 a deactivated user cannot run a batch');
select pg_temp.as_owner();

-- Take permissions away from the agent role one at a time. Each is restored straight after.
delete from public.role_permissions where role_key = 'agent' and permission_key = 'referral.batch';
select pg_temp.as_user('00000000-0000-0000-0000-000000000095');
select pg_temp.expect_error(format($f$select api.batch_run(pg_temp.breq(array[%L], '{"action":"to_call_us"}', true))$f$, pg_temp.tid('s1a')), '42501', '40.3 without referral.batch nothing runs, even a preview');
select pg_temp.as_owner();
insert into public.role_permissions (role_key, permission_key) values ('agent', 'referral.batch');

delete from public.role_permissions where role_key = 'agent' and permission_key = 'contact.log';
select pg_temp.as_user('00000000-0000-0000-0000-000000000095');
select pg_temp.expect_error(format($f$select api.batch_run(pg_temp.breq(array[%L], '{"action":"log_outcome","outcome":"lm_coax_sent"}', true))$f$, pg_temp.tid('s1a')), '42501',
  '40.4 a batch cannot log calls for someone who may not log a call');
select pg_temp.check_true((api.batch_run(pg_temp.breq(array[pg_temp.tid('s1a')], '{"action":"to_call_us"}', true)) ->> 'done')::int = 1,
  '40.5 but the other actions still work for them');
select pg_temp.as_owner();
insert into public.role_permissions (role_key, permission_key) values ('agent', 'contact.log');

delete from public.role_permissions where role_key = 'agent' and permission_key = 'referral.edit';
select pg_temp.as_user('00000000-0000-0000-0000-000000000095');
select pg_temp.expect_error(format($f$select api.batch_run(pg_temp.breq(array[%L], '{"action":"to_call_us"}', true))$f$, pg_temp.tid('s1a')), '42501', '40.6 a batch cannot change status for someone who may not edit');
select pg_temp.expect_error(format($f$select api.batch_run(pg_temp.breq(array[%L], '{"action":"assign_owner"}', true))$f$, pg_temp.tid('s1a')), '42501', '40.7 nor assign an owner');
select pg_temp.as_owner();
insert into public.role_permissions (role_key, permission_key) values ('agent', 'referral.edit');

-- With texting off, marking Coax as sent only records a contact, so it needs contact.log (not sms.send).
delete from public.role_permissions where role_key = 'agent' and permission_key = 'contact.log';
select pg_temp.as_user('00000000-0000-0000-0000-000000000095');
select pg_temp.expect_error(format($f$select api.batch_run(pg_temp.breq(array[%L], '{"action":"send_coax"}', true))$f$, pg_temp.tid('s1a')), '22023',
  '40.8 batch Coax sending is refused whatever the rights (0037: texts go one referral at a time from Send messages)');
select pg_temp.as_owner();
insert into public.role_permissions (role_key, permission_key) values ('agent', 'contact.log');

-- ---------------------------------------------------------------------------
-- 41. Selection and validation
-- ---------------------------------------------------------------------------
select pg_temp.as_user('00000000-0000-0000-0000-000000000095');
select pg_temp.expect_error($$select api.batch_run('{"selection":{"kind":"ids","ids":["x"]},"params":{"action":"explode"}}'::jsonb)$$, '22023', '41.1 an unknown action is refused');
select pg_temp.expect_error($$select api.batch_run('{"selection":{"kind":"ids","ids":[]},"params":{"action":"to_call_us"}}'::jsonb)$$, '22023', '41.2 an empty selection is refused');
select pg_temp.expect_error($$select api.batch_run('{"selection":"everything","params":{"action":"to_call_us"}}'::jsonb)$$, '22023', '41.3 a selection that is not an object is refused');
select pg_temp.expect_error($$select api.batch_run('{"selection":{"kind":"all"},"params":{"action":"to_call_us"}}'::jsonb)$$, '22023', '41.4 an unknown selection kind is refused');
select pg_temp.expect_error($$select api.batch_run('{"selection":{"kind":"ids","ids":"abc"},"params":{"action":"to_call_us"}}'::jsonb)$$, '22023', '41.5 ids that are not a list are refused');
select pg_temp.expect_error(
  $$select api.batch_run(jsonb_build_object('selection', jsonb_build_object('kind', 'ids', 'ids', (select jsonb_agg(gen_random_uuid()) from generate_series(1, 501))), 'params', '{"action":"to_call_us"}'::jsonb, 'dryRun', true))$$,
  '22023', '41.6 more than 500 referrals is refused, never silently cut');
select pg_temp.check_true(
  (api.batch_run(pg_temp.breq(array[pg_temp.tid('s1a'), pg_temp.tid('s1a'), 'not-a-uuid', pg_temp.tid('s1a')], '{"action":"to_call_us"}', true)) ->> 'matched')::int = 1,
  '41.7 duplicates are removed and an id that is not a uuid is dropped');
select pg_temp.check_true(
  (api.batch_run(pg_temp.breq(array[gen_random_uuid()::text], '{"action":"to_call_us"}', true)) -> 'skipped' -> 0 ->> 'reason') = 'No longer exists',
  '41.8 a referral that no longer exists is skipped with a reason');
select pg_temp.check_true(
  (api.batch_run('{"selection":{"kind":"referrals","query":{"search":"zzbatch"}},"params":{"action":"to_call_us"},"dryRun":true}'::jsonb) ->> 'matched')::int = 21,
  '41.9 a selection by list filters matches every referral the list would show');
select pg_temp.check_true(
  (api.batch_run('{"selection":{"kind":"queue","query":{"group":"all","search":"zzbatch","asOf":"2030-03-20T01:00:00Z"}},"params":{"action":"assign_owner"},"dryRun":true}'::jsonb) ->> 'matched')::int
  = (select count(distinct x -> 'referral' ->> 'id')
     from jsonb_array_elements(api.queue_page('{"group":"all","search":"zzbatch","asOf":"2030-03-20T01:00:00Z","limit":1000}'::jsonb) -> 'items') x)
  and (select count(*) from jsonb_array_elements(api.queue_page('{"group":"all","search":"zzbatch","asOf":"2030-03-20T01:00:00Z","limit":1000}'::jsonb) -> 'items') x)
      = (select count(distinct x -> 'referral' ->> 'id')
         from jsonb_array_elements(api.queue_page('{"group":"all","search":"zzbatch","asOf":"2030-03-20T01:00:00Z","limit":1000}'::jsonb) -> 'items') x),
  '41.10 a selection from the queue is resolved by the queue itself, and All lists each referral once');
select pg_temp.expect_error($$select api.batch_run('{"selection":{"kind":"queue","query":{"group":"nonsense"}},"params":{"action":"to_call_us"}}'::jsonb)$$, '22023', '41.11 a bad queue query is refused by the queue itself');

-- ---------------------------------------------------------------------------
-- 42. Skip reasons and parameter checks (previews only)
-- ---------------------------------------------------------------------------
select pg_temp.check_true(pg_temp.skip_of('dnc', '{"action":"log_outcome","outcome":"lm_coax_sent"}') = 'Do not contact', '42.1 do not contact is never touched');
select pg_temp.check_true(
  pg_temp.skip_of('clo', '{"action":"log_outcome","outcome":"lm_coax_sent"}') = 'Closed. Reopen it to contact.'
  and pg_temp.skip_of('clo', '{"action":"assign_owner"}') = 'Closed'
  and pg_temp.skip_of('clo', '{"action":"to_call_us"}') = 'Closed. Reopen it first.'
  and pg_temp.skip_of('clo', '{"action":"close_unsuccessful"}') = 'Already closed',
  '42.2 a closed referral is skipped with the reason that action needs');
select pg_temp.check_true(pg_temp.skip_of('hcf', '{"action":"log_outcome","outcome":"lm_coax_sent"}') = 'HCF, not to call', '42.3 an HCF referral is not called');
select pg_temp.check_true(pg_temp.skip_of('s0', '{"action":"log_outcome","outcome":"lm_coax_sent"}') = 'Coax #1 not sent yet', '42.4 a call cannot be logged before Coax #1');
select pg_temp.check_true(pg_temp.skip_of('tcu', '{"action":"to_call_us"}') = 'Already marked to call us', '42.5 to call us skips what is already to call us');
select pg_temp.check_true(
  pg_temp.skip_of('s3a', '{"action":"close_unsuccessful"}') = 'Cadence not finished'
  and pg_temp.skip_of('s0', '{"action":"close_unsuccessful","beforeFinal":true}') is null,
  '42.6 closing as unsuccessful needs a finished cadence unless the backlog option is on');
select pg_temp.check_true(
  pg_temp.skip_of('nop', '{"action":"log_outcome","outcome":"lm_coax_sent"}') is null
  and pg_temp.skip_of('bad', '{"action":"log_outcome","outcome":"lm_coax_sent"}') is null,
  '42.7 with texting off a call still logs for a patient with no or a bad number, because no text would go');
select pg_temp.expect_error($$select api.batch_run('{"selection":{"kind":"ids","ids":["x"]},"params":{"action":"log_outcome","outcome":"booked"}}'::jsonb)$$, '22023', '42.8 an outcome that cannot be batched is refused');
select pg_temp.expect_error($$select api.batch_run('{"selection":{"kind":"ids","ids":["x"]},"params":{"action":"log_outcome"}}'::jsonb)$$, '22023', '42.9 a batch log with no outcome is refused');
select pg_temp.expect_error(format($f$select api.batch_run(pg_temp.breq(array[%L], jsonb_build_object('action', 'assign_owner', 'staffId', %L), true))$f$, pg_temp.tid('own'), pg_temp.tid('gone')), '22023',
  '42.10 an inactive staff member cannot be given work');
select pg_temp.expect_error(format($f$select api.batch_run(pg_temp.breq(array[%L], '{"action":"assign_owner","staffId":"abc"}', true))$f$, pg_temp.tid('own')), '22023', '42.11 a staff id that is not a uuid is refused');

-- ---------------------------------------------------------------------------
-- 43. Logging outcomes: the same cadence rules as the single action
-- ---------------------------------------------------------------------------
select pg_temp.check_true(
  (api.batch_run(pg_temp.breq(array[pg_temp.tid('s1a')], '{"action":"log_outcome","outcome":"lm_coax_sent","notes":"  Batch note  ","at":"2001-01-01T00:00:00Z"}')) ->> 'done')::int = 1,
  '43.1 a batch outcome is logged');
select pg_temp.as_owner();
select pg_temp.check_true(
  (select current_step from public.referrals where id = pg_temp.tid('s1a')::uuid) = 2
  and exists (select 1 from public.contact_attempts where referral_id = pg_temp.tid('s1a')::uuid and step = 1 and channel = 'call' and outcome = 'lm_coax_sent' and notes = 'Batch note'),
  '43.2 the step moved on and the attempt holds the trimmed note and the right channel');
select pg_temp.check_true(
  (select at from public.contact_attempts where referral_id = pg_temp.tid('s1a')::uuid and step = 1) > now() - interval '5 minutes',
  '43.3 the time of the contact is the server time, whatever the browser sent');
select pg_temp.check_true(
  (select count(*) from public.sms_messages where referral_id = pg_temp.tid('s1a')::uuid) = 0,
  '43.4 with texting off the call is logged and no text is left behind');

-- The confirmed final step rule, both directions.
select pg_temp.as_user('00000000-0000-0000-0000-000000000095');
select api.batch_run(pg_temp.breq(array[pg_temp.tid('s3a')], '{"action":"log_outcome","outcome":"lm_coax_sent"}'));
select api.batch_run(pg_temp.breq(array[pg_temp.tid('s3b')], '{"action":"log_outcome","outcome":"spoke_pt_parent"}'));
select pg_temp.as_owner();
select pg_temp.check_true(
  (select status::text || '/' || coalesce(closed_reason::text, 'open') || '/' || current_step::text from public.referrals where id = pg_temp.tid('s3a')::uuid) = 'unsuccessful/unsuccessful/4',
  '43.5 a no contact outcome on the final step closes the referral as unsuccessful');
select pg_temp.check_true(
  (select status::text || '/' || coalesce(closed_reason::text, 'open') || '/' || current_step::text from public.referrals where id = pg_temp.tid('s3b')::uuid) = 'unsuccessful/unsuccessful/4',
  '43.6 reaching the patient on the final call also closes the referral as unsuccessful');

-- Mixed selection: one applies, the others skip with their own reasons
select pg_temp.as_user('00000000-0000-0000-0000-000000000095');
select pg_temp.check_true(
  (select (x ->> 'done')::int = 1 and (x ->> 'matched')::int = 5 and jsonb_array_length(x -> 'skipped') = 4
     and (select array_agg(s ->> 'reason' order by s ->> 'reason') from jsonb_array_elements(x -> 'skipped') s)
       = array['Closed. Reopen it to contact.', 'Coax #1 not sent yet', 'Do not contact', 'HCF, not to call']
   from (select api.batch_run(pg_temp.breq(array[pg_temp.tid('s2'), pg_temp.tid('dnc'), pg_temp.tid('clo'), pg_temp.tid('hcf'), pg_temp.tid('s0')],
          '{"action":"log_outcome","outcome":"lm_coax_sent"}')) as x) t),
  '43.7 a mixed selection changes what it can and lists the rest with plain reasons');
select pg_temp.as_owner();
select pg_temp.check_true(
  exists (select 1 from public.audit_log l join public.contact_attempts a on a.id::text = l.entity_id
          where a.referral_id = pg_temp.tid('s1a')::uuid and a.step = 1 and l.entity_type = 'contact_attempt' and l.summary like 'Contact logged: lm_coax_sent (call, 1st call)%')
  and exists (select 1 from public.audit_log where summary = 'Batch: Contact logged, 1 done, 4 skipped' and entity_id is null),
  '43.8 each referral gets its own audit entry and the batch gets a summary entry, with no patient details');

-- A preview writes nothing
select pg_temp.as_owner();
insert into t_ids select 'b_attempts_before', count(*)::text from public.contact_attempts;
insert into t_ids select 'b_audit_before', count(*)::text from public.audit_log;
select pg_temp.as_user('00000000-0000-0000-0000-000000000095');
select pg_temp.check_true(
  (api.batch_run(pg_temp.breq(array[pg_temp.tid('s1b'), pg_temp.tid('s1c')], '{"action":"log_outcome","outcome":"lm_coax_sent"}', true)) ->> 'done')::int = 2,
  '43.9 a preview reports what would change');
select pg_temp.as_owner();
select pg_temp.check_true(
  (select count(*) from public.contact_attempts) = (select v::bigint from t_ids where k = 'b_attempts_before')
  and (select count(*) from public.audit_log) = (select v::bigint from t_ids where k = 'b_audit_before')
  and (select current_step from public.referrals where id = pg_temp.tid('s1b')::uuid) = 1,
  '43.10 a preview writes no attempt, no audit entry and changes no referral');

-- ---------------------------------------------------------------------------
-- 44. Owner, to call us, close as unsuccessful
-- ---------------------------------------------------------------------------
select pg_temp.as_user('00000000-0000-0000-0000-000000000095');
select pg_temp.check_true(
  (api.batch_run(pg_temp.breq(array[pg_temp.tid('own'), pg_temp.tid('own2'), pg_temp.tid('clo')], jsonb_build_object('action', 'assign_owner', 'staffId', pg_temp.tid('owner')))) ->> 'done')::int = 2,
  '44.1 an owner is assigned to the open referrals');
select pg_temp.as_owner();
select pg_temp.check_true(
  (select count(*) from public.referrals where id in (pg_temp.tid('own')::uuid, pg_temp.tid('own2')::uuid) and assigned_to = pg_temp.tid('owner')::uuid) = 2
  and (select assigned_to from public.referrals where id = pg_temp.tid('clo')::uuid) is null
  and (select count(*) from public.audit_log where summary like 'Owner changed from % to %' and entity_id in (pg_temp.tid('own'), pg_temp.tid('own2'))) = 2,
  '44.2 only open referrals changed, and each has its own audit entry saying from whom to whom');
select pg_temp.as_user('00000000-0000-0000-0000-000000000095');
select api.batch_run(pg_temp.breq(array[pg_temp.tid('own')], '{"action":"assign_owner","staffId":null}'));
select pg_temp.as_owner();
select pg_temp.check_true((select assigned_to from public.referrals where id = pg_temp.tid('own')::uuid) is null, '44.3 an owner can be cleared');

select pg_temp.as_user('00000000-0000-0000-0000-000000000095');
select pg_temp.check_true(
  (api.batch_run(pg_temp.breq(array[pg_temp.tid('cb'), pg_temp.tid('tcu')], '{"action":"to_call_us"}')) ->> 'done')::int = 1,
  '44.4 to call us changes what is not already to call us');
select pg_temp.as_owner();
select pg_temp.check_true((select status::text from public.referrals where id = pg_temp.tid('cb')::uuid) = 'to_call_us', '44.5 the status is now to call us');

select pg_temp.as_user('00000000-0000-0000-0000-000000000095');
select pg_temp.check_true(
  (api.batch_run(pg_temp.breq(array[pg_temp.tid('ca')], jsonb_build_object('action', 'close_unsuccessful', 'beforeFinal', true, 'notifyReferrer', false, 'reason', repeat('x', 300)))) ->> 'done')::int = 1,
  '44.6 the backlog option closes a referral before the cadence finishes');
select pg_temp.as_owner();
select pg_temp.check_true(
  (select status::text || '/' || closed_reason::text from public.referrals where id = pg_temp.tid('ca')::uuid) = 'unsuccessful/unsuccessful'
  and (select max(length(summary)) from public.audit_log where entity_id = pg_temp.tid('ca') and action = 'status_change')
      <= length('Status changed from new to unsuccessful: ') + 200,
  '44.7 the referral is closed and the free text reason on the audit entry is capped at 200 characters');

-- ---------------------------------------------------------------------------
-- 45. Sending Coax
-- ---------------------------------------------------------------------------
-- Texting off: "Send Coax" records that the person sent it themselves and moves the step on. No text is queued.
select pg_temp.as_user('00000000-0000-0000-0000-000000000095');
select pg_temp.check_true(
  (select (x ->> 'done')::int = 4 and (x ->> 'matched')::int = 6 and jsonb_array_length(x -> 'skipped') = 2 and jsonb_array_length(x -> 'samples') = 0
     and (select array_agg(s ->> 'reason' order by s ->> 'reason') from jsonb_array_elements(x -> 'skipped') s) = array['Do not contact', 'HCF, not to call']
   from (select api.batch_run(pg_temp.breq(array[pg_temp.tid('s0'), pg_temp.tid('s1s'), pg_temp.tid('nop'), pg_temp.tid('bad'), pg_temp.tid('dnc'), pg_temp.tid('hcf')],
          '{"action":"send_coax"}', true)) as x) t),
  '45.1 with texting off a send preview shows no sample text, and a missing or bad number does not stop a manual move');
select pg_temp.check_true(
  (api.batch_run(pg_temp.breq(array[pg_temp.tid('s0'), pg_temp.tid('nop'), pg_temp.tid('bad')], '{"action":"send_coax"}')) ->> 'done')::int = 3,
  '45.2 with texting off the batch runs and moves the referrals on');
select pg_temp.as_owner();
select pg_temp.check_true(
  (select current_step from public.referrals where id = pg_temp.tid('s0')::uuid) = 1
  and exists (select 1 from public.contact_attempts where referral_id = pg_temp.tid('s0')::uuid and step = 0 and channel = 'sms' and outcome = 'coax_sent')
  and (select current_step from public.referrals where id = pg_temp.tid('nop')::uuid) = 2
  and (select current_step from public.referrals where id = pg_temp.tid('bad')::uuid) = 2
  and (select count(*) from public.sms_messages where referral_id in (pg_temp.tid('s0')::uuid, pg_temp.tid('nop')::uuid, pg_temp.tid('bad')::uuid)) = 0,
  '45.2b Coax #1 is recorded as sent and the step moves on, later steps log the call, and no text was queued or sent');
select pg_temp.check_true(
  exists (select 1 from public.audit_log where summary = 'Batch: Coax marked as sent, 3 done, 0 skipped' and entity_id is null),
  '45.2c the audit entry says the Coax step was marked, not that a text was sent');

update public.app_settings set messaging_enabled = true where id = 'default';
select pg_temp.as_user('00000000-0000-0000-0000-000000000095');
select pg_temp.check_true(
  (select (x ->> 'done')::int = 2 and (x ->> 'matched')::int = 6 and jsonb_array_length(x -> 'skipped') = 4
     and (select array_agg(s ->> 'reason' order by s ->> 'reason') from jsonb_array_elements(x -> 'skipped') s)
       = array['Do not contact', 'HCF, not to call', 'Mobile number is not valid', 'No mobile number on file']
     and jsonb_array_length(x -> 'samples') = 2
     and (select array_agg(s ->> 'templateKey' order by s ->> 'templateKey') from jsonb_array_elements(x -> 'samples') s) = array['coax_1_standard', 'coax_2']
     and (select bool_and(s ->> 'body' like 'Hi %' and s ->> 'body' !~ '[{}]') from jsonb_array_elements(x -> 'samples') s)
   from (select api.batch_run(pg_temp.breq(array[pg_temp.tid('s0u'), pg_temp.tid('s1s'), pg_temp.tid('nop'), pg_temp.tid('bad'), pg_temp.tid('dnc'), pg_temp.tid('hcf')],
          '{"action":"send_coax"}', true)) as x) t),
  '45.3 a send preview shows who would get a text, the rendered samples and why the others are skipped');
select pg_temp.check_true(
  (api.batch_run(pg_temp.breq(array[pg_temp.tid('s0u'), pg_temp.tid('s1s')], '{"action":"send_coax"}')) ->> 'done')::int = 2,
  '45.4 the send runs');
select pg_temp.as_owner();
select pg_temp.check_true(
  (select count(*) from public.sms_messages where referral_id = pg_temp.tid('s0u')::uuid and template_key = 'coax_1_standard' and status = 'queued') = 1
  and (select current_step from public.referrals where id = pg_temp.tid('s0u')::uuid) = 0,
  '45.5 Coax #1 is queued and the step waits for Coax to report it sent');
select pg_temp.check_true(
  (select count(*) from public.sms_messages where referral_id = pg_temp.tid('s1s')::uuid and template_key = 'coax_2' and status = 'queued') = 1
  and (select current_step from public.referrals where id = pg_temp.tid('s1s')::uuid) = 2
  and exists (select 1 from public.contact_attempts where referral_id = pg_temp.tid('s1s')::uuid and step = 1 and outcome = 'lm_coax_sent'),
  '45.6 a later step logs the call and queues that step''s text');
select pg_temp.as_user('00000000-0000-0000-0000-000000000095');
select pg_temp.check_true(
  pg_temp.skip_of('s0u', '{"action":"send_coax"}') = 'Coax #1 already queued',
  '45.7 running it again never queues Coax #1 twice');
select pg_temp.as_owner();
-- With texting on, sending a real text needs sms.send.
delete from public.role_permissions where role_key = 'agent' and permission_key = 'sms.send';
select pg_temp.as_user('00000000-0000-0000-0000-000000000095');
select pg_temp.expect_error(format($f$select api.batch_run(pg_temp.breq(array[%L], '{"action":"send_coax"}', true))$f$, pg_temp.tid('s1a')), '42501',
  '45.8 with texting on, a batch cannot send texts for someone who may not send');
select pg_temp.as_owner();
insert into public.role_permissions (role_key, permission_key) values ('agent', 'sms.send');
update public.app_settings set messaging_enabled = false where id = 'default';

-- ---------------------------------------------------------------------------
-- 46. Export (one CSV builder for the list and the batch)
-- ---------------------------------------------------------------------------
select pg_temp.as_user('00000000-0000-0000-0000-000000000095');
select pg_temp.check_true(
  (api.batch_run(pg_temp.breq(array[pg_temp.tid('x'), pg_temp.tid('s0')], '{"action":"export_csv"}', true)) ? 'csv') is not true
  and (api.batch_run(pg_temp.breq(array[pg_temp.tid('x'), pg_temp.tid('s0')], '{"action":"export_csv"}', true)) ->> 'done')::int = 2,
  '46.1 a preview of an export counts the rows and returns no file');
select pg_temp.check_true(
  (api.batch_run(pg_temp.breq(array[pg_temp.tid('x'), pg_temp.tid('s0'), gen_random_uuid()::text], '{"action":"export_csv"}')) ->> 'csv') like E'Reference,Received,First name,%'
  and (api.batch_run(pg_temp.breq(array[pg_temp.tid('x'), pg_temp.tid('s0'), gen_random_uuid()::text], '{"action":"export_csv"}')) ->> 'csv') like '%,"''=SUM(1)",Zzbatch,%'
  and (api.batch_run(pg_temp.breq(array[pg_temp.tid('x'), pg_temp.tid('s0'), gen_random_uuid()::text], '{"action":"export_csv"}')) ->> 'done')::int = 2
  and jsonb_array_length(api.batch_run(pg_temp.breq(array[pg_temp.tid('x'), gen_random_uuid()::text], '{"action":"export_csv"}')) -> 'skipped') = 1,
  '46.2 the file has the header, a patient name typed as a formula is neutralised, and a missing id is listed as skipped');
select pg_temp.check_true(
  (select count(*) from regexp_split_to_table(api.batch_run(pg_temp.breq(array[pg_temp.tid('x'), pg_temp.tid('s0')], '{"action":"export_csv"}')) ->> 'csv', E'\r\n')) = 3
  and (api.referrals_export_csv('{"search":"zzbatch"}'::jsonb)) like E'Reference,Received,First name,%',
  '46.3 two rows plus the header, and the list export still works on the same builder');

-- ---------------------------------------------------------------------------
-- 47. Size: 500 referrals in one batch, and 501 refused
-- ---------------------------------------------------------------------------
select pg_temp.as_owner();
insert into public.referrals (source, patient_first_name, patient_last_name, dedupe_key, phone, current_step, status, received_at, next_action_at)
select 'email', 'Bulk' || n, 'Zzbatchbulk', 'zzbatchbulk|' || n, '0412345678', 1, 'contacting', '2030-03-01T01:00:00Z', '2030-03-02T01:00:00Z'
from generate_series(1, 500) n;
select pg_temp.as_user('00000000-0000-0000-0000-000000000095');
select pg_temp.check_true(
  pg_temp.timed($q$select api.batch_run('{"selection":{"kind":"referrals","query":{"search":"zzbatchbulk"}},"params":{"action":"log_outcome","outcome":"lm_coax_sent"}}'::jsonb)$q$) < 12,
  '47.1 logging an outcome for 500 referrals finishes well inside the 15 second limit');
select pg_temp.as_owner();
select pg_temp.check_true(
  (select count(*) from public.referrals where patient_last_name = 'Zzbatchbulk' and current_step = 2) = 500
  and (select count(*) from public.contact_attempts a join public.referrals r on r.id = a.referral_id where r.patient_last_name = 'Zzbatchbulk') = 500,
  '47.2 all 500 moved on, with one attempt each');
select pg_temp.as_user('00000000-0000-0000-0000-000000000095');
select pg_temp.check_true(
  pg_temp.timed(format($q$select api.batch_run('{"selection":{"kind":"referrals","query":{"search":"zzbatchbulk"}},"params":{"action":"to_call_us"}}'::jsonb)$q$)) < 12
  and pg_temp.timed(format($q$select api.batch_run(jsonb_build_object('selection', '{"kind":"referrals","query":{"search":"zzbatchbulk"}}'::jsonb, 'params', jsonb_build_object('action', 'assign_owner', 'staffId', %L)))$q$, pg_temp.tid('owner'))) < 12,
  '47.3 changing status and owner for 500 referrals each finish well inside the limit');
select pg_temp.as_owner();
insert into public.referrals (source, patient_first_name, patient_last_name, dedupe_key, phone, current_step, status)
values ('email', 'Bulk501', 'Zzbatchbulk', 'zzbatchbulk|501', '0412345678', 1, 'contacting');
select pg_temp.as_user('00000000-0000-0000-0000-000000000095');
select pg_temp.expect_error(
  $$select api.batch_run('{"selection":{"kind":"referrals","query":{"search":"zzbatchbulk"}},"params":{"action":"to_call_us"},"dryRun":true}'::jsonb)$$,
  '22023', '47.4 501 matches on the list filters are refused with a plain message');
select pg_temp.as_owner();

-- Leave the switch at its shipped default for any test file that runs after this one.
select pg_temp.check_true(not public.messaging_enabled(), '47.5 the messaging switch is still off');
