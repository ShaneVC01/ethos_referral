-- 0015_import.sql
-- The tracker import on the server: stage, list, commit and roll back, all in chunks so no call runs long.
-- Depends on 0001 (import tables), 0008 (referral helpers) and 0014.
--
-- Rules the importer follows (each one is tested in tests/phase3e_import.test.sql):
--   * The browser parses the file. The server never trusts it: every row is checked again with the same rules as a
--     referral typed into the app (public.referral_clean_input), at stage and again at commit.
--   * The match key is name and phone only (the tracker has no date of birth). A referral already in the app may have
--     a date of birth in its key, so matching compares the name and phone part and then looks at the dates of birth:
--     different known dates of birth are a conflict (left for a person), a missing one is not.
--   * "Unchanged" means the same source row was already applied by a batch that is committed and not rolled back.
--     Previews, abandoned attempts and rolled back batches never hide a row.
--   * Commit decides "new or merge" from what exists at that moment, in file order, so a patient copied into a later
--     month merges into the first row and a second import of the same file creates nothing.
--   * Merge fills blanks, keeps the earliest received date, never reopens or changes a closed referral, only closes an
--     open one the file says is closed, and adds contact attempts that are not already there.
--   * No side effects: contact attempts are inserted directly (never through apply_contact_log), so an import queues no
--     text, raises no notice and closes nothing by the cadence rules. One audit entry per batch, not per referral.
--   * Commit and rollback run in chunks, mark each row done, and can be repeated. A failed chunk loses nothing: run
--     it again. A half applied batch can be finished or rolled back.
--   * Rollback deletes only referrals the batch created that nobody has touched since. Referrals that were worked on
--     are kept and counted. Merged changes are not undone.

-- ---------------------------------------------------------------------------
-- Columns
-- ---------------------------------------------------------------------------
alter table import_batches
  add column commit_started_at timestamptz;      -- set by the first commit chunk. Not null with status staged = part applied

alter table import_rows
  add column seq bigint generated always as identity,   -- file order, used to apply rows in order and in chunks
  add column closed_at timestamptz,                     -- when the source says the referral closed (history)
  add column applied_at timestamptz,                    -- set when the row has been written to a referral
  add column created boolean,                           -- applied: true = created the referral, false = merged into one
  add column rolled_back_at timestamptz;                -- set when rollback has dealt with the row (deleted or kept)

create index import_rows_batch_seq on import_rows (batch_id, seq);
create index import_rows_batch_key on import_rows (batch_id, dedupe_key);
create index import_rows_applied_hash on import_rows (row_hash) where applied_at is not null;

-- A role that can open referrals or referrers also needs the reference data every page loads (lookups.view).
update permissions set requires = array['lookups.view'] where key in ('referral.view', 'referrer.view') and requires = '{}';

-- ---------------------------------------------------------------------------
-- Helpers (not callable by the browser)
-- ---------------------------------------------------------------------------
create or replace function public.import_batch_json(b public.import_batches)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object(
    'id', b.id,
    'fileName', b.file_name,
    'status', b.status,
    'createdAt', b.created_at,
    'createdBy', b.created_by,
    'committedAt', b.committed_at,
    'rolledBackAt', b.rolled_back_at,
    'counts', jsonb_build_object(
      'new', b.count_new, 'unchanged', b.count_unchanged, 'updated', b.count_updated,
      'conflict', b.count_conflict, 'error', b.count_error),
    'applying', (b.status = 'staged' and b.commit_started_at is not null),
    'kept', case when b.status = 'rolled_back'
      then (select count(*) from public.import_rows x
            where x.batch_id = b.id and x.created and x.rolled_back_at is not null and x.referral_id is not null)
      else 0 end)
$$;
revoke all on function public.import_batch_json(public.import_batches) from public, anon, authenticated;

