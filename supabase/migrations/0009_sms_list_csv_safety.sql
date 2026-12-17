-- 0009_sms_list_csv_safety.sql
-- Two follow ups to Phase 2c.
--   1. CSV cells that start with = + - or @ are neutralised, so a patient name typed into the public form can never run
--      as a formula when staff open an export in Excel.
--   2. api.sms_list: the read side of texts (the Inbox, the Inbox badge in the header and the texts on a referral).
--      No texts exist until Phase 3 sends them, so today it returns an empty page. Sending, resending, resolving and
--      linking replies arrive with Phase 3.

-- ---------------------------------------------------------------------------
-- CSV: a cell that starts with a formula character gets a leading apostrophe, which spreadsheets show as plain text.
-- ---------------------------------------------------------------------------
create or replace function public.csv_cell(p_value text)
returns text
language sql
immutable
set search_path = ''
as $$
  select case
    when p_value is null then ''
    else (case when p_value ~ '[",\r\n]' or p_value ~ '^[=+\-@\t\r]'
               then '"' || replace(case when p_value ~ '^[=+\-@\t\r]' then '''' || p_value else p_value end, '"', '""') || '"'
               else p_value end)
  end
$$;

-- ---------------------------------------------------------------------------
-- A reply that asks to book, such as "Yes please book". Mirrors isBookingRequest() in src/features/queue/queue-model.ts.
-- Negative replies never count.
-- ---------------------------------------------------------------------------
create or replace function public.is_booking_request(p_body text)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select coalesce(
    p_body ~* '\y(book|booking|appointment|appt|yes|please|interested|sign me up|available)\y'
    and p_body !~* '\y(not interested|wrong number|no thanks|unsubscribe|stop|do not|don''t|not now)\y',
    false)
$$;

create or replace function public.sms_json(m public.sms_messages)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object(
    'id', m.id, 'referralId', m.referral_id, 'direction', m.direction, 'templateKey', m.template_key, 'body', m.body,
    'toPhone', m.to_phone, 'fromPhone', m.from_phone, 'status', m.status, 'error', m.error, 'coaxId', m.coax_id,
    'inReplyToId', m.in_reply_to_id, 'needsReview', m.needs_review, 'createdAt', m.created_at, 'updatedAt', m.updated_at)
$$;

-- ---------------------------------------------------------------------------
-- Texts. Query: { referralId, direction, statuses[], needsReview, bookingRequest, search, sort, desc, offset, limit }
-- Sort fields: createdAt | patient | status | direction | reference | body. Newest first by default.
-- bookingRequest true or false only ever matches inbound replies.
-- ---------------------------------------------------------------------------
create or replace function api.sms_list(p_query jsonb default '{}'::jsonb)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_referral uuid := public.try_uuid(nullif(p_query ->> 'referralId', ''));
  v_direction text := nullif(p_query ->> 'direction', '');
  v_statuses text[];
  v_review boolean := (p_query ->> 'needsReview')::boolean;
  v_booking boolean := (p_query ->> 'bookingRequest')::boolean;
  v_raw text := nullif(btrim(left(coalesce(p_query ->> 'search', ''), 100)), '');
  v_pat text := case when v_raw is null then null else '%' || public.like_escape(v_raw) || '%' end;
  v_sort text := coalesce(nullif(p_query ->> 'sort', ''), 'createdAt');
  v_dir text := case when coalesce((p_query ->> 'desc')::boolean, true) then 'desc' else 'asc' end;
  v_limit integer := public.clamp_limit(nullif(p_query ->> 'limit', '')::integer);
  v_offset integer := greatest(0, coalesce(nullif(p_query ->> 'offset', '')::integer, 0));
  v_order text;
  v_result jsonb;
begin
  perform public.require_permission('referral.view');

  if nullif(p_query ->> 'referralId', '') is not null and v_referral is null then
    return jsonb_build_object('items', '[]'::jsonb, 'total', 0, 'offset', v_offset, 'limit', v_limit);
  end if;
  if v_direction is not null and v_direction <> all (enum_range(null::public.sms_direction)::text[]) then
    raise exception 'Unknown direction.' using errcode = '22023';
  end if;
  if jsonb_typeof(p_query -> 'statuses') = 'array' and jsonb_array_length(p_query -> 'statuses') > 0 then
    select array_agg(x) into v_statuses from jsonb_array_elements_text(p_query -> 'statuses') x;
    if exists (select 1 from unnest(v_statuses) s where s <> all (enum_range(null::public.sms_status)::text[])) then
      raise exception 'Unknown status.' using errcode = '22023';
    end if;
  end if;

  v_order := case v_sort
    when 'createdAt' then 'm.created_at @'
    when 'patient' then 'lower(btrim(r.patient_first_name || '' '' || r.patient_last_name)) @ nulls last'
    when 'status' then 'm.status::text @'
    when 'direction' then 'm.direction::text @'
    when 'reference' then 'r.reference_number @ nulls last'
    when 'body' then 'lower(m.body) @'
    else null
  end;
  if v_order is null then
    raise exception 'Unknown sort field.' using errcode = '22023';
  end if;
  v_order := replace(v_order, '@', v_dir);

  execute format($q$
    select jsonb_build_object(
      'items', coalesce(jsonb_agg(z.item order by z.rn), '[]'::jsonb),
      'total', coalesce(max(z.total), 0),
      'offset', $7,
      'limit', $8
    )
    from (
      select q.rn, q.total,
             public.sms_json(q.m) || jsonb_build_object(
               'patientName', q.patient_name, 'referenceNumber', q.reference_number, 'bookingRequest', q.booking_request) as item
      from (
        select m,
               nullif(btrim(r.patient_first_name || ' ' || r.patient_last_name), '') as patient_name,
               r.reference_number,
               (m.direction = 'inbound' and public.is_booking_request(m.body)) as booking_request,
               count(*) over () as total,
               row_number() over (order by %s, m.id) as rn
        from public.sms_messages m
        left join public.referrals r on r.id = m.referral_id
        where ($1::uuid is null or m.referral_id = $1)
          and ($2::text is null or m.direction::text = $2)
          and ($3::text[] is null or m.status::text = any ($3))
          and ($4::boolean is null or m.needs_review = $4)
          and ($5::boolean is null or (m.direction = 'inbound' and public.is_booking_request(m.body) = $5))
          and ($6::text is null or btrim(r.patient_first_name || ' ' || r.patient_last_name) ilike $6
               or r.reference_number ilike $6 or m.body ilike $6)
      ) q
      where q.rn > $7 and q.rn <= $7 + $8
    ) z
  $q$, v_order)
  into v_result
  using v_referral, v_direction, v_statuses, v_review, v_booking, v_pat, v_offset, v_limit;

  return v_result;
end;
$$;

revoke all on function public.csv_cell(text), public.is_booking_request(text), public.sms_json(public.sms_messages)
  from public, anon, authenticated;
revoke all on function api.sms_list(jsonb) from public, anon;
grant execute on function api.sms_list(jsonb) to authenticated;
