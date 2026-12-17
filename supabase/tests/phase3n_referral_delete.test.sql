-- phase3n_referral_delete.test.sql: api.referral_delete (migration 0031). Self contained and rolled back. Fixture user ...0cf1.
do $$
begin
  if not (select bootstrap_completed from public.app_settings where id = 'default') then
    insert into auth.users (id, email, raw_user_meta_data)
    values ('00000000-0000-0000-0000-00000000cf0f', 'founder4@fixture.test', '{"full_name":"Fixture Founder Four"}');
  end if;
end $$;
insert into public.registration_domains (domain) values ('ethosorthodontics.com.au') on conflict do nothing;
insert into auth.users (id, email, raw_user_meta_data)
values ('00000000-0000-0000-0000-00000000cf01', 'dee.agent@ethosorthodontics.com.au', '{"full_name":"Dee Agent"}');

insert into public.referrals (id, patient_first_name, patient_last_name, source, submission_type, received_at, dedupe_key, reference_number, status)
values ('00000000-0000-0000-0000-00000000cf11', 'Del', 'Open', 'other', 'referring_patient', now(), 'fixture-cf11', 'REF-DEL-CF11', 'contacting'),
       ('00000000-0000-0000-0000-00000000cf12', 'Del', 'Booked', 'other', 'referring_patient', now(), 'fixture-cf12', 'REF-DEL-CF12', 'contacting');
insert into public.contact_attempts (referral_id, step, channel, outcome, at)
values ('00000000-0000-0000-0000-00000000cf11', 1, 'sms', 'coax_sent', now());
insert into public.sms_messages (referral_id, direction, body, status)
values ('00000000-0000-0000-0000-00000000cf11', 'outbound', 'Hello', 'sent');
insert into public.attachments (referral_id, storage_path, file_name, size_bytes, mime_type)
values ('00000000-0000-0000-0000-00000000cf11', '00000000-0000-0000-0000-00000000cf11/abc', 'a.pdf', 10, 'application/pdf');
update public.referrals set status = 'booked', closed_reason = 'booked', closed_at = now(), edge_patient_id = 'E123', booked_at = now() where id = '00000000-0000-0000-0000-00000000cf12';

select pg_temp.as_user('00000000-0000-0000-0000-00000000cf01');
select pg_temp.expect_error($$select api.referral_delete('00000000-0000-0000-0000-00000000cf12')$$, '22023', '1.1 a booked referral cannot be deleted');
select pg_temp.check_true(exists (select 1 from public.referrals where id = '00000000-0000-0000-0000-00000000cf12'), '1.2 the booked referral is still there');
select pg_temp.expect_error($$select api.referral_delete('00000000-0000-0000-0000-00000000cfff')$$, 'P0002', '1.3 an unknown referral is refused');
select pg_temp.check_true((select api.referral_delete('00000000-0000-0000-0000-00000000cf11') -> 'storagePaths' ->> 0) = '00000000-0000-0000-0000-00000000cf11/abc', '2.1 an open referral is deleted and its file paths come back');
select pg_temp.as_owner();
select pg_temp.check_true(not exists (select 1 from public.referrals where id = '00000000-0000-0000-0000-00000000cf11')
  and not exists (select 1 from public.contact_attempts where referral_id = '00000000-0000-0000-0000-00000000cf11')
  and not exists (select 1 from public.sms_messages where referral_id = '00000000-0000-0000-0000-00000000cf11')
  and not exists (select 1 from public.attachments where referral_id = '00000000-0000-0000-0000-00000000cf11'), '2.2 contacts, texts and attachment rows go with it');
select pg_temp.check_true(exists (select 1 from public.audit_log where entity_type = 'referral' and entity_id = '00000000-0000-0000-0000-00000000cf11' and summary = 'Referral REF-DEL-CF11 deleted'), '2.3 the deletion is audited without patient details');