-- Recounts a batch. p_applied false counts the staged classification, true counts what was actually written.
create or replace function public.import_recount(p_batch uuid, p_applied boolean)
returns void
language sql
volatile
security definer
set search_path = ''
as $$
  update public.import_batches t set
    count_new = c.n_new, count_updated = c.n_upd, count_unchanged = c.n_unc, count_conflict = c.n_con, count_error = c.n_err
  from (
    select
      count(*) filter (where case when p_applied then x.applied_at is not null and x.created else x.result = 'new' end) as n_new,
      count(*) filter (where case when p_applied then x.applied_at is not null and not x.created else x.result = 'updated' end) as n_upd,
      count(*) filter (where x.result = 'unchanged') as n_unc,
      count(*) filter (where x.result = 'conflict') as n_con,
      count(*) filter (where x.result = 'error') as n_err
    from public.import_rows x where x.batch_id = p_batch
  ) c
  where t.id = p_batch;
$$;
revoke all on function public.import_recount(uuid, boolean) from public, anon, authenticated;

-- The reason a candidate cannot be imported, or null when it can. Same rules as typing the referral into the app.
create or replace function public.import_candidate_error(p_candidate jsonb)
returns text
language plpgsql
stable
set search_path = ''
as $$
declare
  v_state text;
begin
  perform public.referral_clean_input(p_candidate);
  if nullif(p_candidate ->> 'status', '') is not null
     and (p_candidate ->> 'status') <> all (enum_range(null::public.referral_status)::text[]) then
    return 'The status is not one the app knows.';
  end if;
  return null;
exception when others then
  get stacked diagnostics v_state = returned_sqlstate;
  return case when v_state = '22023' then sqlerrm else 'This row could not be checked.' end;
end;
$$;
revoke all on function public.import_candidate_error(jsonb) from public, anon, authenticated;

-- Finds the existing referral a row belongs to. Name and phone decide. Returns { id, conflict }:
--   nothing found:                       { id: null, conflict: null }
--   found, dates of birth agree or one is missing: { id, conflict: null }
--   found but the known dates of birth differ, or several referrals fit equally: { id: null, conflict: <words> }
create or replace function public.import_match_referral(p_first text, p_last text, p_phone text, p_dob date)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_base text := public.dedupe_key(p_first, p_last, p_phone, null);
  v_all integer;
  v_fit integer;
  v_pick uuid;
begin
  -- Every referral with this name and phone (its key may carry a date of birth), and how many are compatible.
  select count(*)::integer,
         count(*) filter (where p_dob is null or r.dob is null or r.dob = p_dob)::integer,
         (array_agg(r.id order by (r.dob = p_dob) desc nulls last, r.received_at, r.created_at)
            filter (where p_dob is null or r.dob is null or r.dob = p_dob))[1]
  into v_all, v_fit, v_pick
  from public.referrals r
  where split_part(r.dedupe_key, '|', 1) = split_part(v_base, '|', 1)
    and (r.dedupe_key = v_base or r.dedupe_key like public.like_escape(v_base) || '|%');

  if v_all = 0 then
    return jsonb_build_object('id', null, 'conflict', null);
  end if;
  if v_fit = 0 then
    return jsonb_build_object('id', null, 'conflict',
      'Same name and phone as an existing referral, but a different date of birth. Check before committing.');
  end if;
  if p_dob is null and v_fit > 1 then
    return jsonb_build_object('id', null, 'conflict',
      'More than one existing referral has this name and phone. Check before committing.');
  end if;
  return jsonb_build_object('id', v_pick, 'conflict', null);
end;
$$;
revoke all on function public.import_match_referral(text, text, text, date) from public, anon, authenticated;

