-- phase4h_realtime.test.sql
-- Live refresh (migration 0066): the three tables are in the Realtime publication and stay readable only by people who may view referrals.

select pg_temp.as_owner();
select pg_temp.check_true(exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'referrals'), '1.1 referrals is in the Realtime publication');
select pg_temp.check_true(exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'contact_attempts'), '1.2 contact_attempts is in the Realtime publication');
select pg_temp.check_true(exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'sms_messages'), '1.3 sms_messages is in the Realtime publication');
select pg_temp.check_true(not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and tablename not in ('referrals', 'contact_attempts', 'sms_messages')), '1.4 nothing else is published');

-- Listeners are checked against the select policies, so anonymous visitors get nothing and signed in people need referral.view.
select pg_temp.check_true(not has_table_privilege('anon', 'public.referrals', 'select'), '2.1 anonymous visitors cannot read referrals');
select pg_temp.check_true(not has_table_privilege('anon', 'public.sms_messages', 'select'), '2.2 anonymous visitors cannot read texts');
select pg_temp.check_true(not has_table_privilege('anon', 'public.contact_attempts', 'select'), '2.3 anonymous visitors cannot read contacts');
select pg_temp.check_true((select count(*) from pg_policy where polrelid in ('public.referrals'::regclass, 'public.contact_attempts'::regclass, 'public.sms_messages'::regclass) and polcmd = 'r') = 3, '2.4 each table has one select policy');
