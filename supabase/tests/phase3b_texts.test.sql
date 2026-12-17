-- phase3b_texts.test.sql
-- Texts (migration 0011): the messaging switch, the merge field renderer, the cadence text queue and the four text
-- actions. Self contained, rolled back, safe on a populated database.
-- Fixture ids end in 93, 94 and f6. Fixture names carry "Zztext".

create temp table if not exists t_ids (k text primary key, v text);
grant all on t_ids to public;

-- ---------------------------------------------------------------------------
-- Setup (as the table owner)
-- ---------------------------------------------------------------------------
do $$
begin
  if not (select bootstrap_completed from public.app_settings where id = 'default') then
    insert into auth.users (id, email, raw_user_meta_data)
    values ('00000000-0000-0000-0000-0000000000f6', 'founder7@fixture.test', '{"full_name":"Fixture Founder Seven"}');
  end if;
end $$;

insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-000000000093', 'zztext.agent@ethosorthodontics.com.au', '{"full_name":"Zztext Agent"}'),
  ('00000000-0000-0000-0000-000000000094', 'zztext.off@ethosorthodontics.com.au', '{"full_name":"Zztext Off"}');
update public.profiles set role_key = 'agent' where auth_user_id in ('00000000-0000-0000-0000-000000000093', '00000000-0000-0000-0000-000000000094');
update public.profiles set status = 'deactivated' where auth_user_id = '00000000-0000-0000-0000-000000000094';

-- Earlier test files change the cadence inside this same transaction, so start from the shipped defaults.
update public.cadence_steps set offset_amount = 0, offset_unit = 'day' where step = 0;
update public.cadence_steps set offset_amount = 1, offset_unit = 'day' where step = 1;
update public.cadence_steps set offset_amount = 14, offset_unit = 'day' where step = 2;
update public.cadence_steps set offset_amount = 3, offset_unit = 'month' where step = 3;
update public.app_settings set messaging_enabled = false, close_unsuccessful_after_final = true where id = 'default';

insert into public.clinics (code, name, phone) values ('ZTX', 'Zztext Clinic', '0711112222');
insert into t_ids select 'clinic', id::text from public.clinics where code = 'ZTX';

-- Fixtures, created the way the app creates them (an agent, through the api)
create function pg_temp.tref(p_first text, p_extra jsonb default '{}'::jsonb) returns jsonb language sql as $$
  select jsonb_build_object('source', 'email', 'receivedAt', '2030-03-01T01:00:00Z', 'patientFirstName', p_first, 'patientLastName', 'Zztext',
    'phone', '0412 345 678', 'preferredClinicId', (select v from t_ids where k = 'clinic')) || p_extra
$$;
grant execute on function pg_temp.tref(text, jsonb) to public;

select pg_temp.as_user('00000000-0000-0000-0000-000000000093');
insert into t_ids select 'ann', api.referral_create(pg_temp.tref('Ann')) ->> 'id';
insert into t_ids select 'bob', api.referral_create(pg_temp.tref('Bob')) ->> 'id';
insert into t_ids select 'fam', api.referral_create(pg_temp.tref('Fay', '{"flags":{"existingPatient":true}}')) ->> 'id';
insert into t_ids select 'nop', api.referral_create(pg_temp.tref('Nina', '{"phone":null}')) ->> 'id';
insert into t_ids select 'dnc', api.referral_create(pg_temp.tref('Dan')) ->> 'id';
insert into t_ids select 'fix', api.referral_create(pg_temp.tref('Fix')) ->> 'id';
select api.referral_change_status((select v from t_ids where k = 'dnc')::uuid, '{"status":"do_not_contact","reason":"Asked not to be contacted"}'::jsonb);
select pg_temp.as_owner();

-- ---------------------------------------------------------------------------
-- 36. The merge field renderer (one token set, one pass)
-- ---------------------------------------------------------------------------
select pg_temp.check_true(
  public.render_sms_body('Hi {patientFirstName}, {clinicName} on {clinicPhone}.', '{"patientFirstName":"Ann","clinicName":"Zztext Clinic","clinicPhone":"0711112222"}'::jsonb)
    = 'Hi Ann, Zztext Clinic on 0711112222.',
  '36.1 every merge field is filled in');
