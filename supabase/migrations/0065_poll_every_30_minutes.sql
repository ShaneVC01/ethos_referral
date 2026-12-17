-- 0065_poll_every_30_minutes.sql
-- Coax has no reply webhook, so the poll is how replies arrive. It ran once a day at 05:15 Brisbane. It now runs every 30 minutes
-- from 05:00 to 19:00 Brisbane. Times are UTC and Brisbane is UTC+10 with no daylight saving:
--   05:00 to 18:30 Brisbane = 19:00 to 08:30 UTC (hours 19-23 and 0-8, at :00 and :30)
--   19:00 Brisbane          = 09:00 UTC (the second job, because one cron line cannot also stop at :00 of hour 9)
-- The location sync stays daily at 05:00 Brisbane.

do $$
begin
  if exists (select 1 from cron.job where jobname = 'coax-poll-enquiries') then
    perform cron.unschedule('coax-poll-enquiries');
  end if;
  if exists (select 1 from cron.job where jobname = 'coax-poll-enquiries-1900') then
    perform cron.unschedule('coax-poll-enquiries-1900');
  end if;
end;
$$;

select cron.schedule('coax-poll-enquiries', '0,30 0-8,19-23 * * *', $$select internal.coax_invoke('coax-poll-enquiries', '{}'::jsonb, 150000)$$);
select cron.schedule('coax-poll-enquiries-1900', '0 9 * * *', $$select internal.coax_invoke('coax-poll-enquiries', '{}'::jsonb, 150000)$$);
