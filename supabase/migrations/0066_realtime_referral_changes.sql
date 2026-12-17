-- 0066_realtime_referral_changes.sql
-- Live refresh for the work queue, All referrals and the Inbox. The three tables behind them join the supabase_realtime
-- publication, so the browser is told when a referral, a contact or a text is added, changed or deleted. The browser ignores
-- the row and just reloads what it shows (through the api functions, so every permission rule still applies).
--
-- Who receives changes: Realtime checks each signed in listener against the table's select policy (referral.view, migration
-- 0003). Anonymous visitors receive nothing. Nothing else about the tables changes.
-- Why not Broadcast from the database: it needs daily partitions of realtime.messages, and this project has none.

do $$
declare
  t text;
begin
  if not exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    return;
  end if;
  foreach t in array array['referrals', 'contact_attempts', 'sms_messages'] loop
    if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = t) then
      execute format('alter publication supabase_realtime add table public.%I', t);
    end if;
  end loop;
end;
$$;
