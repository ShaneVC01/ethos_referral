-- SMS merge field {referralMonth}: the month name of the day the referral was received, in clinic time.
create or replace function public.sms_merge_values(p_referral uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $f$
  select jsonb_build_object(
    'patientFirstName', coalesce(nullif(btrim(r.patient_first_name), ''), 'there'),
    'patientLastName', coalesce(btrim(r.patient_last_name), ''),
    'clinicName', coalesce(btrim(c.name), ''),
    'clinicPhone', coalesce(btrim(c.phone), ''),
    'orthoTitle', coalesce(btrim(o.title), ''),
    'orthoName', coalesce(btrim(o.full_name), ''),
    'orthoLastName', coalesce(btrim(o.last_name), ''),
    'referrerName', coalesce(nullif(btrim(rf.first_name || ' ' || rf.last_name), ''), nullif(btrim(r.referrer_text ->> 'name'), ''), ''),
    'referrerTitle', coalesce(btrim(rf.title), ''),
    'referrerLastName', coalesce(btrim(rf.last_name), ''),
    'userFirstName', coalesce((select p.first_name from public.profiles p where p.id = public.current_staff_id()), ''),
    'reference', coalesce(r.reference_number, ''),
    'referralMonth', (array['January','February','March','April','May','June','July','August','September','October','November','December'])
      [extract(month from (r.received_at at time zone 'Australia/Brisbane'))::integer])
  from public.referrals r
  left join public.clinics c on c.id = r.preferred_clinic_id
  left join public.orthodontists o on o.id = r.preferred_orthodontist_id
  left join public.referrers rf on rf.id = r.referrer_id
  where r.id = p_referral
$f$;

create or replace function public.render_sms_body(p_body text, p_values jsonb)
returns text
language plpgsql
immutable
set search_path = ''
as $f$
declare
  v_rest text := coalesce(p_body, '');
  v_out text := '';
  m text[];
  v_pos integer;
  v_name text;
  v_token text;
begin
  loop
    m := regexp_match(v_rest, '(\{\{\s*(\w+)\s*\}\}|\{(\w+)\})');
    exit when m is null;
    v_pos := strpos(v_rest, m[1]);
    v_name := coalesce(m[2], m[3]);
    v_token := case v_name
      when 'first_name' then 'patientFirstName'
      when 'clinic' then 'clinicName'
      when 'ortho' then 'orthoName'
      when 'referrer' then 'referrerName'
      when 'patientFirstName' then v_name when 'clinicName' then v_name when 'clinicPhone' then v_name
      when 'orthoName' then v_name when 'referrerName' then v_name when 'reference' then v_name
      when 'patientLastName' then v_name when 'orthoTitle' then v_name when 'orthoLastName' then v_name
      when 'referrerTitle' then v_name when 'referrerLastName' then v_name when 'userFirstName' then v_name
      when 'referralMonth' then v_name
      else null
    end;
    v_out := v_out || left(v_rest, v_pos - 1) || coalesce(btrim(p_values ->> v_token), '');
    v_rest := substr(v_rest, v_pos + length(m[1]));
  end loop;
  v_out := v_out || v_rest;
  v_out := regexp_replace(v_out, '[ \t]{2,}', ' ', 'g');
  v_out := regexp_replace(v_out, ' ([,.])', '\1', 'g');
  return btrim(v_out);
end;
$f$;