select pg_temp.check_true(
  public.render_sms_body('Hi {patientFirstName}, call {clinicPhone}.', '{"patientFirstName":"Ann","clinicPhone":""}'::jsonb) = 'Hi Ann, call.'
  and public.render_sms_body('A {nonsense} B', '{}'::jsonb) = 'A B',
  '36.2 an empty or unknown field leaves no gap and no stray space before punctuation');
select pg_temp.check_true(
  public.render_sms_body('{{first_name}} at {{ clinic }} with {ortho}', '{"patientFirstName":"Ann","clinicName":"Zztext Clinic","orthoName":"Dr Z"}'::jsonb)
    = 'Ann at Zztext Clinic with Dr Z',
  '36.3 the older {{first_name}} style is still accepted');
select pg_temp.check_true(
  public.render_sms_body('Hi {patientFirstName} at {clinicName}', '{"patientFirstName":"{clinicName}","clinicName":"Zztext Clinic"}'::jsonb)
    = 'Hi {clinicName} at Zztext Clinic',
  '36.4 a value that holds braces is never read again as a merge field');
select pg_temp.check_true(public.render_sms_body(null, '{}'::jsonb) = '' and public.render_sms_body('', '{}'::jsonb) = '',
  '36.5 an empty body renders as empty');
select pg_temp.check_true(
  (public.sms_merge_values((select v from t_ids where k = 'ann')::uuid) ->> 'patientFirstName') = 'Ann'
  and (public.sms_merge_values((select v from t_ids where k = 'ann')::uuid) ->> 'clinicName') = 'Zztext Clinic'
  and (public.sms_merge_values((select v from t_ids where k = 'ann')::uuid) ->> 'clinicPhone') = '0711112222'
  and (public.sms_merge_values((select v from t_ids where k = 'ann')::uuid) ->> 'reference') like 'REF-%'
  and (public.sms_merge_values((select v from t_ids where k = 'ann')::uuid) ->> 'orthoName') = '',
  '36.6 the merge values come from the referral, its clinic and its reference');
select pg_temp.check_true(
  public.cadence_template_key((select v from t_ids where k = 'ann')::uuid, 0) = 'coax_1_standard'
  and public.cadence_template_key((select v from t_ids where k = 'fam')::uuid, 0) = 'coax_1_existing_family'
  and public.cadence_template_key((select v from t_ids where k = 'fam')::uuid, 2) = 'coax_3'
  and public.cadence_template_key((select v from t_ids where k = 'ann')::uuid, 3) = 'coax_4_final',
  '36.7 the template follows the step, and an existing patient gets the existing family wording at step 0');

-- ---------------------------------------------------------------------------
-- 37. Who may use the text actions
-- ---------------------------------------------------------------------------
insert into public.sms_messages (referral_id, direction, template_key, body, to_phone, status, needs_review, error) values
  ((select v from t_ids where k = 'fix')::uuid, 'outbound', 'coax_2', 'Hello Fix', '0412345678', 'failed', true, 'Invalid mobile number');
insert into t_ids select 'failed', id::text from public.sms_messages where body = 'Hello Fix';
insert into public.sms_messages (referral_id, direction, body, from_phone, status, needs_review) values
  (null, 'inbound', 'Zztext unmatched reply', '0499999999', 'received', true);
insert into t_ids select 'inb', id::text from public.sms_messages where body = 'Zztext unmatched reply';
insert into public.sms_messages (referral_id, direction, body, from_phone, status, needs_review) values
  ((select v from t_ids where k = 'fix')::uuid, 'inbound', 'Zztext second reply', '0412345678', 'received', true);
insert into t_ids select 'inb2', id::text from public.sms_messages where body = 'Zztext second reply';

