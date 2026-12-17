-- Contact timeline and actions.
-- 1. Logging a contact for the current step or a later one moves the cadence past it, so a missed SMS never blocks the calls.
--    A contact for an earlier step is an update or an extra text and does not move the cadence.
-- 2. The cadence step labels read as plain actions.
-- 3. Staff can add and delete their own text templates. A template that a cadence step uses cannot be deleted.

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
begin
  select * into r from public.referrals where id = p_referral for update;
  if not found then
    raise exception 'That referral could not be found.' using errcode = 'P0002';
  end if;
  if r.closed_reason is not null or public.status_is_closed(r.status) then
    raise exception 'This referral is closed. Reopen it before logging a contact.' using errcode = '22023';
  end if;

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
    if p_step = 3 and p_outcome in ('lm_coax_sent', 'coax_sent', 'emailed') and v_settings.close_unsuccessful_after_final then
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
    'Contact logged: ' || p_outcome::text || ' (' || p_channel::text || ', step ' || p_step || ')');
  return v_att;
end;
$$;

update public.cadence_steps set label = case step
  when 0 then 'SMS' when 1 then 'Day 1 call' when 2 then 'Day 14 call' else '3 month final call' end;

create or replace function api.sms_template_create(p_name text, p_body text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_row public.sms_templates;
begin
  perform public.require_permission('templates.edit');
  if btrim(coalesce(p_name, '')) = '' then raise exception 'Give the template a name.' using errcode = '22023'; end if;
  if btrim(coalesce(p_body, '')) = '' then raise exception 'The text message cannot be empty.' using errcode = '22023'; end if;
  insert into public.sms_templates (key, name, step, body)
  values ('custom_' || replace(gen_random_uuid()::text, '-', ''), btrim(p_name), null, p_body)
  returning * into v_row;
  perform public.write_audit('settings_updated', 'sms_template', v_row.key, 'Text message template added');
  return jsonb_build_object('key', v_row.key, 'name', v_row.name, 'step', v_row.step, 'body', v_row.body, 'description', v_row.description);
end;
$$;

create or replace function api.sms_template_delete(p_key text)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
begin
  perform public.require_permission('templates.edit');
  if not exists (select 1 from public.sms_templates where key = p_key) then
    raise exception 'That text template could not be found.' using errcode = 'P0002';
  end if;
  if exists (select 1 from public.cadence_steps where template_key = p_key) then
    raise exception 'A cadence step sends this template. Choose another template for that step in Cadence first.' using errcode = '22023';
  end if;
  if (select count(*) from public.sms_templates) <= 1 then
    raise exception 'Keep at least one text template.' using errcode = '22023';
  end if;
  delete from public.sms_templates where key = p_key;
  perform public.write_audit('settings_updated', 'sms_template', p_key, 'Text message template deleted');
end;
$$;

revoke all on function api.sms_template_create(text, text), api.sms_template_delete(text) from public, anon;
grant execute on function api.sms_template_create(text, text), api.sms_template_delete(text) to authenticated;
