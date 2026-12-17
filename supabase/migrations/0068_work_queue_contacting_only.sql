-- 0068_work_queue_contacting_only.sql
-- The work queue is only the contact work still to do: an SMS, a 1st, 2nd or 3rd call. A referral leaves it when that work is over.
--
-- 1. A 3rd call entry with any outcome (a booking outcome aside) closes a Contacting referral as Unsuccessful. Before, only
--    "text sent" and "emailed" outcomes did, so "spoke with the patient" left it open with nothing left to do. A referral
--    already marked To call us, Declined, Booked or Do not contact keeps that status. The Log call outcome sheet sends keepOpen
--    when it also sets a referral outcome, so that outcome applies and no unsuccessful notice goes to the referrer.
-- 2. To call us referrals are not work for the team (the patient will call), so they leave the work queue. They stay on All referrals.
-- 3. Backfill. 341 Contacting referrals with a 3rd call entry become Unsuccessful, closed on the date of that entry (the tracker
--    import kept them at step 3). 50 Contacting referrals with no contact and no text become New. The backfill writes
--    no referrer notices: those referrals are old.
-- New means nothing has been sent or logged. The first SMS or call makes it Contacting (apply_contact_log, unchanged).


create or replace function public.apply_contact_log(
  p_referral uuid,
  p_step integer,
  p_channel public.contact_channel,
  p_outcome public.contact_outcome,
  p_at timestamptz,
  p_notes text,
  p_sms uuid,
  p_send_sms boolean
)
returns public.contact_attempts
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  r public.referrals;
  v_att public.contact_attempts;
  v_settings public.app_settings;
  v_prev_step integer;
  v_prev_status public.referral_status;
begin
  select * into r from public.referrals where id = p_referral for update;
  if not found then
    raise exception 'That referral could not be found.' using errcode = 'P0002';
  end if;
  if r.closed_reason is not null or public.status_is_closed(r.status) then
    raise exception 'This referral is closed. Reopen it before logging a contact.' using errcode = '22023';
  end if;

  v_prev_step := r.current_step;
  v_prev_status := r.status;

  insert into public.contact_attempts (referral_id, step, channel, outcome, staff_id, at, notes, sms_message_id)
  values (p_referral, p_step, p_channel, p_outcome, public.current_staff_id(), coalesce(p_at, now()), nullif(btrim(p_notes), ''), p_sms)
  returning * into v_att;

  if r.status = 'new' then
    r.status := 'contacting';
  end if;
  -- A call or text for this step or a later one completes it and any missed steps before it. An earlier step is only
  -- recorded: it is an update to a contact already logged, or an extra text, so the cadence does not move.
  if p_step >= r.current_step and r.current_step < 4 then
    r.current_step := p_step + 1;
    -- Day 1, Day 14 and final calls that left a message also send that step's text, unless the person skipped it.
    if p_step >= 1 and p_outcome in ('lm_coax_sent', 'coax_sent') and coalesce(p_send_sms, true) then
      perform public.queue_cadence_sms(r.id, p_step);
    end if;
    select * into v_settings from public.app_settings where id = 'default';
    if p_step = 3 and r.status = 'contacting' and p_outcome not in ('called_booked', 'booked_via_cc')
       and coalesce(current_setting('app.keep_open', true), '') <> '1' and v_settings.close_unsuccessful_after_final then
      r.status := 'unsuccessful';
      r.closed_reason := 'unsuccessful';
      r.closed_at := now();
      if v_settings.notify_referrer_on_unsuccessful and r.referrer_id is not null then
        perform public.create_notice(r.referrer_id, r.id, 'unsuccessful_contact', null, null);
      end if;
    end if;
  end if;

  update public.referrals set
    status = r.status, current_step = r.current_step, closed_reason = r.closed_reason, closed_at = r.closed_at,
    next_action_at = public.next_action_for(r.status, r.closed_reason, r.current_step, r.received_at)
  where id = r.id;

  perform public.write_audit('contact_logged', 'contact_attempt', v_att.id::text,
    'Contact logged: ' || p_outcome::text || ' (' || p_channel::text || ', ' || public.step_label(p_step) || ')'
    || case when r.current_step is distinct from v_prev_step
            then '. Progress moved from ' || public.step_label(v_prev_step) || ' to ' || public.step_label(r.current_step) else '' end
    || case when r.status is distinct from v_prev_status
            then '. Status changed from ' || v_prev_status::text || ' to ' || r.status::text else '' end);
  return v_att;
end;
$$;

