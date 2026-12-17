-- Work queue All shows every open referral once (migration 0046). All is now one row per referral: the ones due now plus
-- the ones not due yet, so its count matches Active on All referrals. A referral that also has an urgent, reply or ready
-- to book row keeps its cadence row in All. Those extra rows stay in the Urgent, Replies and other tabs. The Upcoming tab
-- no longer stops at 14 days. queue_items from 0010 and api.queue_page from 0044 otherwise unchanged.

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
    where r.closed_reason is null and not public.status_is_closed(r.status)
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
  -- To call us: every date, with the next follow up. A finished cadence is listed with a plain "Log call".
  select 'to_call:' || n.id, 'to_call', 'to_call', n.id, null::uuid,
         coalesce(n.na_label, 'Cadence finished. Log a call, book or close.'),
         case when n.has_na then n.step_action else 'Log call' end,
         n.next_action_at, coalesce(n.na_overdue, false), case when n.has_na then n.current_step::integer end
  from na n where n.status = 'to_call_us' and not (n.has_na and n.imp_backlog)
  union all
  -- Not due yet: the next step falls after today, however far away. Shown in All and in its own tab.
  select 'upcoming:' || n.id, 'upcoming', n.step_bucket, n.id, null::uuid,
         n.na_label, n.step_action, n.next_action_at, false, n.current_step::integer
  from na n where n.has_na and n.due_day > n.today
$$;

create or replace function api.queue_page(p_query jsonb default '{}'::jsonb)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_group text := coalesce(nullif(p_query ->> 'group', ''), 'all');
  v_step integer;
  v_owner uuid := public.try_uuid(nullif(p_query ->> 'ownerId', ''));
  v_raw text := nullif(btrim(left(coalesce(p_query ->> 'search', ''), 100)), '');
  v_name text := case when v_raw ~ '\d' then null else nullif(public.normalise_name(v_raw), '') end;
  v_npat text := case when v_name is null then null else '%' || public.like_escape(v_name) || '%' end;
  v_rpat text := case when v_raw is null then null else '%' || public.like_escape(v_raw) || '%' end;
  v_digits text := nullif(public.digits_only(v_raw), '');
  v_ppat text := case when length(coalesce(v_digits, '')) >= 4 then '%' || v_digits || '%' else null end;
  v_age text := nullif(p_query ->> 'ageGroup', '');
  v_clinic uuid := public.try_uuid(nullif(p_query ->> 'clinicId', ''));
  v_recv date := public.try_date(nullif(p_query ->> 'receivedOn', ''));
  v_as_of timestamptz := coalesce(public.try_timestamptz(nullif(p_query ->> 'asOf', '')), now());
  v_cutover date;
  v_filters boolean;
  v_sort text := nullif(p_query ->> 'sort', '');
  v_dir text := case when coalesce((p_query ->> 'desc')::boolean, false) then 'desc' else 'asc' end;
  v_limit integer := public.clamp_limit(nullif(p_query ->> 'limit', '')::integer);
  v_offset integer := greatest(0, coalesce(nullif(p_query ->> 'offset', '')::integer, 0));
  v_order text;
  v_result jsonb;