-- Merges a row into an existing referral. Fills blanks, keeps the earliest received date and the furthest step, closes an
-- open referral that the file says is closed, and never changes or reopens a closed one.
create or replace function public.import_merge_referral(
  p_id uuid, p_clean jsonb, p_status public.referral_status, p_step integer, p_closed_at timestamptz)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  r public.referrals;
  v_received timestamptz := (p_clean ->> 'receivedAt')::timestamptz;
  v_target public.closed_reason := case p_status
    when 'booked' then 'booked'::public.closed_reason
    when 'do_not_contact' then 'do_not_contact'::public.closed_reason
    when 'declined' then 'declined'::public.closed_reason
    when 'unsuccessful' then 'unsuccessful'::public.closed_reason
    else null end;
  v_status public.referral_status;
  v_closed public.closed_reason;
  v_closed_at timestamptz;
  v_booked_at timestamptz;
  v_step integer;
  v_new_received timestamptz;
begin
  select * into r from public.referrals where id = p_id for update;
  v_status := r.status;
  v_closed := r.closed_reason;
  v_closed_at := r.closed_at;
  v_booked_at := r.booked_at;

  if r.closed_reason is null and not public.status_is_closed(r.status) and v_target is not null then
    v_status := p_status;
    v_closed := v_target;
    v_closed_at := coalesce(p_closed_at, now());
    if p_status = 'booked' then
      v_booked_at := coalesce(r.booked_at, p_closed_at, now());
    end if;
  end if;

  v_step := greatest(r.current_step, coalesce(p_step, 0));
  v_new_received := least(r.received_at, v_received);

  update public.referrals set
    received_at = v_new_received,
    phone = coalesce(r.phone, nullif(p_clean ->> 'phone', '')),
    contact_person = coalesce(r.contact_person, p_clean ->> 'contactPerson'),
    email = coalesce(r.email, p_clean ->> 'email'),
    address = coalesce(r.address, p_clean ->> 'address'),
    preferred_clinic_id = coalesce(r.preferred_clinic_id, public.try_uuid(p_clean ->> 'preferredClinicId')),
    preferred_orthodontist_id = coalesce(r.preferred_orthodontist_id, public.try_uuid(p_clean ->> 'preferredOrthodontistId')),
    referrer_id = coalesce(r.referrer_id, p_clean ->> 'referrerId'),
    referrer_text = case
      when r.referrer_id is null and (p_clean ->> 'referrerId') is null
      then coalesce(nullif(r.referrer_text, 'null'::jsonb), nullif(p_clean -> 'referrerText', 'null'::jsonb))
      else r.referrer_text end,
    comments = coalesce(r.comments, p_clean ->> 'comments'),
    flag_existing_patient = r.flag_existing_patient or coalesce((p_clean ->> 'existingPatient')::boolean, false),
    flag_sibling = r.flag_sibling or coalesce((p_clean ->> 'sibling')::boolean, false),
    flag_hcf = r.flag_hcf or coalesce((p_clean ->> 'hcf')::boolean, false),
    flag_language_support = r.flag_language_support or coalesce((p_clean ->> 'languageSupport')::boolean, false),
    flag_female_ortho_requested = r.flag_female_ortho_requested or coalesce((p_clean ->> 'femaleOrthoRequested')::boolean, false),
    status = v_status,
    closed_reason = v_closed,
    closed_at = v_closed_at,
    booked_at = v_booked_at,
    current_step = v_step,
    next_action_at = public.next_action_for(v_status, v_closed, v_step, v_new_received)
  where id = p_id;