select pg_temp.as_anon();
select pg_temp.expect_error($$select api.sms_send('{"body":"x","toPhone":"0412345678"}'::jsonb)$$, '42501', '37.1 anon cannot send a text');
select pg_temp.expect_error($$select api.sms_resolve_review(gen_random_uuid())$$, '42501', '37.2 anon cannot resolve a review item');
select pg_temp.as_owner();
select pg_temp.as_user('00000000-0000-0000-0000-000000000094');
select pg_temp.expect_error($$select api.sms_send('{"body":"x","toPhone":"0412345678"}'::jsonb)$$, '42501', '37.3 a deactivated user cannot send');
select pg_temp.expect_error($$select api.sms_resend(gen_random_uuid(), null)$$, '42501', '37.4 a deactivated user cannot resend');
select pg_temp.expect_error($$select api.sms_resolve_review(gen_random_uuid())$$, '42501', '37.5 a deactivated user cannot resolve');
select pg_temp.expect_error($$select api.sms_link_inbound(gen_random_uuid(), gen_random_uuid())$$, '42501', '37.6 a deactivated user cannot link a reply');
select pg_temp.as_owner();

-- Take a permission away from the agent role and the matching actions stop working. Restored straight after.
delete from public.role_permissions where role_key = 'agent' and permission_key = 'sms.send';
select pg_temp.as_user('00000000-0000-0000-0000-000000000093');
select pg_temp.expect_error($$select api.sms_send('{"body":"x","toPhone":"0412345678"}'::jsonb)$$, '42501', '37.7 without sms.send an agent cannot send');
select pg_temp.expect_error($$select api.sms_resend(gen_random_uuid(), null)$$, '42501', '37.8 without sms.send an agent cannot resend');
select pg_temp.as_owner();
insert into public.role_permissions (role_key, permission_key) values ('agent', 'sms.send');
delete from public.role_permissions where role_key = 'agent' and permission_key = 'sms.review';
select pg_temp.as_user('00000000-0000-0000-0000-000000000093');
select pg_temp.expect_error($$select api.sms_resolve_review(gen_random_uuid())$$, '42501', '37.9 without sms.review an agent cannot resolve');
select pg_temp.expect_error($$select api.sms_link_inbound(gen_random_uuid(), gen_random_uuid())$$, '42501', '37.10 without sms.review an agent cannot link a reply');
select pg_temp.as_owner();
insert into public.role_permissions (role_key, permission_key) values ('agent', 'sms.review');

-- ---------------------------------------------------------------------------
-- 38. Coax is not connected: the switch is off (the shipped default)
-- ---------------------------------------------------------------------------
select pg_temp.check_true(not public.messaging_enabled(), '38.1 the messaging switch ships off');
select pg_temp.as_user('00000000-0000-0000-0000-000000000093');
select pg_temp.check_true((api.settings_get() ->> 'messagingEnabled') = 'false', '38.1b the screens are told texting is off');
select pg_temp.expect_error(
  format($f$select api.sms_send('{"referralId":"%s","body":"Hello","toPhone":"0412345678"}'::jsonb)$f$, (select v from t_ids where k = 'ann')),
  '55000', '38.2 a send is refused while Coax is not connected');
select pg_temp.expect_error(format($f$select api.sms_resend(%L::uuid, null)$f$, (select v from t_ids where k = 'failed')), '55000',
  '38.3 a resend is refused while Coax is not connected');

-- A logged call still works and leaves no text behind.
select api.contact_log(jsonb_build_object('referralId', (select v from t_ids where k = 'bob'), 'step', 0, 'channel', 'sms', 'outcome', 'coax_sent', 'at', '2030-03-01T02:00:00Z'));
select api.contact_log(jsonb_build_object('referralId', (select v from t_ids where k = 'bob'), 'step', 1, 'channel', 'call', 'outcome', 'lm_coax_sent', 'at', '2030-03-02T02:00:00Z'));
select pg_temp.as_owner();
select pg_temp.check_true(
  (select count(*) from public.sms_messages where referral_id = (select v from t_ids where k = 'bob')::uuid) = 0
  and (select current_step from public.referrals where id = (select v from t_ids where k = 'bob')::uuid) = 2,
  '38.4 a call that would send a text logs the call, moves the cadence on and queues nothing');
select pg_temp.check_true(
  public.queue_cadence_sms((select v from t_ids where k = 'ann')::uuid, 0) is null
  and (select count(*) from public.sms_messages where referral_id = (select v from t_ids where k = 'ann')::uuid) = 0,
  '38.5 the cadence text queue writes nothing while the switch is off');
select pg_temp.check_true(
  (select count(*) from public.sms_messages where referral_id in (select v::uuid from t_ids where k in ('ann', 'bob', 'fam', 'nop', 'dnc'))) = 0
  and (select status from public.sms_messages where id = (select v from t_ids where k = 'failed')::uuid) = 'failed',
  '38.6 refused sends wrote no row of any kind, and the failed text is untouched');

