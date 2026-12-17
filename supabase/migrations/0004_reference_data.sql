-- 0004_reference_data.sql
-- Non personal reference data the app needs from day one. Idempotent (safe to re-run).
-- This is a migration, not seed.sql, because seed.sql only runs on local resets and never on the live project.
-- Depends on 0001 to 0003.
--
-- NOT here: patient or referrer data. The 2026 tracker is loaded through the app's import screen so it gets
-- the dedupe, alias and audit rules.
--
-- Keep the permission keys in step with Permission in src/domain/permissions.ts.

-- ---------------------------------------------------------------------------
-- Roles
-- ---------------------------------------------------------------------------
insert into roles (key, label, description, is_system, sort) values
  ('admin',   'Administrator', 'Manages users, roles and security settings, plus everything a manager can do.', true, 1),
  ('manager', 'Manager',       'Runs the team: lookups, templates, cadence, settings and imports, plus everything an agent can do.', true, 2),
  ('agent',   'Agent',         'Works referrals: contacts, texts, notices, referrers and practices.', true, 3)
on conflict (key) do nothing;

-- ---------------------------------------------------------------------------
-- Permission catalogue
-- ---------------------------------------------------------------------------
insert into permissions (key, label, category, description) values
  ('dashboard.view',      'View the dashboard',                     'Reporting',  'KPI totals, funnel and workload'),
  ('referral.view',       'View referrals',                         'Referrals',  'Referral list, record, timeline, texts and attachments'),
  ('referral.create',     'Create referrals',                       'Referrals',  'New referral and booked at reception'),
  ('referral.edit',       'Edit referrals',                         'Referrals',  'Patient details, status, flags, urgent and age group'),
  ('referral.batch',      'Run batch actions',                      'Referrals',  'Bulk send, log, assign, to call us and close'),
  ('contact.log',         'Log contact attempts',                   'Referrals',  'Record calls and texts against the cadence'),
  ('sms.send',            'Send text messages',                     'Messages',   'Send and resend texts through Coax'),
  ('sms.review',          'Review texts',                           'Messages',   'Inbox: resolve failed sends, link replies'),
  ('notice.manage',       'Manage referrer notices',                'Messages',   'Create, mark sent or dismiss notices to referrers'),
  ('attachment.manage',   'Manage attachments',                     'Referrals',  'Upload and remove files on a referral'),
  ('referrer.view',       'View referrers and practices',           'Referrers',  'Referrer list, history and practices'),
  ('referrer.create',     'Add referrers',                          'Referrers',  null),
  ('referrer.edit',       'Edit referrers',                         'Referrers',  'Contact details, practice, clinics, type and segment'),
  ('referrer.deactivate', 'Deactivate referrers',                   'Referrers',  null),
  ('practice.edit',       'Add and edit practices',                 'Referrers',  null),
  ('audit.view',          'View the audit log',                     'Reporting',  'Who did what and when, in plain language'),
  ('lookups.view',        'View reference data',                    'Settings',   'Clinics, orthodontists, roster, staff, templates, cadence and settings (read only)'),
  ('lookups.edit',        'Edit clinics and orthodontists',         'Settings',   'Names, codes, aliases and the weekly roster'),
  ('templates.edit',      'Edit message templates',                 'Settings',   'Text message and referrer email wording'),
  ('cadence.edit',        'Edit the cadence',                       'Settings',   'Follow up timing and close rules'),
  ('settings.edit',       'Edit settings',                          'Settings',   'Idle lock, queue cut over and similar'),
  ('import.run',          'Run imports',                            'Settings',   'Stage, commit and roll back imports'),
  ('staff.edit',          'Edit staff records',                     'Settings',   'Names, initials and active flag for staff, including people who do not sign in'),
  ('users.manage',        'Manage users',                           'Security',   'Change roles, deactivate and reactivate users, link a user to a staff record'),
  ('roles.manage',        'Manage roles and permissions',           'Security',   'Change which permissions each role holds')
on conflict (key) do nothing;

-- ---------------------------------------------------------------------------
-- Role grants. Source of truth for the starting point: the capability matrix in PRODUCT.md.
-- Agent: the working set. Manager: agent plus the team and settings rights. Admin: every permission.
-- ---------------------------------------------------------------------------
insert into role_permissions (role_key, permission_key)
select 'agent', k from unnest(array[
  'referral.view', 'referral.create', 'referral.edit', 'referral.batch', 'contact.log',
  'sms.send', 'sms.review', 'notice.manage', 'attachment.manage',
  'referrer.view', 'referrer.create', 'referrer.edit', 'practice.edit',
  'audit.view', 'lookups.view'
]) as k
on conflict do nothing;

