-- phase3o_coax.test.sql
-- The Coax trail (migrations 0032 to 0037). Self contained and rolled back. Not run yet: run with scripts/db-test.mjs only
-- against a local or test database, never the production project.
-- Fixtures: clinic ZZQ (location zz-q-1), clinic UMG (location zz-umg-1, only if no real UMG location is confirmed).

create temp table if not exists t_ids (k text primary key, v text);
grant all on t_ids to public;

update public.app_settings set messaging_enabled = false where id = 'default';
insert into public.clinics (code, name) values ('ZZQ', 'Zzcoax Clinic') on conflict (code) do nothing;
insert into t_ids select 'q_clinic', id::text from public.clinics where code = 'ZZQ';
insert into t_ids select 'umg_clinic', id::text from public.clinics where code = 'UMG';

-- 200. Location resolution
insert into public.coax_locations (coax_location_id, name, clinic_id) values ('zz-q-1', 'Zzcoax Location', (select v::uuid from t_ids where k = 'q_clinic'));
insert into public.coax_locations (coax_location_id, name, suggested_clinic_id) values ('zz-q-2', 'Zzcoax Unconfirmed', (select v::uuid from t_ids where k = 'q_clinic'));
insert into public.referrals (reference_number, source, status, current_step, preferred_clinic_id, patient_first_name, patient_last_name, phone, received_at)
values ('ZZCOAX-1', 'ethos_online', 'new', 0, (select v::uuid from t_ids where k = 'q_clinic'), 'Zzc', 'Zzcoax', '0400000801', now());
insert into t_ids select 'ref_clinic', id::text from public.referrals where reference_number = 'ZZCOAX-1';

select pg_temp.check_true((internal.coax_resolve_location((select v::uuid from t_ids where k = 'ref_clinic')) ->> 'source') = 'clinic',
  '200.1 a referral resolves to its clinic confirmed location');
select pg_temp.check_true(internal.coax_resolve_location(null) is null or (internal.coax_resolve_location(null) ->> 'source') = 'fallback',
  '200.2 a referral with no clinic falls back only to a confirmed UMG location');
update public.coax_locations set clinic_id = null where coax_location_id = 'zz-q-1';
select pg_temp.check_true(internal.coax_resolve_location((select v::uuid from t_ids where k = 'ref_clinic')) is null
  or (internal.coax_resolve_location((select v::uuid from t_ids where k = 'ref_clinic')) ->> 'source') = 'fallback',
  '200.3 an unconfirmed clinic location is never used, only the UMG fallback');
select pg_temp.check_true(not exists (select 1 from public.coax_locations where coax_location_id = 'zz-q-2' and clinic_id is not null),
  '200.4 a suggestion never confirms a clinic by itself');
update public.coax_locations set clinic_id = (select v::uuid from t_ids where k = 'q_clinic') where coax_location_id = 'zz-q-1';

-- 201. Sending: a text is claimed only with texting on, and the claim sets sending before any Coax call
insert into public.sms_messages (referral_id, direction, body, to_phone, status)
values ((select v::uuid from t_ids where k = 'ref_clinic'), 'outbound', 'Hello', '0400000801', 'queued');
insert into t_ids select 'msg_ok', id::text from public.sms_messages where to_phone = '0400000801' and direction = 'outbound' and status = 'queued';
select pg_temp.check_true(internal.sms_claim_queued(10) = '[]'::jsonb, '201.1 the drain claims nothing while texting is off');
update public.app_settings set messaging_enabled = true where id = 'default';
select pg_temp.check_true(jsonb_array_length(internal.sms_claim_queued(10)) = 1, '201.2 with texting on the drain claims the queued text');
select pg_temp.check_true(exists (select 1 from public.sms_messages where id = (select v::uuid from t_ids where k = 'msg_ok')
    and status = 'sending' and coax_location_id = 'zz-q-1' and location_source = 'clinic'),
  '201.3 the claimed text is sending, with its location and source');
select pg_temp.check_true(internal.sms_claim_queued(10) = '[]'::jsonb, '201.4 a second drain cannot claim a sending text');

-- 202. A text with no confirmed location fails and leaves the queue
update public.coax_locations set clinic_id = null where clinic_id is not null;
insert into public.sms_messages (referral_id, direction, body, to_phone, status)
values ((select v::uuid from t_ids where k = 'ref_clinic'), 'outbound', 'Hello again', '0400000802', 'queued');
select pg_temp.check_true(internal.sms_claim_queued(10) = '[]'::jsonb, '202.1 with no confirmed location nothing is claimed');
select pg_temp.check_true(exists (select 1 from public.sms_messages where to_phone = '0400000802' and status = 'failed' and needs_review),
  '202.2 an unmapped text fails with needs review, so it does not stay queued');