-- Reviewing needs no Coax.
select pg_temp.as_user('00000000-0000-0000-0000-000000000093');
select pg_temp.check_true(
  (api.sms_resolve_review((select v from t_ids where k = 'inb2')::uuid) ->> 'needsReview') = 'false',
  '38.7 resolving a review item works with the switch off');
select pg_temp.check_true(
  (api.sms_link_inbound((select v from t_ids where k = 'inb')::uuid, (select v from t_ids where k = 'ann')::uuid) ->> 'referralId') = (select v from t_ids where k = 'ann'),
  '38.8a linking a reply works with the switch off');
select pg_temp.check_true(
  (api.sms_list(jsonb_build_object('referralId', (select v from t_ids where k = 'ann'))) ->> 'total')::int = 1,
  '38.8b the linked reply shows on the referral');
select pg_temp.as_owner();
select pg_temp.check_true(
  (select needs_review from public.sms_messages where id = (select v from t_ids where k = 'inb')::uuid) = false
  and exists (select 1 from public.audit_log where summary = 'Reply linked to a referral' and entity_id = (select v from t_ids where k = 'inb'))
  and exists (select 1 from public.audit_log where summary = 'Text marked as dealt with' and entity_id = (select v from t_ids where k = 'inb2')),
  '38.9 both actions leave a plain language audit entry with no patient details');

-- ---------------------------------------------------------------------------
-- 39. The switch is on (set inside this rolled back transaction only)
-- ---------------------------------------------------------------------------
update public.app_settings set messaging_enabled = true where id = 'default';
select pg_temp.as_user('00000000-0000-0000-0000-000000000093');

select pg_temp.check_true((api.settings_get() ->> 'messagingEnabled') = 'true', '39.0 the screens are told texting is on');
select pg_temp.check_true(
  (api.sms_send(jsonb_build_object('referralId', (select v from t_ids where k = 'ann'), 'body', '  Hello Ann  ', 'toPhone', '0412 345 678', 'templateKey', 'coax_1_standard')) ->> 'status') = 'queued',
  '39.1 a send is queued');
select pg_temp.check_true(
  exists (select 1 from jsonb_array_elements(api.sms_list(jsonb_build_object('referralId', (select v from t_ids where k = 'ann'), 'direction', 'outbound')) -> 'items') x
          where x ->> 'body' = 'Hello Ann' and x ->> 'toPhone' = '0412345678' and x ->> 'templateKey' = 'coax_1_standard' and x ->> 'status' = 'queued'
            and x ->> 'direction' = 'outbound'),
  '39.2 the queued text holds the trimmed body, the digits only number and its template');
select pg_temp.expect_error($$select api.sms_send('{"body":"   ","toPhone":"0412345678"}'::jsonb)$$, '22023', '39.3 an empty message is refused');
select pg_temp.expect_error(format($f$select api.sms_send(jsonb_build_object('body', %L, 'toPhone', '0412345678'))$f$, repeat('x', 1601)), '22023', '39.4 a message over 1,600 characters is refused');
select pg_temp.expect_error($$select api.sms_send('{"body":"Hi {patientFirstName}","toPhone":"0412345678"}'::jsonb)$$, '22023', '39.5 a message with an unfilled merge field is refused');
select pg_temp.expect_error($$select api.sms_send('{"body":"Hello","toPhone":"12"}'::jsonb)$$, '22023', '39.6 a number that is not an Australian mobile is refused');
select pg_temp.expect_error($$select api.sms_send('{"body":"Hello"}'::jsonb)$$, '22023', '39.7 a send with no number is refused');
select pg_temp.expect_error($$select api.sms_send('{"body":"Hello","toPhone":"0412345678","templateKey":"nope"}'::jsonb)$$, '22023', '39.8 an unknown template is refused');
select pg_temp.expect_error($$select api.sms_send(jsonb_build_object('referralId', gen_random_uuid(), 'body', 'Hello', 'toPhone', '0412345678'))$$, 'P0002', '39.9 a referral that does not exist is refused');
select pg_temp.expect_error(
  format($f$select api.sms_send(jsonb_build_object('referralId', %L, 'body', 'Hello', 'toPhone', '0412345678'))$f$, (select v from t_ids where k = 'dnc')),
  '22023', '39.10 a do not contact patient is never texted');
