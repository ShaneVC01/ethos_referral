-- 0033_coax_trail.sql
-- Tables for the Coax integration: the locations each clinic sends from, the enquiries Coax opens for our texts, and the
-- append only order trail of every send and poll. Nothing here is readable by the browser: every table has RLS on and all
-- rights revoked from anon and authenticated. Staff reach these through the api functions in 0034, and Edge Functions
-- through the internal functions in 0034.
--
-- Coax ids are UUID strings. They are stored as text, the same as sms_messages.coax_id, and checked by the Edge Functions.

-- ---------------------------------------------------------------------------
-- Coax business locations. Synced daily from GET /api/v2/business/locations. A suggestion is only a hint: a person confirms
-- the clinic (clinic_id), and nothing is sent from a location that is not confirmed.
-- ---------------------------------------------------------------------------
create table coax_locations (
  coax_location_id text primary key,
  name text not null,
  address text,
  phone text,                                -- Coax field "number" (E.164)
  raw jsonb not null default '{}'::jsonb,
  suggested_clinic_id uuid references clinics (id) on delete set null,
  clinic_id uuid references clinics (id) on delete set null,   -- confirmed by a person
  confirmed_by uuid,                         -- plain column, like audit_log.actor_id
  confirmed_at timestamptz,
  last_seen_at timestamptz not null default now(),
  active boolean not null default true,      -- false once Coax stops listing it
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create unique index coax_locations_one_per_clinic on coax_locations (clinic_id) where clinic_id is not null;
create trigger coax_locations_updated_at before update on coax_locations for each row execute function set_updated_at();

-- ---------------------------------------------------------------------------
-- Texts: the Coax enquiry, the location used and how that location was chosen. A text sent from a fallback location says so.
-- ---------------------------------------------------------------------------
alter table sms_messages
  add column if not exists coax_enquiry_id text,
  add column if not exists coax_location_id text references coax_locations (coax_location_id) on delete set null,
  add column if not exists location_source text check (location_source in ('clinic', 'fallback')),
  add column if not exists channel text not null default 'sms' check (channel = 'sms');
create index if not exists sms_messages_enquiry on sms_messages (coax_enquiry_id);

-- ---------------------------------------------------------------------------
-- Enquiries Coax opened for our texts. Only these are polled. Closing an enquiry never changes a referral.
-- referral_id is set null on delete (a deleted referral keeps its enquiry row). No rows here are ever written by the browser.
-- ---------------------------------------------------------------------------
create table coax_enquiries (
  coax_enquiry_id text primary key,
  referral_id uuid references referrals (id) on delete set null,
  coax_location_id text references coax_locations (coax_location_id) on delete set null,
  status text,                               -- the raw Coax status, stored as received
  closed_at timestamptz,                     -- set only when the raw status is "closed" (case ignored)
  last_message_id text,
  last_message_hash text,
  last_polled_at timestamptz,
  last_changed_at timestamptz,
  poll_failures integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index coax_enquiries_referral on coax_enquiries (referral_id);
create index coax_enquiries_open_poll on coax_enquiries (last_polled_at nulls first) where closed_at is null;
create trigger coax_enquiries_updated_at before update on coax_enquiries for each row execute function set_updated_at();

-- ---------------------------------------------------------------------------
-- The order trail. Append only, like audit_log. There is deliberately NO foreign key to sms_messages: 0031 deletes texts when
-- a referral is deleted, and a cascade or set null would be an update the trigger refuses. Detail is redacted: no key, no
-- phone digits, no patient names.
-- ---------------------------------------------------------------------------
create table sms_message_events (
  id uuid primary key default gen_random_uuid(),
  sms_message_id uuid,
  coax_enquiry_id text,
  at timestamptz not null default now(),
  event text not null check (event in (
    'queued', 'claimed', 'location_resolved', 'request_sent', 'response_received', 'send_failed', 'send_unknown',
    'poll_snapshot', 'reply_detected', 'enquiry_closed')),
  http_status integer,
  coax_message_id text,
  detail jsonb not null default '{}'::jsonb
);
create index sms_message_events_message on sms_message_events (sms_message_id, at);
create index sms_message_events_enquiry on sms_message_events (coax_enquiry_id, at);

create or replace function sms_message_events_immutable()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  raise exception 'The text order trail cannot be changed.' using errcode = '42501';
end;
$$;
revoke all on function public.sms_message_events_immutable() from public, anon, authenticated;

create trigger sms_message_events_no_change
  before update or delete on sms_message_events
  for each row execute function sms_message_events_immutable();
create trigger sms_message_events_no_truncate
  before truncate on sms_message_events
  for each statement execute function sms_message_events_immutable();

-- ---------------------------------------------------------------------------
-- Row Level Security on every new table, with no grants at all for the browser roles (0003 only covered tables that existed).
-- ---------------------------------------------------------------------------
alter table coax_locations enable row level security;
alter table coax_enquiries enable row level security;
alter table sms_message_events enable row level security;
revoke all on coax_locations, coax_enquiries, sms_message_events from anon, authenticated;
