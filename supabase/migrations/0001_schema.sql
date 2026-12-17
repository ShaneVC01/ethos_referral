-- 0001_schema.sql
-- Ethos Referrals: domain tables, enums, foreign keys, indexes and updated_at triggers.
-- Mirrors src/domain/entities.ts and src/domain/enums.ts. Keep enum values identical: they are stored.
--
-- Revised before its first apply (it had never run anywhere). From the first `supabase db push` this file
-- is immutable: later changes go in new numbered files, never edits to this one.
--
-- Login, role and permission tables are in 0002. Access rules (grants, RLS) are in 0003.
-- Nothing here is readable or writable by the browser directly. See 0003 and supabase/README.md.

create extension if not exists pgcrypto;
create extension if not exists pg_trgm with schema extensions;

-- ---------------------------------------------------------------------------
-- Enums
-- ---------------------------------------------------------------------------
create type referral_source as enum (
  'ethos_online', 'email', 'phone', 'handwritten_scan', 'practice_template',
  'mediref', 'wetransfer', 'sendinc', 'kiteworks', 'patient_referral', 'other'
);

create type referral_status as enum (
  'new', 'contacting', 'to_call_us', 'booked', 'do_not_contact', 'unsuccessful', 'declined'
);

create type contact_outcome as enum (
  'lm_coax_sent', 'called_booked', 'spoke_pt_parent', 'booked_via_cc', 'coax_sent', 'emailed'
);

create type contact_channel as enum ('sms', 'call', 'email');

create type age_group as enum ('A', 'Y', 'C');

create type submission_type as enum ('new_appointment', 'referring_patient');

create type sms_status as enum ('queued', 'sent', 'delivered', 'failed', 'received');

create type sms_direction as enum ('outbound', 'inbound');

create type import_result as enum ('new', 'unchanged', 'updated', 'conflict', 'error');

create type import_batch_status as enum ('staged', 'committed', 'rolled_back');

create type referrer_notification_kind as enum (
  'thank_you', 'missing_info', 'unsuccessful_contact', 'referral_returned'
);

create type referrer_notification_status as enum ('pending', 'sent', 'dismissed');

create type closed_reason as enum ('booked', 'unsuccessful', 'declined', 'do_not_contact', 'returned');

create type offset_unit as enum ('day', 'month');

-- Audit rows are plain language summaries. They never hold old or new values or patient details.
create type audit_action as enum (
  'create', 'update', 'status_change', 'contact_logged', 'sms_sent', 'sms_failed', 'sms_received',
  'import_staged', 'import_committed', 'import_rolled_back', 'settings_updated',
  'notification_created', 'notification_sent',
  'user_registered', 'user_role_changed', 'user_status_changed', 'user_linked_staff'
);

