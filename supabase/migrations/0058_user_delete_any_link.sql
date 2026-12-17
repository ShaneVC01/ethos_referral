-- 0058_user_delete_any_link.sql
-- A person can only be deleted when nothing in the database points at them. Before, only open referrals
-- blocked it, so someone with thousands of logged contacts (the tracker import maps staff initials to
-- contact_attempts.staff_id) looked deletable and the delete would have blanked who made each contact.
-- Now any link blocks it: referrals they own or created, contacts they logged, files they uploaded,
-- imports they ran, notices they created or sent, and texts they marked read. Deactivate instead.

create or replace function api.user_delete_check(p_user uuid)
returns integer
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public.require_permission('users.manage');
  return (select count(*) from public.referrals r where r.assigned_to = p_user or r.created_by = p_user)::integer
       + (select count(*) from public.contact_attempts c where c.staff_id = p_user)::integer
       + (select count(*) from public.attachments a where a.uploaded_by = p_user)::integer
       + (select count(*) from public.import_batches b where b.created_by = p_user)::integer
       + (select count(*) from public.referrer_notifications n where n.created_by = p_user or n.sent_by = p_user)::integer
       + (select count(*) from public.sms_messages s where s.read_by = p_user)::integer;
end;
$$;
revoke all on function api.user_delete_check(uuid) from public, anon;
grant execute on function api.user_delete_check(uuid) to authenticated;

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
  v_linked integer;
begin
  perform public.require_permission('users.manage');

  if exists (select 1 from public.profiles p where p.id = p_user and p.auth_user_id = (select auth.uid())) then
    raise exception 'You cannot delete your own account.' using errcode = '42501';
  end if;

  v_linked := api.user_delete_check(p_user);
  if v_linked > 0 then
    raise exception 'This person has % record% linked to them (referrals, logged contacts and similar). They cannot be deleted. Deactivate the person instead.',
      v_linked, case when v_linked = 1 then '' else 's' end using errcode = '23503';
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