insert into role_permissions (role_key, permission_key)
select 'manager', k from unnest(array[
  'referral.view', 'referral.create', 'referral.edit', 'referral.batch', 'contact.log',
  'sms.send', 'sms.review', 'notice.manage', 'attachment.manage',
  'referrer.view', 'referrer.create', 'referrer.edit', 'practice.edit',
  'audit.view', 'lookups.view',
  'dashboard.view', 'referrer.deactivate', 'lookups.edit', 'templates.edit', 'cadence.edit',
  'settings.edit', 'import.run', 'staff.edit'
]) as k
on conflict do nothing;

insert into role_permissions (role_key, permission_key)
select 'admin', p.key from permissions p
on conflict do nothing;

-- ---------------------------------------------------------------------------
-- App settings: one row. Demo clock off. bootstrap_completed stays false until the first user registers.
-- ---------------------------------------------------------------------------
insert into app_settings (id, close_unsuccessful_after_final, notify_referrer_on_unsuccessful, idle_lock_minutes, demo_clock_enabled, allowed_email_domain)
values ('default', true, true, 15, false, 'ethosorthodontics.com.au')
on conflict (id) do nothing;

-- ---------------------------------------------------------------------------
-- SMS templates. Keys are fixed. Merge fields: {patientFirstName}, {clinicName}, {clinicPhone}, {orthoName},
-- {referrerName}. See src/domain/templates.ts.
-- ---------------------------------------------------------------------------
insert into sms_templates (key, name, step, body, description) values
  ('coax_1_standard', 'Coax #1, standard', 0, 'Hi {patientFirstName}, Ethos Orthodontics {clinicName} has received your referral. Reply to this text or call {clinicPhone} to book your appointment.', 'Standard first text'),
  ('coax_1_existing_family', 'Coax #1, existing family', 0, 'Hi {patientFirstName}, Ethos Orthodontics {clinicName} has received a referral for a family member. Reply to this text or call {clinicPhone} to book.', 'Existing family'),
  ('coax_1_transfer', 'Coax #1, transfer', 0, 'Hi {patientFirstName}, Ethos Orthodontics {clinicName} has received your referral from your dentist. Reply to this text or call {clinicPhone} to book.', 'Transfer from another practice'),
  ('coax_2', 'Coax #2', 1, 'Hi {patientFirstName}, we tried to reach you about your orthodontic referral to Ethos Orthodontics {clinicName}. Reply to this text or call {clinicPhone} to book.', 'Sent with the Day 1 call'),
  ('coax_3', 'Coax #3', 2, 'Hi {patientFirstName}, we are following up on your orthodontic referral to Ethos Orthodontics {clinicName}. We would still like to help. Reply to this text or call {clinicPhone} to book.', 'Sent with the Day 14 call'),
  ('coax_4_final', 'Coax #4, final', 3, 'Hi {patientFirstName}, this is our final message about your orthodontic referral to Ethos Orthodontics {clinicName}. If you still want an appointment, reply to this text or call {clinicPhone}.', 'Sent with the 3 month final call')
on conflict (key) do nothing;

-- Cadence: Day 0 text, Day 1 call and text, Day 14 call and text, 3 months final call and text.
insert into cadence_steps (step, label, offset_amount, offset_unit, template_key) values
  (0, 'Coax #1', 0, 'day', 'coax_1_standard'),
  (1, 'Day 1 call and Coax #2', 1, 'day', 'coax_2'),
  (2, 'Day 14 call and Coax #3', 14, 'day', 'coax_3'),
  (3, '3 month final call and Coax #4', 3, 'month', 'coax_4_final')
on conflict (step) do nothing;

-- ---------------------------------------------------------------------------
-- Tracker staff who do not sign in. The importer maps tracker initials to these rows, so historic contact
-- attempts and owners keep their person. JM and SL names are confirmed (project notes). The others show
-- their initials until a manager confirms the name in Settings. A real user is linked to one of these rows
-- by an administrator (api.user_link_staff) when it is the same person.
-- ---------------------------------------------------------------------------
insert into staff (initials, name, active) values
  ('JM', 'Jackie Mathison', true),
  ('SL', 'Susie Mundy', true),
  ('BM', 'BM', true),
  ('KT', 'KT', true),
  ('CC', 'CC', true),
  ('TM', 'TM', true)
on conflict (initials) do nothing;