-- ---------------------------------------------------------------------------
-- Helper: updated_at maintained by trigger
-- ---------------------------------------------------------------------------
create or replace function set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- Lookups: clinics, orthodontists, roster, staff
-- ---------------------------------------------------------------------------
create table clinics (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,                 -- canonical tracker code, e.g. UMG, TWG
  name text not null,
  phone text,                                -- shown in texts as {clinicPhone}
  opened_on date,
  active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger clinics_updated_at before update on clinics for each row execute function set_updated_at();

create table clinic_aliases (
  alias text primary key,                    -- TOOW, CLEVE ... stored as typed; matched case-insensitively
  clinic_id uuid not null references clinics (id) on delete cascade
);
create unique index clinic_aliases_lower_alias on clinic_aliases (lower(alias));
create index clinic_aliases_clinic on clinic_aliases (clinic_id);

create table orthodontists (
  id uuid primary key default gen_random_uuid(),
  short_code text not null unique,           -- AC, MAT, KSF
  full_name text not null,
  start_date date,
  active boolean not null default true,
  notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger orthodontists_updated_at before update on orthodontists for each row execute function set_updated_at();

create table ortho_aliases (
  alias text primary key,
  orthodontist_id uuid not null references orthodontists (id) on delete cascade,
  confirmed boolean not null default true    -- false for guessed aliases; the importer flags them
);
create unique index ortho_aliases_lower_alias on ortho_aliases (lower(alias));
create index ortho_aliases_orthodontist on ortho_aliases (orthodontist_id);

create table clinic_roster (
  id uuid primary key default gen_random_uuid(),
  clinic_id uuid not null references clinics (id) on delete cascade,
  weekday smallint not null check (weekday between 1 and 5),   -- 1 = Monday
  orthodontist_id uuid not null references orthodontists (id) on delete cascade,
  notes text
);
create index clinic_roster_clinic_day on clinic_roster (clinic_id, weekday);
create index clinic_roster_orthodontist on clinic_roster (orthodontist_id);

-- The people who appear on contact attempts and as owners. Includes tracker staff who never log in
-- (the importer maps tracker initials such as JM or SL to these rows). A login is linked through
-- profiles.staff_id (0002). The role lives on the profile, not here.
create table staff (
  id uuid primary key default gen_random_uuid(),
  initials text not null unique check (initials ~ '^[A-Z]{1,8}$'),   -- letters only, the importer strips anything else
  name text not null,
  active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger staff_updated_at before update on staff for each row execute function set_updated_at();

-- ---------------------------------------------------------------------------
-- Referrers and practices
-- ---------------------------------------------------------------------------
create table practices (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  address text,
  suburb text,
  state text,
  postcode text,
  phone text,
  email text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (name, postcode)                    -- importer upserts on name plus postcode
);
create trigger practices_updated_at before update on practices for each row execute function set_updated_at();

create table referrers (
  id text primary key check (id ~ '^R[0-9]+$'),   -- kept from Referrer Master, e.g. R1234
  segment text not null default '',
  type text not null default '',
  practice_id uuid references practices (id) on delete set null,
  title text,
  first_name text not null default '',
  last_name text not null default '',
  phone text,
  email text,
  address text,
  primary_clinic_id uuid references clinics (id) on delete set null,
  primary_orthodontist_id uuid references orthodontists (id) on delete set null,
  fy_referrals integer not null default 0 check (fy_referrals >= 0),
  total_referrals integer not null default 0 check (total_referrals >= 0),
  total_started integer not null default 0 check (total_started >= 0),
  last_referral_on date,
  active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index referrers_name on referrers (lower(last_name), lower(first_name));
create index referrers_practice on referrers (practice_id);
create index referrers_primary_clinic on referrers (primary_clinic_id);
create index referrers_primary_orthodontist on referrers (primary_orthodontist_id);
create trigger referrers_updated_at before update on referrers for each row execute function set_updated_at();

create table referrer_history (
  id uuid primary key default gen_random_uuid(),
  referrer_id text not null references referrers (id) on delete cascade,
  received_on date not null,
  edge_patient_ref text,                     -- Edge reference only. No names are held here
  clinic_id uuid references clinics (id) on delete set null,
  orthodontist_id uuid references orthodontists (id) on delete set null,
  booked boolean not null default false,
  notes text
);
create index referrer_history_referrer on referrer_history (referrer_id, received_on);
create index referrer_history_clinic on referrer_history (clinic_id);
create index referrer_history_orthodontist on referrer_history (orthodontist_id);

-- ---------------------------------------------------------------------------
-- Reference numbers: REF-YYYY-000123, numbered per Brisbane calendar year
-- ---------------------------------------------------------------------------
create table reference_counters (
  year integer primary key,
  last_value integer not null default 0
);

create or replace function next_reference_number()
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  y integer := extract(year from (now() at time zone 'Australia/Brisbane'))::integer;
  n integer;
begin
  insert into public.reference_counters as c (year, last_value) values (y, 1)
  on conflict (year) do update set last_value = c.last_value + 1
  returning c.last_value into n;
  return 'REF-' || y::text || '-' || lpad(n::text, 6, '0');
end;
$$;

-- ---------------------------------------------------------------------------
-- Imports (before referrals, which point at a batch)
-- ---------------------------------------------------------------------------
create table import_batches (
  id uuid primary key default gen_random_uuid(),
  file_name text not null,
  status import_batch_status not null default 'staged',
  created_at timestamptz not null default now(),
  created_by uuid references staff (id) on delete set null,
  committed_at timestamptz,
  rolled_back_at timestamptz,
  count_new integer not null default 0,
  count_unchanged integer not null default 0,
  count_updated integer not null default 0,
  count_conflict integer not null default 0,
  count_error integer not null default 0
);
create index import_batches_created on import_batches (created_at desc);
create index import_batches_created_by on import_batches (created_by);

-- ---------------------------------------------------------------------------
-- Referrals and the cadence log
-- ---------------------------------------------------------------------------
create table referrals (
  id uuid primary key default gen_random_uuid(),
  reference_number text not null unique default next_reference_number(),
  received_at timestamptz not null default now(),
  source referral_source not null,
  submission_type submission_type not null default 'new_appointment',
  patient_first_name text not null,
  patient_last_name text not null,
  dob date,
  age_group age_group,
  age_group_overridden boolean not null default false,
  phone text,                                -- digits-only AU form where possible
  contact_person text,
  email text,
  address text,
  preferred_clinic_id uuid references clinics (id) on delete set null,
  preferred_clinic_is_nearest boolean not null default false,
  preferred_orthodontist_id uuid references orthodontists (id) on delete set null,
  preferred_orthodontist_is_next_available boolean not null default false,
  referrer_id text references referrers (id) on delete set null,
  referrer_text jsonb,                       -- { name, address, phone, email } when referrer_id is null
  comments text,
  flag_urgent boolean not null default false,
  urgent_reason text,                        -- why urgent was set or cleared (staff text, no new patient detail)
  flag_existing_patient boolean not null default false,
  flag_sibling boolean not null default false,
  flag_hcf boolean not null default false,
  flag_language_support boolean not null default false,
  flag_female_ortho_requested boolean not null default false,
  edge_patient_id text,
  booked_at timestamptz,
  status referral_status not null default 'new',
  current_step smallint not null default 0 check (current_step between 0 and 4),
  next_action_at timestamptz,
  assigned_to uuid references staff (id) on delete set null,
  ref_returned_at timestamptz,
  closed_reason closed_reason,
  closed_at timestamptz,
  dedupe_key text not null,                  -- last|first|phone9|dob, see the dedupe note in supabase/README.md
  import_batch_id uuid references import_batches (id) on delete set null,
  import_sheet text,
  import_row integer,
  created_at timestamptz not null default now(),
  created_by uuid references staff (id) on delete set null,
  updated_at timestamptz not null default now(),
  constraint referrals_booked_has_edge check (status <> 'booked' or edge_patient_id is not null or booked_at is not null)
);
-- Not unique: a public submission that looks like an existing patient is kept and flagged for review.
create index referrals_dedupe_key on referrals (dedupe_key);
create index referrals_received_at on referrals (received_at desc);
create index referrals_status on referrals (status);
create index referrals_next_action_open on referrals (next_action_at) where status in ('new', 'contacting', 'to_call_us');
create index referrals_clinic on referrals (preferred_clinic_id);
create index referrals_orthodontist on referrals (preferred_orthodontist_id);
create index referrals_referrer on referrals (referrer_id);
create index referrals_assigned_to on referrals (assigned_to);
create index referrals_import_batch on referrals (import_batch_id);
create index referrals_created_by on referrals (created_by);
create trigger referrals_updated_at before update on referrals for each row execute function set_updated_at();

create table contact_attempts (
  id uuid primary key default gen_random_uuid(),
  referral_id uuid not null references referrals (id) on delete cascade,
  step smallint not null check (step between 0 and 3),
  channel contact_channel not null,
  outcome contact_outcome not null,
  staff_id uuid references staff (id) on delete set null,
  at timestamptz not null default now(),
  notes text,
  sms_message_id uuid                        -- FK added below, after sms_messages exists
);
create index contact_attempts_referral on contact_attempts (referral_id, at);
create index contact_attempts_staff_at on contact_attempts (staff_id, at);

create table sms_templates (
  key text primary key,                      -- coax_1_standard | coax_1_existing_family | coax_1_transfer | coax_2 | coax_3 | coax_4_final
  name text not null,
  step smallint check (step between 0 and 3),
  body text not null,
  description text,
  updated_at timestamptz not null default now()
);
create trigger sms_templates_updated_at before update on sms_templates for each row execute function set_updated_at();

create table sms_messages (
  id uuid primary key default gen_random_uuid(),
  referral_id uuid references referrals (id) on delete set null,   -- null until an inbound text is matched
  direction sms_direction not null,
  template_key text references sms_templates (key) on delete set null,
  body text not null,
  to_phone text,
  from_phone text,
  status sms_status not null,
  error text,
  coax_id text unique,
  in_reply_to_id uuid references sms_messages (id) on delete set null,
  needs_review boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index sms_messages_referral on sms_messages (referral_id, created_at);
create index sms_messages_review on sms_messages (needs_review) where needs_review;
create index sms_messages_status on sms_messages (status, created_at);
create index sms_messages_template on sms_messages (template_key);
create index sms_messages_reply on sms_messages (in_reply_to_id);
create trigger sms_messages_updated_at before update on sms_messages for each row execute function set_updated_at();

alter table contact_attempts
  add constraint contact_attempts_sms_fk foreign key (sms_message_id) references sms_messages (id) on delete set null;
create index contact_attempts_sms on contact_attempts (sms_message_id);

create table attachments (
  id uuid primary key default gen_random_uuid(),
  referral_id uuid not null references referrals (id) on delete cascade,
  storage_path text not null,                -- Storage object path in bucket referral-attachments: <referral_id>/<uuid>
  file_name text not null,
  size_bytes bigint not null check (size_bytes >= 0),
  mime_type text not null,
  uploaded_at timestamptz not null default now(),
  uploaded_by uuid references staff (id) on delete set null
);
create index attachments_referral on attachments (referral_id);
create index attachments_uploaded_by on attachments (uploaded_by);

create table referrer_notifications (
  id uuid primary key default gen_random_uuid(),
  referrer_id text not null references referrers (id) on delete cascade,
  referral_id uuid not null references referrals (id) on delete cascade,
  kind referrer_notification_kind not null,
  status referrer_notification_status not null default 'pending',
  created_at timestamptz not null default now(),
  created_by uuid references staff (id) on delete set null,
  sent_at timestamptz,
  sent_by uuid references staff (id) on delete set null,
  missing_items text[],                      -- missing_info notices: what the referrer needs to send
  note text,                                 -- plain language detail for the email
  email_subject text,                        -- the wording as sent, set when marked sent
  email_body text
);
create index referrer_notifications_status on referrer_notifications (status, created_at);
create index referrer_notifications_referrer on referrer_notifications (referrer_id);
create index referrer_notifications_referral on referrer_notifications (referral_id);
create index referrer_notifications_created_by on referrer_notifications (created_by);
create index referrer_notifications_sent_by on referrer_notifications (sent_by);

-- Editable email wording for each referrer notice type. Missing rows fall back to src/domain/notices.ts.
create table notice_templates (
  kind referrer_notification_kind primary key,
  name text not null,
  subject text not null,
  body text not null,
  updated_at timestamptz not null default now()
);
create trigger notice_templates_updated_at before update on notice_templates for each row execute function set_updated_at();

-- ---------------------------------------------------------------------------
-- Settings: one app_settings row (id = 'default') and four cadence step rows
-- ---------------------------------------------------------------------------
create table app_settings (
  id text primary key default 'default' check (id = 'default'),
  close_unsuccessful_after_final boolean not null default true,
  notify_referrer_on_unsuccessful boolean not null default true,
  idle_lock_minutes integer not null default 15 check (idle_lock_minutes between 1 and 120),
  clinic_timezone text not null default 'Australia/Brisbane' check (clinic_timezone = 'Australia/Brisbane'),
  demo_clock_enabled boolean not null default false,   -- production default. The mock has its own default
  queue_cutover_date date,                             -- imported work due before this day goes to the backlog
  -- Registration rule (see 0002). The first registrant, from any domain, becomes Admin and sets
  -- bootstrap_completed. After that only addresses on allowed_email_domain can register.
  allowed_email_domain text not null default 'ethosorthodontics.com.au'
    check (allowed_email_domain = lower(allowed_email_domain) and allowed_email_domain ~ '^[a-z0-9]([a-z0-9.-]*[a-z0-9])?\.[a-z]{2,}$'),
  bootstrap_completed boolean not null default false,
  updated_at timestamptz not null default now()
);
create trigger app_settings_updated_at before update on app_settings for each row execute function set_updated_at();

create table cadence_steps (
  step smallint primary key check (step between 0 and 3),
  label text not null,
  offset_amount integer not null default 0 check (offset_amount >= 0),
  offset_unit offset_unit not null default 'day',
  template_key text references sms_templates (key) on delete set null,
  updated_at timestamptz not null default now()
);
create index cadence_steps_template on cadence_steps (template_key);
create trigger cadence_steps_updated_at before update on cadence_steps for each row execute function set_updated_at();

-- ---------------------------------------------------------------------------
-- Import rows and audit
-- ---------------------------------------------------------------------------
create table import_rows (
  id uuid primary key default gen_random_uuid(),
  batch_id uuid not null references import_batches (id) on delete cascade,
  sheet text not null,
  row_number integer not null check (row_number > 0),
  row_hash text not null,
  dedupe_key text not null,
  result import_result not null,
  message text,
  referral_id uuid references referrals (id) on delete set null,
  candidate jsonb,
  current_step smallint check (current_step between 0 and 4),   -- cadence step after merge, set by the importer
  contacts jsonb                                                -- contact attempts from the source, written on commit
);
create unique index import_rows_batch_sheet_row on import_rows (batch_id, sheet, row_number);
create index import_rows_row_hash on import_rows (row_hash);
create index import_rows_referral on import_rows (referral_id);

-- Append only (0003 makes it immutable). actor_id is a plain column, not a foreign key, so deleting a
-- staff row never has to rewrite history. actor_name is kept as text for the same reason.
create table audit_log (
  id uuid primary key default gen_random_uuid(),
  at timestamptz not null default now(),
  actor_id uuid,
  actor_name text not null,
  action audit_action not null,
  entity_type text not null,
  entity_id text,
  summary text not null                      -- plain language. No patient names, no old or new values
);
create index audit_log_entity on audit_log (entity_type, entity_id);
create index audit_log_at on audit_log (at desc);
