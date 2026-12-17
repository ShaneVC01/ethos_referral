-- Referral attachments may be up to 50 MB each (was 2 MB). The project wide Storage limit is already 50 MB.
-- The bucket limit is enforced by Storage; attachment_add repeats it so a record cannot claim a bigger file.
-- The public referral form keeps its own 2 MB limit in the public-referral-submit function.
update storage.buckets set file_size_limit = 52428800 where id = 'referral-attachments';

create or replace function api.attachment_add(p_referral uuid, p_file jsonb)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_name text := btrim(coalesce(p_file ->> 'fileName', ''));
  v_path text := coalesce(p_file ->> 'storagePath', '');
  v_mime text := coalesce(p_file ->> 'mimeType', '');
  v_size bigint;
  v_row public.attachments;
begin
  perform public.require_permission('attachment.manage');
  if jsonb_typeof(p_file) <> 'object' then
    raise exception 'Send the file details as an object.' using errcode = '22023';
  end if;
  if not exists (select 1 from public.referrals where id = p_referral) then
    raise exception 'That referral could not be found.' using errcode = 'P0002';
  end if;
  if v_name = '' or length(v_name) > 255 then
    raise exception 'The file needs a name of 255 characters or fewer.' using errcode = '22023';
  end if;
  if (p_file ->> 'sizeBytes') is null or (p_file ->> 'sizeBytes') !~ '^\d{1,10}$' then
    raise exception 'The file size is missing.' using errcode = '22023';
  end if;
  v_size := (p_file ->> 'sizeBytes')::bigint;
  if v_size > 52428800 then
    raise exception 'Files must be 50 MB or smaller.' using errcode = '22023';
  end if;
  if v_mime <> all (array['application/pdf', 'image/jpeg', 'image/png']) then
    raise exception 'Attach a PDF, JPEG or PNG file.' using errcode = '22023';
  end if;
  -- The path must sit under this referral's folder, so a record can never point at another referral's file.
  if v_path !~ ('^' || p_referral::text || '/[0-9a-fA-F-]{36}$') then
    raise exception 'The file was not uploaded to this referral.' using errcode = '22023';
  end if;
  if not exists (select 1 from storage.objects where bucket_id = 'referral-attachments' and name = v_path) then
    raise exception 'The file did not upload. Please try again.' using errcode = '22023';
  end if;

  insert into public.attachments (referral_id, storage_path, file_name, size_bytes, mime_type, uploaded_by)
  values (p_referral, v_path, v_name, v_size, v_mime, public.current_staff_id())
  returning * into v_row;
  perform public.write_audit('update', 'attachment', v_row.id::text, 'Attachment added');
  return public.attachment_json(v_row);
end;
$$;