-- 203. Results: sent, unknown and failed each end in a clear status, and a missing message id is never sent
update public.app_settings set messaging_enabled = true where id = 'default';
insert into t_ids select 'msg_res', id::text from public.sms_messages where to_phone = '0400000801' and direction = 'outbound' and status = 'sending';
select internal.sms_record_result((select v::uuid from t_ids where k = 'msg_res'), true, 'zz-coax-1', null, 'zz-enq-1', false, 200);
select pg_temp.check_true(exists (select 1 from public.sms_messages where id = (select v::uuid from t_ids where k = 'msg_res') and status = 'sent' and coax_enquiry_id = 'zz-enq-1'),
  '203.1 a clear answer is recorded as sent with its enquiry');
select pg_temp.check_true(exists (select 1 from public.coax_enquiries where coax_enquiry_id = 'zz-enq-1' and last_message_id = 'zz-coax-1' and closed_at is null),
  '203.2 the enquiry is seeded with our own message so the first poll is not a reply');
select pg_temp.expect_error($$select internal.sms_record_result((select v::uuid from t_ids where k = 'msg_res'), true, 'zz-coax-2', null, null, false, 200)$$,
  '22023', '203.3 a text that is no longer sending cannot be recorded twice');
insert into public.sms_messages (referral_id, direction, body, to_phone, status)
values ((select v::uuid from t_ids where k = 'ref_clinic'), 'outbound', 'Third', '0400000803', 'queued');
select internal.sms_claim_queued(10);
select internal.sms_record_result((select id from public.sms_messages where to_phone = '0400000803'), false, null, 'Coax returned 500.', null, true, 500);
select pg_temp.check_true(exists (select 1 from public.sms_messages where to_phone = '0400000803' and status = 'unknown' and needs_review),
  '203.4 a timeout or 5xx is unknown and is never queued again');
select pg_temp.check_true(internal.sms_claim_queued(10) = '[]'::jsonb, '203.5 an unknown text is not claimed by the drain');
update public.app_settings set messaging_enabled = false where id = 'default';

-- 204. The order trail is append only
select pg_temp.check_true((select count(*) from public.sms_message_events where sms_message_id = (select v::uuid from t_ids where k = 'msg_res') and event in ('queued', 'claimed', 'response_received')) = 3,
  '204.1 the order trail records queued, claimed and the response');
select pg_temp.expect_error($$update public.sms_message_events set event = 'claimed'$$, '42501', '204.2 the order trail cannot be updated');
select pg_temp.expect_error($$delete from public.sms_message_events$$, '42501', '204.3 the order trail cannot be deleted');
select pg_temp.expect_error($$truncate public.sms_message_events$$, '42501', '204.4 the order trail cannot be truncated');
select pg_temp.check_true(not has_table_privilege('authenticated', 'public.coax_enquiries', 'select')
  and not has_table_privilege('anon', 'public.coax_locations', 'select'), '204.5 the Coax tables are not readable by the browser roles');

-- 205. Polling: a new reply, a closed enquiry, an unchanged enquiry, and a failed poll
insert into t_ids select 'enq_reply', 'zz-enq-1';
select pg_temp.check_true((internal.coax_poll_apply('zz-enq-1', 'open', 'zz-coax-1', 'Hi', null) ->> 'changed') = 'true',
  '205.1 the first poll records a change to the enquiry snapshot');
select pg_temp.check_true(not exists (select 1 from public.sms_messages where coax_id = 'zz-coax-1' and direction = 'inbound'),
  '205.2 our own message is not recorded as a reply');
select pg_temp.check_true((internal.coax_poll_apply('zz-enq-1', 'open', 'zz-reply-1', 'Yes please book', null) ->> 'reply') = 'true',
  '205.3 a new last message that is not ours is recorded as a reply');
select pg_temp.check_true(exists (select 1 from public.sms_messages where coax_id = 'zz-reply-1' and direction = 'inbound' and status = 'received' and needs_review),
  '205.4 the reply is an inbound row that needs review');
select internal.coax_poll_apply('zz-enq-1', 'open', 'zz-reply-1', 'Yes please book', null);
select pg_temp.check_true((select count(*) from public.sms_messages where coax_id = 'zz-reply-1') = 1, '205.5 a repeated poll never duplicates a reply');
select pg_temp.check_true((internal.coax_poll_apply('zz-enq-1', 'Closed', 'zz-reply-1', 'Yes please book', null) ->> 'closed') = 'true'
  and exists (select 1 from public.coax_enquiries where coax_enquiry_id = 'zz-enq-1' and closed_at is not null),
  '205.6 a closed status (any case) sets closed_at');
select pg_temp.check_true(exists (select 1 from public.sms_message_events where coax_enquiry_id = 'zz-enq-1' and event = 'enquiry_closed'),
  '205.7 closing is written to the order trail');
select pg_temp.check_true(not ((internal.coax_poll_targets(50)) @> jsonb_build_array(jsonb_build_object('coaxEnquiryId', 'zz-enq-1'))),
  '205.9 a closed enquiry is no longer polled');