create or replace function api.contact_log(p_input jsonb)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_in jsonb := coalesce(p_input, '{}'::jsonb);
  v_referral uuid := public.try_uuid(v_in ->> 'referralId');
  v_step integer;
  v_at timestamptz := public.try_timestamptz(nullif(v_in ->> 'at', ''));
  v_sms uuid := public.try_uuid(nullif(v_in ->> 'smsMessageId', ''));
  v_att public.contact_attempts;
begin
  perform public.require_permission('contact.log');
  if jsonb_typeof(v_in) <> 'object' then
    raise exception 'Send the contact as an object.' using errcode = '22023';
  end if;
  if not exists (select 1 from public.referrals where id = v_referral) then
    raise exception 'That referral could not be found.' using errcode = 'P0002';
  end if;
  if (v_in ->> 'step') is null or (v_in ->> 'step') !~ '^[0-3]$' then
    raise exception 'Choose the cadence step.' using errcode = '22023';
  end if;
  v_step := (v_in ->> 'step')::integer;
  if (v_in ->> 'channel') is null or (v_in ->> 'channel') <> all (enum_range(null::public.contact_channel)::text[]) then
    raise exception 'Choose how the contact was made.' using errcode = '22023';
  end if;
  if (v_in ->> 'outcome') is null or (v_in ->> 'outcome') <> all (enum_range(null::public.contact_outcome)::text[]) then
    raise exception 'Choose the outcome.' using errcode = '22023';
  end if;
  if nullif(v_in ->> 'at', '') is not null and v_at is null then
    raise exception 'Enter the contact time as a date and time.' using errcode = '22023';
  end if;
  if length(coalesce(v_in ->> 'notes', '')) > 2000 then
    raise exception 'Keep the notes under 2,000 characters.' using errcode = '22023';
  end if;
  if v_sms is not null and not exists (select 1 from public.sms_messages where id = v_sms) then
    raise exception 'That text message could not be found.' using errcode = 'P0002';
  end if;

  -- keepOpen: the caller sets a referral outcome next, so a 3rd call must not close the referral as unsuccessful first.
  perform set_config('app.keep_open', case when coalesce((v_in ->> 'keepOpen')::boolean, false) then '1' else '' end, true);
  v_att := public.apply_contact_log(
    v_referral, v_step, (v_in ->> 'channel')::public.contact_channel, (v_in ->> 'outcome')::public.contact_outcome,
    v_at, v_in ->> 'notes', v_sms, coalesce((v_in ->> 'sendSms')::boolean, true));
  perform set_config('app.keep_open', '', true);
  return public.contact_json(v_att);
end;
$$;

