-- 0053_user_delete.sql
-- Delete a person completely: their profile and their login. An administrator (users.manage) only.
-- A person with open referrals assigned cannot be deleted: reassign the work first, or deactivate them instead.
-- Closed referrals keep their history; their owner is cleared (the foreign key is set null).

-- How many open referrals (not booked, declined, do not contact or unsuccessful) are assigned to this person.
create or replace function api.user_delete_check(p_user uuid)
returns integer
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public.require_permission('users.manage');
  return (select count(*)::integer from public.referrals r
          where r.assigned_to = p_user and r.status not in ('booked', 'do_not_contact', 'unsuccessful', 'declined'));
end;
$$;
revoke all on function api.user_delete_check(uuid) from public, anon;
grant execute on function api.user_delete_check(uuid) to authenticated;

-- Removes the profile, then the login if there is one. The last active administrator guard still applies.
create or replace function api.user_delete(p_user uuid)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_name text;
  v_auth uuid;
  v_open integer;
begin
  perform public.require_permission('users.manage');

  if exists (select 1 from public.profiles p where p.id = p_user and p.auth_user_id = (select auth.uid())) then
    raise exception 'You cannot delete your own account.' using errcode = '42501';
  end if;

  select count(*)::integer into v_open from public.referrals r
  where r.assigned_to = p_user and r.status not in ('booked', 'do_not_contact', 'unsuccessful', 'declined');
  if v_open > 0 then
    raise exception 'This person has % open referral% assigned. Reassign them first, or deactivate the person instead.',
      v_open, case when v_open = 1 then '' else 's' end using errcode = '23503';
  end if;

  select p.name, p.auth_user_id into v_name, v_auth from public.profiles p where p.id = p_user;
  if not found then
    raise exception 'User not found.' using errcode = 'P0002';
  end if;

  perform public.write_audit('update', 'user', p_user::text, 'User deleted: ' || coalesce(v_name, 'unnamed'));
  delete from public.profiles where id = p_user;
  if v_auth is not null then
    delete from auth.users where id = v_auth;
  end if;
end;
$$;
revoke all on function api.user_delete(uuid) from public, anon;
grant execute on function api.user_delete(uuid) to authenticated;