select pg_temp.check_true(
  (api.sms_send('{"body":"Hello there","toPhone":"0412345678"}'::jsonb) ->> 'referralId') is null,
  '39.11 a text that belongs to no referral can still be sent (for example a reply to an unmatched number)');

-- The cadence queue renders the step's template for the referral
select pg_temp.check_true(
  (select api.contact_log(jsonb_build_object('referralId', (select v from t_ids where k = 'ann'), 'step', 0, 'channel', 'sms', 'outcome', 'coax_sent', 'at', '2030-03-01T02:00:00Z')) ->> 'step') = '0',
  '39.12 Coax #1 is logged for the referral');
select api.contact_log(jsonb_build_object('referralId', (select v from t_ids where k = 'ann'), 'step', 1, 'channel', 'call', 'outcome', 'lm_coax_sent', 'at', '2030-03-02T02:00:00Z'));
select pg_temp.as_owner();
select pg_temp.check_true(
  (select count(*) from public.sms_messages where referral_id = (select v from t_ids where k = 'ann')::uuid and template_key = 'coax_2' and status = 'queued') = 1
  and (select body from public.sms_messages where referral_id = (select v from t_ids where k = 'ann')::uuid and template_key = 'coax_2')
      = 'Hi Ann, we tried to reach you about your orthodontic referral to Ethos Orthodontics Zztext Clinic. Reply to this text or call 0711112222 to book.'
  and (select to_phone from public.sms_messages where referral_id = (select v from t_ids where k = 'ann')::uuid and template_key = 'coax_2') = '0412345678',
  '39.13 a Day 1 call that left a message queues Coax #2, with the patient, clinic and clinic phone filled in');

select pg_temp.as_user('00000000-0000-0000-0000-000000000093');
select api.contact_log(jsonb_build_object('referralId', (select v from t_ids where k = 'fix'), 'step', 0, 'channel', 'sms', 'outcome', 'coax_sent', 'at', '2030-03-01T02:00:00Z'));
select api.contact_log(jsonb_build_object('referralId', (select v from t_ids where k = 'fix'), 'step', 1, 'channel', 'call', 'outcome', 'lm_coax_sent', 'sendSms', false, 'at', '2030-03-02T02:00:00Z'));
select api.contact_log(jsonb_build_object('referralId', (select v from t_ids where k = 'nop'), 'step', 0, 'channel', 'call', 'outcome', 'spoke_pt_parent', 'at', '2030-03-01T02:00:00Z'));
select api.contact_log(jsonb_build_object('referralId', (select v from t_ids where k = 'nop'), 'step', 1, 'channel', 'call', 'outcome', 'lm_coax_sent', 'at', '2030-03-02T02:00:00Z'));
select pg_temp.as_owner();
select pg_temp.check_true(
  (select count(*) from public.sms_messages where referral_id = (select v from t_ids where k = 'fix')::uuid and status = 'queued') = 0,
  '39.14 a call logged with the text skipped queues no text');
select pg_temp.check_true(
  (select count(*) from public.sms_messages where referral_id = (select v from t_ids where k = 'nop')::uuid) = 0
  and (select current_step from public.referrals where id = (select v from t_ids where k = 'nop')::uuid) = 2,
  '39.15 a patient with no mobile number still has the call logged, and no text is queued');
insert into t_ids select 'fam_sms', public.queue_cadence_sms((select v from t_ids where k = 'fam')::uuid, 0)::text;
select pg_temp.check_true(
  (select template_key from public.sms_messages where id = (select v from t_ids where k = 'fam_sms')::uuid) = 'coax_1_existing_family'
  and public.queue_cadence_sms((select v from t_ids where k = 'dnc')::uuid, 0) is null
  and public.queue_cadence_sms(gen_random_uuid(), 0) is null,
  '39.16 the queue uses the existing family wording, and never queues for do not contact or an unknown referral');

