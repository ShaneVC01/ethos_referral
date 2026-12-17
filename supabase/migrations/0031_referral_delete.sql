-- 0031_referral_delete.sql: delete a whole referral record (additive, one new function).
-- Allowed only while the referral is not booked. Contacts, attachment rows and referrer notices go with it by cascade.
-- Texts are deleted explicitly (their link would otherwise just be cleared). Import rows keep their row but lose the link.
-- Returns the storage paths of the attachments so the app can remove the files after the database says yes.
-- The audit entry is a plain summary with the reference number only, no patient details.
create or replace function api.referral_delete(p_id uuid)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_row public.referrals;
  v_paths jsonb;
begin
  perform public.require_permission('referral.edit');
  select * into v_row from public.referrals where id = p_id for update;
  if not found then
    raise exception 'That referral could not be found.' using errcode = 'P0002';
  end if;
  if v_row.status = 'booked' or v_row.closed_reason = 'booked' then
    raise exception 'A booked referral cannot be deleted.' using errcode = '22023';
  end if;
  select coalesce(jsonb_agg(a.storage_path), '[]'::jsonb) into v_paths from public.attachments a where a.referral_id = p_id;
  delete from public.sms_messages where referral_id = p_id;
  delete from public.referrals where id = p_id;
  perform public.write_audit('update', 'referral', p_id::text, 'Referral ' || coalesce(v_row.reference_number, '') || ' deleted');
  return jsonb_build_object('storagePaths', v_paths);
end;
$$;

revoke all on function api.referral_delete(uuid) from public, anon;
grant execute on function api.referral_delete(uuid) to authenticated;