end;
$$;
revoke all on function public.import_merge_referral(uuid, jsonb, public.referral_status, integer, timestamptz) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- api.import_stage_begin: start a preview. Also tidies previews nobody finished (a day old, never committed).
-- ---------------------------------------------------------------------------
create or replace function api.import_stage_begin(p_file_name text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_name text := btrim(coalesce(p_file_name, ''));
  b public.import_batches;
begin
  perform public.require_permission('import.run');
  if v_name = '' or char_length(v_name) > 200 then
    raise exception 'The file name is missing or too long.' using errcode = '22023';
  end if;

  delete from public.import_batches
  where status = 'staged' and commit_started_at is null and created_at < now() - interval '1 day';

  insert into public.import_batches (file_name, created_by) values (v_name, public.current_staff_id())
  returning * into b;
  return public.import_batch_json(b);
end;
$$;
revoke all on function api.import_stage_begin(text) from public, anon;
grant execute on function api.import_stage_begin(text) to authenticated;

-- ---------------------------------------------------------------------------
-- api.import_stage_rows: store and classify up to 500 rows. Safe to repeat (a row already stored is left alone).
-- Row: { sheet, rowNumber, rowHash, dedupeKey, candidate, message, currentStep, contacts, closedAt }
-- ---------------------------------------------------------------------------
create or replace function api.import_stage_rows(p_batch uuid, p_rows jsonb)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_status public.import_batch_status;
  v_row jsonb;
  v_cand jsonb;
  v_sheet text;
  v_num integer;
  v_hash text;
  v_key text;
  v_result public.import_result;
  v_message text;
  v_ref uuid;
  v_err text;
  v_dob date;
  v_match jsonb;
  v_contacts jsonb;
  v_stored integer := 0;
  v_added integer;
begin
  perform public.require_permission('import.run');
  if p_rows is null or jsonb_typeof(p_rows) <> 'array' then
    raise exception 'Send the rows as a list.' using errcode = '22023';
  end if;
  if jsonb_array_length(p_rows) > 500 then
    raise exception 'Send at most 500 rows at a time.' using errcode = '22023';
  end if;

  select b.status into v_status from public.import_batches b where b.id = p_batch for update;
  if not found then
    raise exception 'That import could not be found.' using errcode = 'P0002';
  end if;
  if v_status <> 'staged' then
    raise exception 'Rows can only be added to an import that has not been committed.' using errcode = '55000';
  end if;

  for v_row in select e.value from jsonb_array_elements(p_rows) as e(value) loop
    v_sheet := btrim(coalesce(v_row ->> 'sheet', ''));
    v_num := case when (v_row ->> 'rowNumber') ~ '^[0-9]{1,9}$' then (v_row ->> 'rowNumber')::integer end;
    v_hash := btrim(coalesce(v_row ->> 'rowHash', ''));
    if v_sheet = '' or char_length(v_sheet) > 100 or v_num is null or v_num < 1 or v_hash = '' or char_length(v_hash) > 200 then
      raise exception 'A row in this import is missing its sheet, row number or row hash.' using errcode = '22023';
    end if;

    v_cand := v_row -> 'candidate';
    v_contacts := case when jsonb_typeof(v_row -> 'contacts') = 'array' then v_row -> 'contacts' end;
    v_message := nullif(btrim(coalesce(v_row ->> 'message', '')), '');
    v_ref := null;
    v_key := v_sheet || '|' || v_num;

    if v_cand is null or jsonb_typeof(v_cand) <> 'object' then
      v_cand := null;
      v_result := 'error';
      v_message := coalesce(v_message, 'This row could not be read.');
    elsif v_contacts is not null and jsonb_array_length(v_contacts) > 100 then
      v_result := 'error';
      v_message := 'This row has too many contact attempts.';
    else
      v_err := public.import_candidate_error(v_cand);
      if v_err is not null then
        v_result := 'error';
        v_message := v_err;
      else
        v_dob := public.try_date(nullif(btrim(v_cand ->> 'dob'), ''));
        v_key := public.dedupe_key(v_cand ->> 'patientFirstName', v_cand ->> 'patientLastName', v_cand ->> 'phone', null);

        if exists (
          select 1 from public.import_rows x join public.import_batches xb on xb.id = x.batch_id
          where x.row_hash = v_hash and x.applied_at is not null and xb.status = 'committed'
        ) then
          v_result := 'unchanged';
        else
          v_match := public.import_match_referral(v_cand ->> 'patientFirstName', v_cand ->> 'patientLastName', v_cand ->> 'phone', v_dob);
          if (v_match ->> 'conflict') is not null then
            v_result := 'conflict';
            v_message := v_match ->> 'conflict';
          elsif (v_match ->> 'id') is not null then
            v_result := 'updated';
            v_ref := (v_match ->> 'id')::uuid;
          elsif exists (
            select 1 from public.import_rows x
            where x.batch_id = p_batch and x.dedupe_key = v_key and x.result in ('new', 'updated')
          ) then
            v_result := 'updated';
            v_message := 'Copied into a later month in this file. Will merge with the earlier row.';
          else
            v_result := 'new';
          end if;
        end if;
      end if;
    end if;

    insert into public.import_rows (batch_id, sheet, row_number, row_hash, dedupe_key, result, message, referral_id, candidate,
                                    current_step, contacts, closed_at)
    values (p_batch, v_sheet, v_num, v_hash, v_key, v_result, v_message, v_ref, v_cand,
            case when (v_row ->> 'currentStep') ~ '^[0-4]$' then (v_row ->> 'currentStep')::smallint end,
            v_contacts, public.try_timestamptz(nullif(v_row ->> 'closedAt', '')))
    on conflict (batch_id, sheet, row_number) do nothing;
    get diagnostics v_added = row_count;
    v_stored := v_stored + v_added;
  end loop;

  return jsonb_build_object('received', jsonb_array_length(p_rows), 'stored', v_stored);
end;
$$;
revoke all on function api.import_stage_rows(uuid, jsonb) from public, anon;
grant execute on function api.import_stage_rows(uuid, jsonb) to authenticated;

-- ---------------------------------------------------------------------------
-- api.import_stage_finish: count the preview and record it. Returns the batch.
-- ---------------------------------------------------------------------------
create or replace function api.import_stage_finish(p_batch uuid)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  b public.import_batches;
  v_rows integer;
begin
  perform public.require_permission('import.run');
  select * into b from public.import_batches x where x.id = p_batch for update;
  if not found then
    raise exception 'That import could not be found.' using errcode = 'P0002';
  end if;
  if b.status <> 'staged' then
    raise exception 'This import has already been committed.' using errcode = '55000';
  end if;

  perform public.import_recount(p_batch, false);
  select * into b from public.import_batches x where x.id = p_batch;
  v_rows := b.count_new + b.count_unchanged + b.count_updated + b.count_conflict + b.count_error;

  perform public.write_audit('import_staged', 'import_batch', p_batch::text,
    'Import staged: ' || b.file_name || ', ' || v_rows || ' rows');
  return public.import_batch_json(b);
end;
$$;
revoke all on function api.import_stage_finish(uuid) from public, anon;
grant execute on function api.import_stage_finish(uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- api.import_batches_list: committed, rolled back and part applied imports, newest first. Plain previews are left out.
-- ---------------------------------------------------------------------------
create or replace function api.import_batches_list()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public.require_permission('import.run');
  return coalesce((
    select jsonb_agg(public.import_batch_json(b) order by b.created_at desc)
    from public.import_batches b
    where b.id in (
      select x.id from public.import_batches x
      where x.status <> 'staged' or x.commit_started_at is not null
      order by x.created_at desc
      limit 100)
  ), '[]'::jsonb);
end;
$$;
revoke all on function api.import_batches_list() from public, anon;
grant execute on function api.import_batches_list() to authenticated;

-- ---------------------------------------------------------------------------
-- api.import_rows_page: the rows of one batch, filtered, sorted and paged on the server.
-- Query: { batchId, result, search, needsReview, sort, desc, offset, limit }
-- Sort fields: sheet | rowNumber | result | reason | patient. File order by default.
-- ---------------------------------------------------------------------------
create or replace function api.import_rows_page(p_query jsonb)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_batch uuid := public.try_uuid(p_query ->> 'batchId');
  v_result text := nullif(p_query ->> 'result', '');
  v_search text := nullif(btrim(p_query ->> 'search'), '');
  v_review boolean := (p_query ->> 'needsReview')::boolean;
  v_sort text := nullif(p_query ->> 'sort', '');
  v_dir text := case when coalesce((p_query ->> 'desc')::boolean, false) then 'desc' else 'asc' end;
  v_limit integer := public.clamp_limit(nullif(p_query ->> 'limit', '')::integer);
  v_offset integer := greatest(0, coalesce(nullif(p_query ->> 'offset', '')::integer, 0));
  v_order text;
  v_pattern text;
  v_out jsonb;
begin
  perform public.require_permission('import.run');
  if v_batch is null then
    raise exception 'That import could not be found.' using errcode = 'P0002';
  end if;
  if v_result is not null and v_result <> all (enum_range(null::public.import_result)::text[]) then
    raise exception 'Unknown result.' using errcode = '22023';
  end if;

  -- Fixed list. The fragment is chosen here and never built from client text.
  v_order := case coalesce(v_sort, 'file')
    when 'file' then 'x.seq'
    when 'sheet' then 'x.sheet'
    when 'rowNumber' then 'x.row_number'
    when 'result' then 'x.result::text'
    when 'reason' then 'x.message'
    when 'patient' then 'lower(coalesce(x.candidate ->> ''patientLastName'', '''') || '' '' || coalesce(x.candidate ->> ''patientFirstName'', ''''))'
    else null end;
  if v_order is null then
    raise exception 'Unknown sort field.' using errcode = '22023';
  end if;
  v_pattern := case when v_search is null then null else '%' || public.like_escape(v_search) || '%' end;

  execute format($q$
    select jsonb_build_object(
      'items', coalesce(jsonb_agg(z.item order by z.rn), '[]'::jsonb),
      'total', coalesce(max(z.total), 0),
      'offset', $5,
      'limit', $6)
    from (
      select q.rn, q.total,
        jsonb_build_object(
          'id', q.id, 'batchId', q.batch_id, 'sheet', q.sheet, 'rowNumber', q.row_number, 'rowHash', q.row_hash,
          'dedupeKey', q.dedupe_key, 'result', q.result, 'message', q.message, 'referralId', q.referral_id,
          'candidate', q.candidate)
        || case when q.current_step is not null then jsonb_build_object('currentStep', q.current_step) else '{}'::jsonb end as item
      from (
        select x.*, count(*) over () as total, row_number() over (order by %s %s nulls last, x.seq) as rn
        from public.import_rows x
        where x.batch_id = $1
          and ($2::text is null or x.result::text = $2)
          and ($3::boolean is null or ((x.result <> 'error' and x.message is not null) = $3))
          and ($4::text is null or x.sheet ilike $4 or x.row_number::text ilike $4 or x.message ilike $4
               or (coalesce(x.candidate ->> 'patientFirstName', '') || ' ' || coalesce(x.candidate ->> 'patientLastName', '')) ilike $4)
      ) q
      where q.rn > $5 and q.rn <= $5 + $6
    ) z
  $q$, v_order, v_dir)
  into v_out
  using v_batch, v_result, v_review, v_pattern, v_offset, v_limit;

  return v_out;
end;
$$;
revoke all on function api.import_rows_page(jsonb) from public, anon;
grant execute on function api.import_rows_page(jsonb) to authenticated;

-- ---------------------------------------------------------------------------
-- api.import_commit_chunk: write up to p_limit more rows (100 by default, 300 at most). Call until done is true.
-- Repeating it after a failure carries on where it stopped.
-- ---------------------------------------------------------------------------
create or replace function api.import_commit_chunk(p_batch uuid, p_limit integer default 100)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  b public.import_batches;
  r public.import_rows;
  v_limit integer := greatest(1, least(coalesce(p_limit, 100), 300));
  v_clean jsonb;
  v_match jsonb;
  v_status public.referral_status;
  v_closed public.closed_reason;
  v_step integer;
  v_id uuid;
  v_created boolean;
  v_state text;
  v_applied integer := 0;
  v_remaining integer;
begin
  perform public.require_permission('import.run');
  -- One commit at a time across the whole database, so two imports cannot create the same patient twice.
  perform pg_advisory_xact_lock(hashtext('import_commit'));

  select * into b from public.import_batches x where x.id = p_batch for update;
  if not found then
    raise exception 'That import could not be found.' using errcode = 'P0002';
  end if;
  if b.status = 'rolled_back' then
    raise exception 'This import was rolled back. Stage it again to commit.' using errcode = '55000';
  end if;
  if b.status = 'committed' then
    return jsonb_build_object('done', true, 'applied', 0, 'remaining', 0, 'batch', public.import_batch_json(b));
  end if;
  if b.commit_started_at is null then
    update public.import_batches set commit_started_at = now() where id = p_batch;
  end if;

  for r in
    select * from public.import_rows x
    where x.batch_id = p_batch and x.applied_at is null and x.result in ('new', 'updated')
    order by x.seq
    limit v_limit
  loop
    begin
      v_clean := public.referral_clean_input(r.candidate);
      v_match := public.import_match_referral(
        v_clean ->> 'patientFirstName', v_clean ->> 'patientLastName', v_clean ->> 'phone', (v_clean ->> 'dob')::date);

      if (v_match ->> 'conflict') is not null then
        -- Appeared after the preview (another import or an edit). Leave it for a person.
        update public.import_rows set result = 'conflict', message = v_match ->> 'conflict' where id = r.id;
      else
        v_status := coalesce(nullif(r.candidate ->> 'status', ''), 'new')::public.referral_status;
        v_closed := case v_status
          when 'booked' then 'booked'::public.closed_reason
          when 'do_not_contact' then 'do_not_contact'::public.closed_reason
          when 'declined' then 'declined'::public.closed_reason
          when 'unsuccessful' then 'unsuccessful'::public.closed_reason
          else null end;
        v_step := coalesce(r.current_step, 4);

        if (v_match ->> 'id') is not null then
          v_id := (v_match ->> 'id')::uuid;
          perform public.import_merge_referral(v_id, v_clean, v_status, v_step, r.closed_at);
          v_created := false;
        else
          v_id := (public.insert_referral(
            v_clean, v_status, v_step, null,
            case when v_status = 'booked' then coalesce(r.closed_at, now()) end, v_closed, null)).id;
          if v_closed is not null and r.closed_at is not null then
            update public.referrals set closed_at = r.closed_at where id = v_id;
          end if;
          v_created := true;
        end if;

        -- Contact attempts go in directly: no text, no notice and no auto close. Ones already there are skipped.
        insert into public.contact_attempts (referral_id, step, channel, outcome, staff_id, at, notes)
        select distinct on (c.step, c.outcome, c.at, s.id)
          v_id, c.step, c.channel::public.contact_channel, c.outcome::public.contact_outcome, s.id, c.at, nullif(btrim(c.notes), '')
        from jsonb_to_recordset(coalesce(r.contacts, '[]'::jsonb))
             as c(step integer, channel text, outcome text, at timestamptz, "staffId" text, notes text)
        left join public.staff s on s.id = public.try_uuid(c."staffId")
        where not exists (
          select 1 from public.contact_attempts x
          where x.referral_id = v_id and x.step = c.step and x.outcome::text = c.outcome and x.at = c.at
            and x.staff_id is not distinct from s.id
        );

        update public.import_rows set referral_id = v_id, applied_at = now(), created = v_created where id = r.id;
        v_applied := v_applied + 1;
      end if;
    exception when others then
      get stacked diagnostics v_state = returned_sqlstate;
      update public.import_rows
      set result = 'error',
          message = case when v_state = '22023' then sqlerrm else 'This row could not be saved.' end
      where id = r.id;
    end;
  end loop;

  select count(*)::integer into v_remaining from public.import_rows x
  where x.batch_id = p_batch and x.applied_at is null and x.result in ('new', 'updated');

  if v_remaining = 0 then
    perform public.import_recount(p_batch, true);
    update public.import_batches set status = 'committed', committed_at = now() where id = p_batch returning * into b;
    perform public.write_audit('import_committed', 'import_batch', p_batch::text,
      'Import committed: ' || b.file_name || ', ' || b.count_new || ' new, ' || b.count_updated || ' updated');
  else
    select * into b from public.import_batches x where x.id = p_batch;
  end if;

  return jsonb_build_object('done', v_remaining = 0, 'applied', v_applied, 'remaining', v_remaining, 'batch', public.import_batch_json(b));
end;
$$;
revoke all on function api.import_commit_chunk(uuid, integer) from public, anon;
grant execute on function api.import_commit_chunk(uuid, integer) to authenticated;

-- ---------------------------------------------------------------------------
-- api.import_rollback_chunk: remove referrals this batch created, p_limit at a time (200 by default, 500 at most).
-- A referral is only removed if nothing has touched it since the import finished writing, and it has no files or texts.
-- Others are kept and counted. Merged changes are not undone. Call until done is true.
-- ---------------------------------------------------------------------------
create or replace function api.import_rollback_chunk(p_batch uuid, p_limit integer default 200)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  b public.import_batches;
  v_limit integer := greatest(1, least(coalesce(p_limit, 200), 500));
  v_last timestamptz;
  v_rows uuid[];
  v_ids uuid[];
  v_remaining integer;
  v_deleted integer;
  v_kept integer;
begin
  perform public.require_permission('import.run');
  perform pg_advisory_xact_lock(hashtext('import_commit'));

  select * into b from public.import_batches x where x.id = p_batch for update;
  if not found then
    raise exception 'That import could not be found.' using errcode = 'P0002';
  end if;
  if not (b.status = 'committed' or (b.status = 'staged' and b.commit_started_at is not null)) then
    raise exception 'Only an import that was committed can be rolled back.' using errcode = '55000';
  end if;

  select max(x.applied_at) into v_last from public.import_rows x where x.batch_id = p_batch;

  -- The next group of rows this batch created that rollback has not looked at yet.
  select coalesce(array_agg(g.id order by g.seq), '{}') into v_rows
  from (
    select x.id, x.seq from public.import_rows x
    where x.batch_id = p_batch and x.created and x.rolled_back_at is null
    order by x.seq
    limit v_limit
  ) g;

  -- Untouched referrals go. Touched ones stay, and their row says so.
  select coalesce(array_agg(r.id), '{}') into v_ids
  from public.import_rows x join public.referrals r on r.id = x.referral_id
  where x.id = any (v_rows)
    and r.updated_at <= v_last
    and not exists (select 1 from public.attachments a where a.referral_id = r.id)
    and not exists (select 1 from public.sms_messages m where m.referral_id = r.id);

  update public.import_rows
  set message = 'Kept when the import was rolled back: it has been worked on since.'
  where id = any (v_rows) and referral_id is not null and referral_id <> all (v_ids);

  delete from public.referrals where id = any (v_ids);

  update public.import_rows set rolled_back_at = now() where id = any (v_rows);

  select count(*)::integer into v_remaining from public.import_rows x
  where x.batch_id = p_batch and x.created and x.rolled_back_at is null;

  if v_remaining = 0 then
    update public.import_batches set status = 'rolled_back', rolled_back_at = now() where id = p_batch returning * into b;
    select count(*)::integer into v_deleted from public.import_rows x
      where x.batch_id = p_batch and x.created and x.referral_id is null;
    select count(*)::integer into v_kept from public.import_rows x
      where x.batch_id = p_batch and x.created and x.referral_id is not null;
    perform public.write_audit('import_rolled_back', 'import_batch', p_batch::text,
      'Import rolled back: ' || b.file_name || ', ' || v_deleted || ' referrals removed, ' || v_kept || ' kept');
  else
    select * into b from public.import_batches x where x.id = p_batch;
  end if;

  return jsonb_build_object('done', v_remaining = 0, 'remaining', v_remaining, 'batch', public.import_batch_json(b));
end;
$$;
revoke all on function api.import_rollback_chunk(uuid, integer) from public, anon;
grant execute on function api.import_rollback_chunk(uuid, integer) to authenticated;