-- Resend
insert into public.sms_messages (referral_id, direction, template_key, body, to_phone, status, needs_review, error) values
  ((select v from t_ids where k = 'dnc')::uuid, 'outbound', 'coax_2', 'Zztext dnc failed', '0412345678', 'failed', true, 'Number not reachable'),
  ((select v from t_ids where k = 'fix')::uuid, 'outbound', 'coax_3', 'Zztext no number', null, 'failed', true, 'No phone number on file'),
  ((select v from t_ids where k = 'fix')::uuid, 'outbound', 'coax_4_final', 'Zztext own number', '0412345678', 'failed', true, 'Number not reachable');
insert into t_ids select 'f_dnc', id::text from public.sms_messages where body = 'Zztext dnc failed';
insert into t_ids select 'f_nonum', id::text from public.sms_messages where body = 'Zztext no number';
insert into t_ids select 'f_own', id::text from public.sms_messages where body = 'Zztext own number';

select pg_temp.as_user('00000000-0000-0000-0000-000000000093');
select pg_temp.expect_error(format($f$select api.sms_resend(%L::uuid, '123')$f$, (select v from t_ids where k = 'failed')), '22023', '39.17 a corrected number that is not valid is refused');
select pg_temp.expect_error($$select api.sms_resend(gen_random_uuid(), null)$$, 'P0002', '39.18 resending a text that does not exist is refused');
select pg_temp.expect_error(format($f$select api.sms_resend(%L::uuid, null)$f$, (select v from t_ids where k = 'inb2')), '22023', '39.19 a reply cannot be resent');
select pg_temp.expect_error(format($f$select api.sms_resend(%L::uuid, null)$f$, (select v from t_ids where k = 'f_dnc')), '22023', '39.20 a failed text to a do not contact patient is never resent');
select pg_temp.expect_error(format($f$select api.sms_resend(%L::uuid, null)$f$, (select v from t_ids where k = 'f_nonum')), '22023', '39.21 a failed text with no number needs a corrected number first');
select pg_temp.check_true(
  (api.sms_resend((select v from t_ids where k = 'failed')::uuid, '0400 111 222') ->> 'toPhone') = '0400111222'
  and (api.sms_resend((select v from t_ids where k = 'f_own')::uuid, null) ->> 'toPhone') = '0412345678'
  and (api.sms_resend((select v from t_ids where k = 'f_nonum')::uuid, '0400 333 444') ->> 'status') = 'queued',
  '39.22 a resend can use a corrected number, the original number, or fill a missing one');
select pg_temp.expect_error(format($f$select api.sms_resend(%L::uuid, null)$f$, (select v from t_ids where k = 'failed')), '22023', '39.23 a text that is already queued cannot be resent again');
select pg_temp.as_owner();
select pg_temp.check_true(
  (select status::text || '/' || coalesce(error, 'none') || '/' || needs_review::text || '/' || to_phone from public.sms_messages where id = (select v from t_ids where k = 'failed')::uuid)
    = 'queued/none/false/0400111222'
  and exists (select 1 from public.audit_log where summary = 'Failed text queued to send again' and entity_id = (select v from t_ids where k = 'failed')),
  '39.24 a resend clears the error and the review flag, and is audited without patient details');

-- Linking a reply
select pg_temp.as_user('00000000-0000-0000-0000-000000000093');
select pg_temp.expect_error(
  format($f$select api.sms_link_inbound(%L::uuid, %L::uuid)$f$, (select v from t_ids where k = 'failed'), (select v from t_ids where k = 'ann')), '22023',
  '39.25 only a reply can be linked to a referral');
select pg_temp.expect_error(
  format($f$select api.sms_link_inbound(%L::uuid, gen_random_uuid())$f$, (select v from t_ids where k = 'inb2')), 'P0002', '39.26 linking to a referral that does not exist is refused');
select pg_temp.expect_error($$select api.sms_link_inbound(gen_random_uuid(), gen_random_uuid())$$, 'P0002', '39.27 linking a text that does not exist is refused');
select pg_temp.expect_error($$select api.sms_resolve_review(gen_random_uuid())$$, 'P0002', '39.28 resolving a text that does not exist is refused');
select pg_temp.as_owner();

-- Put the switch back to its shipped default for any test file that runs after this one.
update public.app_settings set messaging_enabled = false where id = 'default';
select pg_temp.check_true(not public.messaging_enabled(), '39.29 the switch is back off');