create or replace function public.queue_items(p_as_of timestamptz, p_cutover date)
returns table (
  key text, kind text, bucket text, referral_id uuid, message_id uuid,
  reason text, action text, due_at timestamptz, overdue boolean, step integer
)
language sql
stable
set search_path = ''
as $$
  with ctx as (
    select public.brisbane_day(p_as_of) as today,
           coalesce(p_cutover, public.brisbane_day(p_as_of - interval '14 days')) as cutover
  ),
  nx as (
    select r.*, c.today, c.cutover,
           case when r.next_action_at is null then null else public.brisbane_day(r.next_action_at) end as due_day,
           coalesce(cs.label, 'Next step') as step_label
    from public.referrals r
    cross join ctx c
    left join public.cadence_steps cs on cs.step = r.current_step
    where r.closed_reason is null and not public.status_is_closed(r.status) and r.status <> 'to_call_us'
  ),
  na as (
    select n.*,
           (n.next_action_at is not null) as has_na,
           (n.next_action_at is not null and n.due_day < n.today) as na_overdue,
           case when n.next_action_at is null then null
                else n.step_label || case when n.due_day < n.today then ' overdue, was due ' else ' due ' end
                     || to_char(n.due_day, 'Dy FMDD Mon') end as na_label,
           (n.import_batch_id is not null and n.due_day < n.cutover) as imp_backlog,
           case n.current_step when 0 then 'Send Coax #1' when 1 then 'Log Day 1 call' when 2 then 'Log Day 14 call'
                else 'Log 3 month final call' end as step_action,
           case n.current_step when 0 then 'coax_due' when 1 then 'call_day1' when 2 then 'call_day14' else 'call_final' end as step_bucket
    from nx n
  )
  -- Urgent referrals: a call today, whatever the cadence says.
  select 'urgent:' || n.id, 'item', 'urgent', n.id, null::uuid,
         coalesce(n.na_label, 'Urgent referral'), 'Call today', n.next_action_at, coalesce(n.na_overdue, false),
         case when n.has_na then n.current_step::integer end
  from na n where n.flag_urgent
  union all
  -- New online referrals to check.
  select 'verify:' || n.id, 'item', 'verify', n.id, null::uuid,
         'New online referral. Check the details and confirm the first text went out.', 'Verify referral', n.received_at, false, null::integer
  from na n where n.source = 'ethos_online' and n.status = 'new'
  union all
  -- The next cadence step is due today or earlier. Imported work from before the cutover is the backlog.
  select (case when n.current_step = 0 then 'coax:' else 'call:' end) || n.id,
         case when n.imp_backlog then 'backlog' else 'item' end,
         case when n.imp_backlog then 'backlog' else n.step_bucket end,
         n.id, null::uuid, n.na_label, n.step_action, n.next_action_at, n.na_overdue, n.current_step::integer
  from na n where n.has_na and n.due_day <= n.today
  union all
  -- Texts that need a person: failed sends and replies. Texts on a closed referral drop off Today (they stay in the Inbox).
  select (case when m.direction = 'outbound' then 'sms_failed:' when public.is_booking_request(m.body) then 'sms_book:' else 'sms_reply:' end) || m.id,
         'item',
         case when m.direction = 'outbound' then 'sms_failed' when public.is_booking_request(m.body) then 'sms_book' else 'sms_reply' end,
         m.referral_id, m.id,
         case when m.direction = 'outbound' then 'Text not delivered: ' || coalesce(m.error, 'unknown cause')
              else 'Reply: "' || m.body || '"' end,
         case when m.direction = 'outbound' then 'Fix number and resend'
              when public.is_booking_request(m.body) then 'Reply: wants to book' else 'Reply: review' end,
         null::timestamptz, false, null::integer
  from public.sms_messages m
  where m.needs_review
    and ((m.direction = 'outbound' and m.status = 'failed') or m.direction = 'inbound')
    and (m.referral_id is null or exists (select 1 from nx o where o.id = m.referral_id))
  union all
  -- Ready to book: the last contact spoke with the patient or parent and no booking reply is already waiting.
  select 'ready:' || n.id, 'item', 'ready', n.id, null::uuid,
         'Spoke with the patient or parent. Book in Edge, then record it here.', 'Book in Edge', lc.at, false, null::integer
  from na n
  join lateral (select ca.outcome, ca.at from public.contact_attempts ca where ca.referral_id = n.id order by ca.at desc limit 1) lc on true
  where lc.outcome = 'spoke_pt_parent'
    and not exists (select 1 from public.sms_messages m
                    where m.referral_id = n.id and m.needs_review and m.direction = 'inbound' and public.is_booking_request(m.body))
  union all
  -- Not due yet: the next step falls after today, however far away. Shown in All and in its own tab.
  select 'upcoming:' || n.id, 'upcoming', n.step_bucket, n.id, null::uuid,
         n.na_label, n.step_action, n.next_action_at, false, n.current_step::integer
  from na n where n.has_na and n.due_day > n.today
$$;

-- Backfill 1: Contacting referrals with a 3rd call entry become Unsuccessful, closed on the date of the last such entry.
with a as (
  select r.id, max(c.at) as last_at
  from public.referrals r
  join public.contact_attempts c on c.referral_id = r.id
  where r.status = 'contacting' and r.closed_reason is null and c.step = 3 and c.outcome not in ('called_booked', 'booked_via_cc')
  group by r.id
), upd as (
  update public.referrals r
  set status = 'unsuccessful', closed_reason = 'unsuccessful', closed_at = a.last_at, current_step = 4, next_action_at = null
  from a where r.id = a.id
  returning r.id
)
insert into public.audit_log (actor_id, actor_name, action, entity_type, entity_id, summary)
select null, 'Data migration', 'update', 'referral', id::text, 'Status changed from contacting to unsuccessful: a 3rd call was already recorded' from upd;

-- Backfill 2: Contacting referrals with nothing sent and nothing logged become New.
with upd as (
  update public.referrals r set status = 'new'
  where r.status = 'contacting' and r.closed_reason is null
    and not exists (select 1 from public.contact_attempts c where c.referral_id = r.id)
    and not exists (select 1 from public.sms_messages m where m.referral_id = r.id and m.direction = 'outbound')
  returning r.id
)
insert into public.audit_log (actor_id, actor_name, action, entity_type, entity_id, summary)
select null, 'Data migration', 'update', 'referral', id::text, 'Status changed from contacting to new: nothing has been sent or logged yet' from upd;