begin
  perform public.require_permission('referral.view');

  if v_group <> all (array['all', 'urgent', 'overdue', 'today', 'replies', 'sms_failed', 'to_call', 'upcoming', 'backlog']) then
    raise exception 'Unknown queue tab.' using errcode = '22023';
  end if;
  if nullif(p_query ->> 'step', '') is not null then
    if (p_query ->> 'step') !~ '^[0-3]$' then
      raise exception 'The cadence step is 0 to 3.' using errcode = '22023';
    end if;
    v_step := (p_query ->> 'step')::integer;
  end if;
  if nullif(p_query ->> 'ownerId', '') is not null and v_owner is null then
    raise exception 'Choose an owner from the list.' using errcode = '22023';
  end if;
  if nullif(p_query ->> 'asOf', '') is not null and public.try_timestamptz(nullif(p_query ->> 'asOf', '')) is null then
    raise exception 'Enter the queue time as a date and time.' using errcode = '22023';
  end if;

  if v_age is not null and v_age <> all (array['A', 'Y', 'C', 'none']) then
    raise exception 'Choose a type from the list.' using errcode = '22023';
  end if;
  if nullif(p_query ->> 'clinicId', '') is not null and v_clinic is null then
    raise exception 'Choose a location from the list.' using errcode = '22023';
  end if;
  if nullif(p_query ->> 'receivedOn', '') is not null and v_recv is null then
    raise exception 'Enter the received date as YYYY-MM-DD.' using errcode = '22023';
  end if;

  v_order := case
    when v_sort is null then null
    when v_sort = 'patient' then 'lower((s.ref_row).patient_last_name || '' '' || (s.ref_row).patient_first_name) @ nulls last'
    when v_sort = 'type' then '(s.ref_row).age_group::text @ nulls last'
    when v_sort = 'loc' then 'lower(s.clinic_code) @ nulls last'
    when v_sort = 'referrer' then 'lower(s.referrer_name) @ nulls last'
    when v_sort = 'received' then '(s.ref_row).received_at @ nulls last'
    when v_sort = 'sms' then '(case when s.text_status is null then ''Not sent'' when s.text_status = ''failed'' then ''SMS failed'' when s.text_status = ''delivered'' then ''SMS delivered'' else ''Sent'' end) @'
    when v_sort = 'progress' then '(s.ref_row).current_step @ nulls last'
    when v_sort = 'next' then 's.due_at @ nulls last'
    when v_sort = 'due' then 's.due_at @ nulls last'
    when v_sort = 'owner' then 'lower(s.owner_initials) @ nulls last'
    else 'unknown'
  end;
  if v_order = 'unknown' then
    raise exception 'Unknown sort field.' using errcode = '22023';
  end if;
  v_order := coalesce(replace(v_order, '@', v_dir),
    '(s.kind = ''upcoming''), array_position(array[''urgent'', ''to_call'', ''sms_book'', ''ready'', ''sms_failed'', ''sms_reply'', ''verify'', ''coax_due'', ''call_day1'', ''call_day14'', ''call_final'', ''backlog''], s.bucket), s.overdue desc, s.due_at nulls last');

  select queue_cutover_date into v_cutover from public.app_settings where id = 'default';
  v_filters := v_step is not null or v_owner is not null or v_raw is not null or v_age is not null or v_clinic is not null or v_recv is not null;

  execute format($q$
    with items as (select * from public.queue_items($1, $2)),
    rowset as (
      select i.key, i.kind, i.bucket, i.reason, i.action, i.due_at, i.overdue, i.step, i.referral_id,
             r as ref_row,
             coalesce(nullif(btrim(rf.first_name || ' ' || rf.last_name), ''), nullif(btrim(r.referrer_text ->> 'name'), '')) as referrer_name,
             rf.name_search as rf_name_search, public.normalise_name(r.referrer_text ->> 'name') as rf_text_name,
             pr.name as practice_name, c.name as clinic_name, c.code as clinic_code, o.full_name as ortho_name,
             sa.initials as assigned_initials, lt.text_json, lt.text_status,
             coalesce(r.assigned_to, lc.staff_id) as owner_id, os.initials as owner_initials
      from items i
      left join public.referrals r on r.id = i.referral_id
      left join public.referrers rf on rf.id = r.referrer_id
      left join public.practices pr on pr.id = rf.practice_id
      left join public.clinics c on c.id = r.preferred_clinic_id
      left join public.orthodontists o on o.id = r.preferred_orthodontist_id
      left join public.staff sa on sa.id = r.assigned_to
      left join lateral (
        select public.sms_json(m) as text_json, m.status::text as text_status
        from public.sms_messages m where m.referral_id = r.id and m.direction = 'outbound'
        order by m.created_at desc limit 1) lt on true
      left join lateral (
        select ca.staff_id from public.contact_attempts ca where ca.referral_id = r.id order by ca.at desc limit 1) lc on true
      left join public.staff os on os.id = coalesce(r.assigned_to, lc.staff_id)
    ),
    ranked as (
      select s.*,
             case when s.kind in ('item', 'upcoming') and s.referral_id is not null then
               row_number() over (
                 partition by s.referral_id, (s.kind in ('item', 'upcoming'))
                 order by case when s.kind = 'upcoming' then 7
                               when s.bucket in ('coax_due', 'call_day1', 'call_day14', 'call_final') then 1
                               when s.bucket = 'urgent' then 2 when s.bucket in ('sms_book', 'sms_reply') then 3
                               when s.bucket = 'ready' then 4 when s.bucket = 'verify' then 5 else 6 end, s.key)
             end as rk
      from rowset s
    ),
    flagged as (
      select s.*,
             (s.kind in ('item', 'upcoming') and (s.referral_id is null or s.rk = 1)) as g_all,
             (s.kind = 'item' and s.bucket = 'urgent') as g_urgent,
             (s.kind = 'item' and s.overdue) as g_overdue,
             (s.kind = 'item' and not s.overdue and s.due_at is not null) as g_today,
             (s.kind = 'item' and s.bucket in ('sms_book', 'ready', 'sms_reply')) as g_replies,
             (s.kind = 'item' and s.bucket = 'sms_failed') as g_sms_failed,
             (s.kind = 'to_call') as g_to_call,
             (s.kind = 'upcoming') as g_upcoming,
             (s.kind = 'backlog') as g_backlog,
             ($5::uuid is null or s.owner_id = $5) as owner_ok,
             (($6::text is null and $7::text is null and $11::text is null)
              or (s.referral_id is not null
                  and (($6::text is not null and ((s.ref_row).name_search like $6 or s.rf_name_search like $6 or s.rf_text_name like $6))
                       or ($7::text is not null and (s.ref_row).reference_number ilike $7)
                       or ($11::text is not null and (s.ref_row).phone like $11)))) as search_ok,
             (($12::text is null or (s.referral_id is not null
                  and case when $12 = 'none' then (s.ref_row).age_group is null else (s.ref_row).age_group::text = $12 end))
              and ($13::uuid is null or (s.referral_id is not null and (s.ref_row).preferred_clinic_id = $13))
              and ($14::date is null or (s.referral_id is not null and public.brisbane_day((s.ref_row).received_at) = $14))) as attr_ok,
             ($4::integer is null or s.step = $4) as step_ok
      from ranked s
    ),
    sel as (
      select f.*,
             case $3 when 'all' then f.g_all when 'urgent' then f.g_urgent when 'overdue' then f.g_overdue
                     when 'today' then f.g_today when 'replies' then f.g_replies when 'sms_failed' then f.g_sms_failed
                     when 'to_call' then f.g_to_call when 'upcoming' then f.g_upcoming else f.g_backlog end as in_group
      from flagged f
    )
    select jsonb_build_object(
      'items', coalesce((
        select jsonb_agg(z.item order by z.rn)
        from (
          select q.rn,
                 jsonb_build_object(
                   'key', q.key, 'bucket', q.bucket, 'reason', q.reason, 'action', q.action, 'dueAt', q.due_at,
                   'overdue', q.overdue, 'step', q.step,
                   'referral', case when q.referral_id is null then null
                                    else public.referral_json(q.ref_row) || jsonb_build_object(
                                      'referrerName', q.referrer_name, 'practiceName', q.practice_name, 'clinicName', q.clinic_name,
                                      'orthodontistName', q.ortho_name, 'ownerInitials', q.assigned_initials) end,
                   'latestText', q.text_json, 'ownerId', q.owner_id, 'ownerInitials', q.owner_initials) as item
          from (
            select s.*, row_number() over (order by %s, s.key) as rn
            from sel s
            where s.in_group and s.owner_ok and s.search_ok and s.attr_ok and s.step_ok
          ) q
          where q.rn > $9 and q.rn <= $9 + $10
        ) z), '[]'::jsonb),
      'total', (select count(*) from sel s where s.in_group and s.owner_ok and s.search_ok and s.attr_ok and s.step_ok),
      'offset', $9,
      'limit', $10,
      'counts', (select jsonb_build_object(
          'all', count(*) filter (where f.g_all and (not $8 or (f.owner_ok and f.search_ok and f.attr_ok and f.step_ok))),
          'urgent', count(*) filter (where f.g_urgent and (not $8 or (f.owner_ok and f.search_ok and f.attr_ok and f.step_ok))),
          'overdue', count(*) filter (where f.g_overdue and (not $8 or (f.owner_ok and f.search_ok and f.attr_ok and f.step_ok))),
          'today', count(*) filter (where f.g_today and (not $8 or (f.owner_ok and f.search_ok and f.attr_ok and f.step_ok))),
          'replies', count(*) filter (where f.g_replies and (not $8 or (f.owner_ok and f.search_ok and f.attr_ok and f.step_ok))),
          'sms_failed', count(*) filter (where f.g_sms_failed and (not $8 or (f.owner_ok and f.search_ok and f.attr_ok and f.step_ok))),
          'to_call', count(*) filter (where f.g_to_call and (not $8 or (f.owner_ok and f.search_ok and f.attr_ok and f.step_ok))),
          'upcoming', count(*) filter (where f.g_upcoming and (not $8 or (f.owner_ok and f.search_ok and f.attr_ok and f.step_ok))),
          'backlog', count(*) filter (where f.g_backlog and (not $8 or (f.owner_ok and f.search_ok and f.attr_ok and f.step_ok))),
          'open', (select count(*) from public.referrals x where x.closed_reason is null and not public.status_is_closed(x.status)))
        from flagged f),
      'stageCounts', (select jsonb_build_object(
          'all', count(*) filter (where s.in_group and s.owner_ok and s.search_ok and s.attr_ok),
          '0', count(*) filter (where s.in_group and s.owner_ok and s.search_ok and s.attr_ok and s.step = 0),
          '1', count(*) filter (where s.in_group and s.owner_ok and s.search_ok and s.attr_ok and s.step = 1),
          '2', count(*) filter (where s.in_group and s.owner_ok and s.search_ok and s.attr_ok and s.step = 2),
          '3', count(*) filter (where s.in_group and s.owner_ok and s.search_ok and s.attr_ok and s.step = 3))
        from sel s),
      'nextDue', (select jsonb_build_object('day', to_char(d.due_day, 'Dy FMDD Mon'), 'count', d.n)
        from (
          select public.brisbane_day(x.next_action_at) as due_day, count(*) as n
          from public.referrals x
          where x.closed_reason is null and not public.status_is_closed(x.status) and x.next_action_at is not null
            and public.brisbane_day(x.next_action_at) > public.brisbane_day($1)
          group by 1 order by 1 limit 1) d)
    )
  $q$, v_order)
  into v_result
  using v_as_of, v_cutover, v_group, v_step, v_owner, v_npat, v_rpat, v_filters, v_offset, v_limit, v_ppat, v_age, v_clinic, v_recv;

  return v_result;
end;
$$;