select pg_temp.check_true((internal.coax_poll_apply('zz-enq-1', 'open', 'zz-reply-1', 'x', 'Coax returned 404.') ->> 'error') = 'true',
  '205.10 a failed poll is counted and changes nothing');

-- 206. Referral status never changes
select pg_temp.check_true((select status from public.referrals where reference_number = 'ZZCOAX-1') = 'new',
  '206.1 no poll, close or reply changes the referral status');

-- 207. Send now (migration 0036). Without a signed in staff member the plan and the due queue refuse, so no text is queued.
select pg_temp.expect_error($$select api.sms_due_plan('{"kind":"ids","ids":[]}'::jsonb)$$, '42501', '207.1 a due plan needs a signed in staff member with sms.send');
select pg_temp.expect_error($$select api.sms_queue_due((select v::uuid from t_ids where k = 'ref_clinic'))$$, '42501', '207.2 a due text cannot be queued without a staff member');

-- 208. The claim carries the name and email of the person the mobile belongs to (migration 0037). An implausible email is never
-- sent, and a missing one is null. The order trail says which fields were sent, as booleans only.
update public.coax_locations set clinic_id = (select v::uuid from t_ids where k = 'q_clinic') where coax_location_id = 'zz-q-1';
insert into public.referrals (reference_number, source, status, current_step, preferred_clinic_id, patient_first_name, patient_last_name, phone, email, received_at)
values ('ZZCOAX-2', 'ethos_online', 'new', 0, (select v::uuid from t_ids where k = 'q_clinic'), 'Zzd', 'Zzemail', '0400000804', 'zz.person@example.com', now()),
       ('ZZCOAX-3', 'ethos_online', 'new', 0, (select v::uuid from t_ids where k = 'q_clinic'), 'Zzn', 'Zznoemail', '0400000805', 'not-an-email', now());
insert into public.sms_messages (referral_id, direction, body, to_phone, status)
select r.id, 'outbound', 'Name check', r.phone, 'queued' from public.referrals r where r.reference_number in ('ZZCOAX-2', 'ZZCOAX-3');
update public.app_settings set messaging_enabled = true where id = 'default';
insert into t_ids select 'msg_named', id::text from public.sms_messages where to_phone = '0400000804' and status = 'queued';
insert into t_ids select 'msg_bad_email', id::text from public.sms_messages where to_phone = '0400000805' and status = 'queued';
-- Each claim is taken once (a second take is refused as already sending), so the results are kept for the checks.
create temp table if not exists t_claim (k text primary key, v jsonb);
grant all on t_claim to public;
insert into t_claim select 'named', internal.sms_take_for_send((select v::uuid from t_ids where k = 'msg_named'));
insert into t_claim select 'bad', internal.sms_take_for_send((select v::uuid from t_ids where k = 'msg_bad_email'));
select pg_temp.check_true((select v ->> 'name' from t_claim where k = 'named') = 'Zzd Zzemail'
  and (select v ->> 'email' from t_claim where k = 'named') = 'zz.person@example.com',
  '208.1 the claim returns the name and email of the referral the mobile belongs to');
select pg_temp.check_true((select v ->> 'email' from t_claim where k = 'bad') is null,
  '208.2 an implausible email is returned as null, so it is never sent');
select pg_temp.check_true((select v ->> 'name' from t_claim where k = 'bad') = 'Zzn Zznoemail',
  '208.3 the name is still sent when the email is not plausible');
select pg_temp.check_true(exists (select 1 from public.sms_message_events where sms_message_id = (select v::uuid from t_ids where k = 'msg_named')
    and event = 'claimed' and detail = '{"nameSent": true, "emailSent": true}'::jsonb),
  '208.4 the order trail records which contact fields were sent, as booleans');
select pg_temp.check_true(exists (select 1 from public.sms_message_events where sms_message_id = (select v::uuid from t_ids where k = 'msg_bad_email')
    and event = 'claimed' and detail = '{"nameSent": true, "emailSent": false}'::jsonb),
  '208.5 the trail records an unsent email as false, and never holds the values');
select pg_temp.check_true(not exists (select 1 from public.sms_message_events where detail::text like '%zz.person%' or detail::text like '%Zzd%'),
  '208.6 no contact value is written to the order trail');
select pg_temp.check_true(not exists (select 1 from information_schema.routines where routine_schema = 'internal' and routine_name = 'coax_drain_if_due'),
  '208.7 the per minute drain function is gone');
select pg_temp.check_true(not exists (select 1 from cron.job where jobname = 'coax-send-drain')
  and exists (select 1 from cron.job where jobname = 'coax-poll-enquiries') and exists (select 1 from cron.job where jobname = 'coax-sync-locations'),
  '208.8 the drain is unscheduled and the sync and poll jobs remain');
select pg_temp.check_true(public.messaging_enabled(), '208.9 texting is on, so staff sends are not refused');
update public.app_settings set messaging_enabled = false where id = 'default';
