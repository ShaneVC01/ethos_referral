-- 0035_coax_schedule.sql
-- The schedule. pg_cron runs the jobs and pg_net calls the Edge Functions. Nothing here holds a secret.
--
-- ONE-OFF MANUAL STEP before the jobs can do anything (run once in the SQL editor, never committed):
--   select vault.create_secret('https://<project-ref>.supabase.co/functions/v1', 'coax_functions_url', 'Edge Functions base address');
--   select vault.create_secret('<service role key>', 'service_role_key', 'Bearer for the Coax Edge Functions (cron only)');
-- Until both exist, each job logs a warning and does nothing (internal.coax_invoke). The service role key is read from Vault at
-- run time, so it is never written into SQL, a migration or git.
--
-- Times are UTC. Brisbane is UTC+10 with no daylight saving, so 19:00 UTC is 05:00 the next morning.

create extension if not exists pg_cron with schema pg_catalog;
create extension if not exists pg_net;

-- POST to one Edge Function with the service role bearer. Returns the pg_net request id, or null when Vault is not set up yet.
create or replace function internal.coax_invoke(p_function text, p_body jsonb, p_timeout_ms integer default 60000)
returns bigint
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_base text;
  v_key text;
begin
  select decrypted_secret into v_base from vault.decrypted_secrets where name = 'coax_functions_url';
  select decrypted_secret into v_key from vault.decrypted_secrets where name = 'service_role_key';
  if v_base is null or v_key is null then
    raise warning 'Coax job skipped: the Vault secrets are not set yet (see supabase/README.md).';
    return null;
  end if;
  return net.http_post(
    url := rtrim(v_base, '/') || '/' || p_function,
    body := p_body,
    headers := jsonb_build_object('content-type', 'application/json', 'authorization', 'Bearer ' || v_key),
    timeout_milliseconds := p_timeout_ms);
end;
$$;

-- Every minute. Does nothing while texting is off, and nothing when no text is waiting, so the minute job costs no HTTP call.
create or replace function internal.coax_drain_if_due()
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
begin
  if public.messaging_enabled() and exists (
       select 1 from public.sms_messages where direction = 'outbound' and status in ('queued', 'sending')) then
    perform internal.coax_invoke('coax-send', '{"drain": true}'::jsonb, 60000);
  end if;
end;
$$;

revoke all on function internal.coax_invoke(text, jsonb, integer), internal.coax_drain_if_due() from public, anon, authenticated;

select cron.schedule('coax-send-drain', '* * * * *', $$select internal.coax_drain_if_due()$$);
select cron.schedule('coax-sync-locations', '0 19 * * *', $$select internal.coax_invoke('coax-sync-locations', '{}'::jsonb, 60000)$$);
select cron.schedule('coax-poll-enquiries', '15 19 * * *', $$select internal.coax_invoke('coax-poll-enquiries', '{}'::jsonb, 150000)$$);
