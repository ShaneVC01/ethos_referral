-- 0059_referral_owner.sql
-- One definition of "owner" on every screen: the person the referral is assigned to, or when nobody is assigned the
-- person who logged the latest contact. The work queue already works this way. The referrals list and the single
-- referral now return it too, as ownerId and ownerInitials, and the list sorts by it.

create or replace function api.referrals_list(p_query jsonb default '{}'::jsonb)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_args jsonb;
  v_order text;
  v_limit integer := public.clamp_limit(nullif(p_query ->> 'limit', '')::integer);
  v_offset integer := greatest(0, coalesce(nullif(p_query ->> 'offset', '')::integer, 0));
  v_result jsonb;
begin
  perform public.require_permission('referral.view');
  v_args := public.referral_filter_args(p_query);
  v_order := public.referral_order(p_query);

  execute format($q$
    select jsonb_build_object(
      'items', coalesce(jsonb_agg(z.item order by z.rn), '[]'::jsonb),
      'total', coalesce(max(z.total), 0),
      'offset', $2,
      'limit', $3
    )
    from (
      select q.rn, q.total,
             public.referral_json(q.r) || jsonb_build_object(
               'referrerName', q.referrer_name, 'practiceName', q.practice_name, 'clinicName', q.clinic_name,
               'orthodontistName', q.ortho_name, 'ownerInitials', q.owner_initials, 'ownerId', q.owner_id) as item
      from (
        select r,
               coalesce(nullif(btrim(rf.first_name || ' ' || rf.last_name), ''), nullif(btrim(r.referrer_text ->> 'name'), '')) as referrer_name,
               pr.name as practice_name, c.name as clinic_name, o.full_name as ortho_name, s.initials as owner_initials, s.id as owner_id,
               count(*) over () as total,
               row_number() over (order by %s, r.id) as rn
        from public.referrals r
        left join public.referrers rf on rf.id = r.referrer_id
        left join public.practices pr on pr.id = rf.practice_id
        left join public.clinics c on c.id = r.preferred_clinic_id
        left join public.orthodontists o on o.id = r.preferred_orthodontist_id
        left join lateral (
          select ca.staff_id from public.contact_attempts ca where ca.referral_id = r.id order by ca.at desc limit 1) lc on true
        left join public.staff s on s.id = coalesce(r.assigned_to, lc.staff_id)
        where %s
      ) q
      where q.rn > $2 and q.rn <= $2 + $3
    ) z
  $q$, v_order, public.referral_where())
  into v_result
  using v_args, v_offset, v_limit;

  return v_result;
end;
$$;

create or replace function api.referral_get(p_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_row public.referrals;
  v_owner public.staff;
begin
  perform public.require_permission('referral.view');
  select * into v_row from public.referrals where id = p_id;
  if not found then
    return null;
  end if;
  select s.* into v_owner from public.staff s
  where s.id = coalesce(v_row.assigned_to, (select ca.staff_id from public.contact_attempts ca where ca.referral_id = v_row.id order by ca.at desc limit 1));
  return public.referral_json(v_row) || jsonb_build_object('ownerId', v_owner.id, 'ownerInitials', v_owner.initials);
end;
$$;
