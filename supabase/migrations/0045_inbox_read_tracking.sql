-- Inbox read tracking (migration 0045). A reply is unread until the first person reads it. That person is recorded and
-- the reply is read for everyone. api.sms_mark_read flags replies read (never un-reads), api.sms_list returns readAt and
-- takes unreadOnly. Replies already received and not waiting in the Inbox start as read, so only live work shows as new.

alter table public.sms_messages
  add column if not exists read_at timestamptz,
  add column if not exists read_by uuid references public.profiles (id) on delete set null;

update public.sms_messages set read_at = updated_at where direction = 'inbound' and not needs_review and read_at is null;

create or replace function api.sms_mark_read(p_ids uuid[])
returns integer
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_n integer;
begin
  perform public.require_permission('referral.view');
  if coalesce(array_length(p_ids, 1), 0) > 500 then
    raise exception 'Mark 500 texts or fewer as read at a time.' using errcode = '22023';
  end if;
  update public.sms_messages
     set read_at = now(), read_by = public.current_staff_id()
   where id = any (coalesce(p_ids, '{}')) and direction = 'inbound' and read_at is null;
  get diagnostics v_n = row_count;
  return v_n;
end;
$$;

revoke all on function api.sms_mark_read(uuid[]) from public, anon;
grant execute on function api.sms_mark_read(uuid[]) to authenticated;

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
  v_unread boolean := coalesce((p_query ->> 'unreadOnly')::boolean, false);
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
               'patientName', q.patient_name, 'referenceNumber', q.reference_number, 'bookingRequest', q.booking_request,
               'readAt', (q.m).read_at) as item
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
          and (not $9 or (m.direction = 'inbound' and m.read_at is null))
          and ($6::text is null or btrim(r.patient_first_name || ' ' || r.patient_last_name) ilike $6
               or r.reference_number ilike $6 or m.body ilike $6)
      ) q
      where q.rn > $7 and q.rn <= $7 + $8
    ) z
  $q$, v_order)
  into v_result
  using v_referral, v_direction, v_statuses, v_review, v_booking, v_pat, v_offset, v_limit, v_unread;

  return v_result;
end;
$$;

revoke all on function api.sms_list(jsonb) from public, anon;
grant execute on function api.sms_list(jsonb) to authenticated;
