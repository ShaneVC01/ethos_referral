---
ontology: true
type: reference
domain: ethos-referrals
summary: How the Ethos Referrals Supabase backend is laid out, secured, deployed with the CLI and tested
tags: [supabase, auth, rls, permissions, migrations, edge-functions, deployment]
status: active
related: [DEPLOY, DESIGN, PRODUCT]
relatedTo: [DEPLOY, DESIGN, PRODUCT]
---

# Supabase: Ethos Referrals

One production project holds everything: **Referral**, ref `ulyvcahdbwnojggmjimm`, region ap-southeast-2. There is
no staging project and no local Supabase stack (no Docker). Everything in this folder is deployed to that one
project with the Supabase CLI, and nothing is created by hand in the dashboard.

## Where the build is up to

| Phase | What | State |
|---|---|---|
| 1 | Schema, sign in and registration, roles and permissions, row level security, Users and roles screen | Deployed. The front end is built. The first Administrator has to register (see "Registering the first Administrator") |
| 2a | Reference data: lookups, staff, settings, cadence, text templates, referrer email wording, audit list | Deployed (migration 0006). Tested with rolled back SQL tests. The Settings screens run on it |
| 2b | Referrers, practices, Edge history and referrer notices | Deployed (migration 0007). 260 rolled back SQL checks pass. Referrer and notice screens can run on it; the import name matching waits for Phase 3 |
| 2c | Referrals (list, record, summary, export, duplicates, create, edit, status, urgent, age group, booked at reception), the contact log with the cadence rules, attachments | Deployed (migration 0008). 423 rolled back SQL checks pass in total (0009 added the permission catalogue check and the texts read). Texts are not sent yet: `public.queue_cadence_sms` is a stub until Phase 3 |
| 3a | The work queue behind Today | Deployed (migration 0010). 454 rolled back SQL checks pass at that point. The adapter's `referrals.queue` is wired and its zod schema parses the real server output. Not yet exercised in a browser |
| 3b | Texts: the messaging switch, the merge field renderer, the cadence text queue, send, resend, resolve and link | Deployed (migration 0011). 510 rolled back SQL checks pass in total. Coax is not connected, so the switch ships off and send and resend refuse (see "Texts and the messaging switch") |
| 3c | Batch actions (send Coax, log outcome, owner, to call us, close as unsuccessful, export) | Deployed (migration 0012). 572 rolled back SQL checks pass in total. A 500 referral batch runs in under 1 second |
| 3d | Moving referrals through every stage by hand while texting is off | Deployed (migration 0013) with the matching screens. 577 rolled back SQL checks pass in total |
| 3e | Role management: an Administrator chooses what each role can do | Deployed (migration 0014) with the Settings, Roles and permissions tab. 619 rolled back SQL checks pass in total (see "Role management") |
| 3f | The tracker import on the server (stage, review, commit, roll back) and referrer name matching | Deployed (migration 0015) with the adapter in `src/data/supabase/imports.ts`. 684 rolled back SQL checks pass in total. A 2,000 row file stages in about 3 seconds and commits in about 30 (slowest single call 2.6 seconds). See "Tracker import" |
| 3g | Referrer Master load from the Import screen (professionals, practices, other sources, patient referrers, history), and linking typed referrer names to referrers | Deployed (migrations 0016 to 0019) with `commitMaster` and `linkReferrers` in `src/data/supabase/imports.ts`. 745 rolled back SQL checks pass in total. Linking 3,262 referrals against 1,443 referrers takes about 1.5 seconds. See "Referrer Master and linking" |
| 3 (rest) | Coax integration, go live | Not started. Coax stays a placeholder until its documentation and integration are ready |
| 3h | Insights dashboard rebuilt on the database | Replaced in migration 0056 by a one year view: `api.dashboard_overview`. See "Dashboard" |
| 3i | Do not contact filters: the shared referral filter takes `closedFrom` and `closedTo` | Deployed (migration 0021). 773 rolled back SQL checks pass in total |
| 3j | Public referral form on Supabase, Edge functions on `internal.*`, live refresh, demo code removed | Deployed (migration 0022, four Edge functions). 796 rolled back SQL checks pass in total. The form is the route `/referral-form` in the staff app and works without a captcha until the Turnstile keys are set (see "Environment variables") |
| 3k | Registration domains are a list in Settings, Users. The public form is one page that follows the website form | Deployed (migrations 0023 and 0024). 822 rolled back SQL checks pass in total |
| 3l | Clinics and orthodontists are master data: the website branches and orthodontists are loaded under their tracker codes, and imported referrals are linked to them. Add clinic in Settings, Lookups now takes a name and code | Migrations 0025 to 0030 deployed, and the public-referral-submit Edge function is deployed. The New patient appointment request is a short form (name, mobile, email, nearest branch, message). Referring a patient has the date of the referral and required comments (0027). The weekday roster takes several orthodontists a day. A clinic has a phone number (used as {clinicPhone} in texts) and an address (0028); Clinics and orthodontists are read only lists: a row opens a dialog (Add and Edit, clinic code and address, orthodontist code and email, 0029) and the dialog and the Active tick save at once; only the weekday roster uses the Save bar. A public form referral is linked to the Referrer Master at submission when the referrer clearly matches (match_referrer, 0030: same name, narrowed by email, phone or practice; otherwise the typed details are kept and staff link or add the referrer from the Referrer panel on the referral). Aliases are no longer edited in the app (the alias tables and import fallback remain, empty). 860 rolled back SQL checks pass in total |
| 3n | Delete referral (migration 0031, deployed). `api.referral_delete` removes the whole record with its contacts, texts, attachments and notices, refuses a booked referral, needs `referral.edit` and returns the file paths so the app removes the files. Button in the outcome bar and the closed banner. 866 checks. |
| 4 | Hardening, final review | Not started |

The in memory demo is gone: the app is Supabase only and does not build without `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY`.
Every screen and every action runs on the database. Nothing has been exercised in a browser against real accounts yet.

## Layout

| Path | What it is |
|---|---|
| `migrations/0001_schema.sql` | Extensions, enums, every table, foreign keys, indexes, `updated_at` triggers, per year reference numbers |
| `migrations/0002_auth_and_permissions.sql` | `roles`, `permissions`, `role_permissions`, `profiles`, `authorize()`, the sign up trigger and Auth Hook function, the last administrator and self change guards |
| `migrations/0003_rls.sql` | The `api` and `internal` schemas, grants and revokes, row level security policies on every table, the private attachments bucket and its policies |
| `migrations/0004_reference_data.sql` | Roles, the permission catalogue, role grants, app settings, SMS templates, cadence, tracker staff initials |
| `migrations/0005_api_auth.sql` | `api.app_bootstrap`, `api.roles_list`, `api.users_list`, `api.user_set_role`, `api.user_set_status` (`user_link_staff` removed in 0038) |
| `migrations/0009_sms_list_csv_safety.sql` | `api.sms_list` (the Inbox, the header badge and the texts on a referral; empty until Phase 3 sends texts); CSV cells that start with = + - or @ are neutralised; `is_booking_request` |
| `migrations/0008_referrals_contacts.sql` | `api.referrals_list`, `referrals_summary`, `referrals_export_csv`, `referral_get`, `referral_possible_duplicates`, `referrer_referrals`, `referral_create`, `referral_create_booked`, `referral_update_details`, `referral_change_status`, `referral_set_urgent`, `referral_set_age_group`, `contacts_list`, `contacts_list_all`, `contact_log`, `attachments_list`, `attachment_add`, `attachment_remove`; the cadence helpers (`step_due_at`, `next_action_for`, `derive_age_group`, `dedupe_key`); the shared filter and sort (`referral_filter_args`, `referral_where`, `referral_order`); `apply_contact_log` and `apply_status_change` for batch actions later; a trigger that recalculates open referrals' due times when the cadence changes; search and duplicate indexes |
| `migrations/0007_referrers_practices_notices.sql` | `api.referrers_search`, `referrers_list`, `referrer_get`, `referrer_types`, `referrer_existing_ids`, `referrer_history_page`, `referrer_history_list`, `referrer_history_stats`, `referrer_create`, `referrer_update`, `practice_get`, `practices_search`, `practices_list`, `practice_create`, `practice_update`, `notices_page`, `notices_list`, `notice_create`, `notice_update`; text helpers (`normalise_name`, `digits_only`, `immutable_unaccent`); search columns on referrers and practices; `public.create_notice` for the cadence engine later |
| `migrations/0006_lookups_staff_settings.sql` | `api.lookups_get`, `lookups_update`, `staff_list`, `staff_create`, `staff_update`, `settings_get`, `settings_update`, `sms_templates_list`, `sms_template_save`, `audit_list`; the deny policy on `reference_counters`; an index for the record timeline |
| `migrations/0038_merge_staff_into_profiles.sql` | One people table. `staff` becomes `profiles` (same ids, same initials) with `auth_user_id` (null until they register), `email`, `role_key` and `status`. An administrator adds people before they register (`api.users_create`, `users_update`). Registering with that email (confirmed) attaches the login to the same profile, otherwise a new Agent profile is made. `public.staff` is now a read only view of `profiles` (id, initials, name, active) so older functions keep working. Removes `user_link_staff`, `staff_create` and `staff_update` |
| `migrations/0039_user_first_last_name_and_sms_fields.sql` | A person has a first and last name, managed separately (`profiles.first_name`, `last_name`). `name` stays as a column kept in step by a trigger, so a writer that only knows the full name is split (first word, then the rest). `api.users_create` and `users_update` take first and last name. Three more text merge fields: `{referrerTitle}`, `{referrerLastName}` and `{userFirstName}` (the person sending), in `sms_merge_values` and `render_sms_body` |
| `migrations/0040_attachments_50mb.sql` | Staff attachments may be up to 50 MB each (was 2 MB): the `referral-attachments` bucket limit and the size check in `api.attachment_add`. The public referral form keeps its own 2 MB limit in `public-referral-submit` |
| `migrations/0041_contact_timeline_actions.sql` | A contact logged for the current or a later step moves the cadence past it (a missed SMS no longer blocks the calls); an earlier step is only recorded. Cadence step labels read SMS, Day 1 call, Day 14 call, 3 month final call. `api.sms_template_create` and `api.sms_template_delete` (a template a cadence step sends cannot be deleted) |
| `migrations/0042_ortho_title_names_sms_fields.sql` | Orthodontists have a title (default Dr), first name and last name (`full_name` is kept in step by a trigger). Text merge fields `{patientLastName}`, `{orthoTitle}` and `{orthoLastName}` (`{orthoName}` stays the full name without the title) |
| `migrations/0043_sms_referral_month.sql` | Text merge field `{referralMonth}`: the month name of the day the referral was received, in clinic time |
| `migrations/0044_queue_filters.sql` | Work queue filters: search also matches the referrer's name and the patient's phone digits, and new `ageGroup`, `clinicId` and `receivedOn` filters that narrow the tabs, counts and batch selection |
| `migrations/0045_inbox_read_tracking.sql` | Inbox read tracking: `sms_messages.read_at` and `read_by`, `api.sms_mark_read` (the first reader flags a reply read for everyone), `unreadOnly` on `api.sms_list` |
| `migrations/0046_queue_all_includes_not_due.sql` | Work queue All lists each open referral once, due now plus not due yet, so its count matches Active on All referrals. The Upcoming tab (now Not due yet) loses its 14 day limit |
| `migrations/0047_queue_month_orthodontist.sql` | Work queue `receivedMonth` (Brisbane month) and `orthodontistId` filters. `receivedOn` is still accepted |
| `migrations/0048_booking_no_edge_id.sql` | Booking no longer needs an Edge patient ID. The booking date defaults to now, cannot be before the referral was received, and a different day is noted in the audit entry |
| `migrations/0049_queue_source_filter.sql` | Work queue `source` filter and `source` sort |
| `migrations/0050_queue_today_only_cadence.sql` | Due today holds only the SMS and call steps due today |
| `migrations/0051_multi_select_filters.sql` | Referral list filters (status, step, practice, orthodontist, source) accept several values |
| `migrations/0052_queue_multi_select.sql` | Work queue filters (type, practice, orthodontist, source) accept several values |
| `migrations/0053_user_delete.sql` | `api.user_delete_check` and `api.user_delete`: delete a profile and its login, refused while open referrals are assigned |
| `migrations/0054_dashboard_last_year.sql` | Dashboard period `fy` replaced by `last_year` (the previous calendar year) |
| `migrations/0055_dashboard_this_year.sql` | Dashboard period `year`: this calendar year, compared with the same days of last year |
| `migrations/0056_dashboard_year_overview.sql` | Drops `api.dashboard_metrics`. `api.dashboard_overview`: one year by month and status, the year before, and the clinic and orthodontist splits. Tests in `phase3g_dashboard.test.sql` |
| `migrations/0057_dashboard_top_referrers.sql` | `api.dashboard_overview` also returns `topReferrers`: the 15 professional referrers with the most referrals in the year, with how many are booked |
| `migrations/0058_user_delete_any_link.sql` | `api.user_delete_check` and `api.user_delete` refuse when anything links to the person: referrals owned or created, contacts logged, files uploaded, imports, notices and texts read. Deactivate instead. |
| `migrations/0059_referral_owner.sql` | `api.referrals_list` and `api.referral_get` return `ownerId` and `ownerInitials`: the assigned person, or the person who logged the latest contact (the same rule as the work queue). The list sorts by it. Test: `tests/phase4g_owner.test.sql`. |
| `migrations/0060_referral_type_owner_stages.sql` | The referrals list, summary, export and batch selection accept `ageGroups` (A, Y, C, none) and `ownerId` (assigned person, else latest contact staff). `api.referrals_summary` also returns `stages`, counts per cadence step ignoring the step filter. Test: `tests/phase4g_owner.test.sql`. |
| `migrations/0061_referral_summary_statuses.sql` | `api.referrals_summary` returns `statuses` (counts per status under the other filters, ignoring the status filter) in place of the per step `stages` from 0060. Test: `tests/phase4g_owner.test.sql`. |
| `migrations/0062_queue_replies_text_only.sql` | The work queue's Replies card counts text replies only (booking requests and other replies). Ready to book rows stay in All. Test: `tests/phase3a_queue.test.sql`. |
| `migrations/0063_owner_counts.sql` | `api.queue_page` returns `ownerCounts` and `api.referrals_summary` returns `owners`: referral counts per owner (key `none` for no owner) under the other filters, for the owner buttons. Test: `tests/phase4g_owner.test.sql`. |
| `migrations/0064_audit_changes.sql` | The audit trail says what changed: owner, preferred clinic, orthodontist and referrer changes read "changed from A to B", and a logged contact names the step and any progress or status move. Adds `public.step_label` and `public.write_owner_audit`. Test: `tests/phase4g_owner.test.sql`. |
| `migrations/0065_poll_every_30_minutes.sql` | The Coax reply poll runs every 30 minutes from 05:00 to 19:00 Brisbane (two cron jobs, UTC times) instead of daily. The location sync stays daily |
| `migrations/0066_realtime_referral_changes.sql` | `referrals`, `contact_attempts` and `sms_messages` join the `supabase_realtime` publication, so the app reloads the queue, lists and Inbox when they change. Listeners are checked against the existing select policies (`referral.view`) |
| `migrations/0067_language_note_urgent_filter.sql` | `referrals.language_note` (the language when language support is ticked), returned as `languageNote`, stored by the staff and public forms, set or cleared with `api.referral_set_language`. `api.queue_page` accepts `urgentOnly` |
| `migrations/0068_work_queue_contacting_only.sql` | The work queue is contact work only. A 3rd call with any outcome (a booking aside) closes a Contacting referral as Unsuccessful (`keepOpen` on `api.contact_log` stops that when a referral outcome follows). To call us referrals leave the queue. Backfill: 341 Contacting referrals with a 3rd call become Unsuccessful, 50 with nothing sent become New |
| `migrations/0069_search_by_email.sql` | The shared referral search (All referrals, counts, export, batch) also matches an email address when the search contains an @ |
| `migrations/0070_export_permission.sql` | New permission `referral.export` (Administrator holds it always, no other role by default) now guards `api.referrals_export_csv` and the batch `export_csv` action. Permission descriptions no longer say texting is not connected yet |
| `migrations/0010_queue.sql` | `api.queue_page` (Today: rows, total, every tab count, stage pill counts and the next day with work in one call) on top of `public.queue_items`, which turns referrals and texts into queue rows (urgent, verify, due Coax and calls, texts needing a person, ready to book, to call us, upcoming and the import backlog) |
| `migrations/0011_texts.sql` | `app_settings.messaging_enabled` (off), `public.messaging_enabled`, `require_messaging`, the merge field renderer (`sms_merge_values`, `render_sms_body`), `cadence_template_key`, the real `queue_cadence_sms`, `api.sms_send`, `sms_resend`, `sms_resolve_review`, `sms_link_inbound` |
| `migrations/0012_batch.sql` | `api.batch_run` (up to 500 referrals, one transaction, preview or apply) with `public.batch_selection_ids`, `batch_skip_reason`, `write_audit_many`; the CSV row builder moved to `public.referrals_csv` so the list export and the batch export share one formatter |
| `migrations/0013_manual_texts.sql` | `api.settings_get` also returns `messagingEnabled`; `api.batch_run` and `public.batch_skip_reason` let "Send Coax" mark a step as sent by hand while texting is off |
| `migrations/0014_role_management.sql` | `permissions.requires` and `permissions.sort`, plain language labels, areas and descriptions for every permission, a trigger that grants any new permission to Administrator, `api.roles_matrix`, `api.role_permissions_set` |
| `migrations/0015_import.sql` | `import_rows.seq`, `applied_at`, `created`, `closed_at`, `rolled_back_at`; `import_batches.commit_started_at`; `api.import_stage_begin`, `import_stage_rows`, `import_stage_finish`, `import_batches_list`, `import_rows_page`, `import_commit_chunk`, `import_rollback_chunk`; helpers `import_candidate_error`, `import_match_referral`, `import_merge_referral`, `import_recount`, `import_batch_json`; opening referrals or referrers now needs `lookups.view` |
| `migrations/0016_referrer_master.sql` | Unique keys on `practices (name, postcode)` and `referrer_history (referrer, date, Edge reference)`; `public.referrer_text_key`; `api.master_load_practices`, `master_load_referrers`, `master_load_history`, `master_load_finish`, `referrals_link_referrers` |
| `migrations/0017_link_referrers_faster.sql` | `api.referrals_link_referrers` again: the name rule runs once per distinct typed name and the update reads one lookup (6 seconds down to 1.5) |
| `migrations/0018_practice_segment.sql` | `practices.segment` (Active, Lapsing, Lapsed, No referral recorded in Edge), sent in `practice_json`; `api.master_load_practices` keeps it |
| `migrations/0021_referral_closed_filter.sql` | `referral_filter_args` and `referral_where` gain `closedFrom` and `closedTo` (clinic calendar days, inclusive). Used by the list, summary, export and batch selection. Tests in `phase3h_closed_filter.test.sql` |
| `migrations/0020_dashboard_metrics.sql` | `api.dashboard_metrics`: the old Insights dashboard. Dropped by 0056 |
| `migrations/0019_other_sources_patient_referrers.sql` | `referrers.edge_name` (unique, case ignored) and the `referrer_source_seq` sequence (R900001 upwards); `api.master_load_sources`; `api.master_load_history` also takes an Edge name; `api.referrer_create` skips the sources range; `api.referrals_link_referrers` also links exact source and patient referrer names |
| `config.jsonc` | Auth, API and function settings, pushed with `supabase config push`. Deliberately minimal (see below) |
| `functions/admin-set-user-status` | Deployed. Deactivates or reactivates a user, then bans or unbans the sign in |
| `functions/public-referral-submit` | Deployed. `GET` returns the active clinics and orthodontists for the public form. `POST` checks the honeypot, Turnstile (only while `TURNSTILE_SECRET_KEY` is set), the details and the files, then calls `internal.public_referral_create` and `public_referral_attach`. Any origin may call it unless `PUBLIC_FORM_ORIGINS` restricts it |
| `functions/coax-send`, `coax-webhook` | `coax-send` is deployed but nothing invokes it (the drain was removed in 0037). `coax-webhook` is deployed and inert. Neither sends a text on a timer. Both call `internal.sms_*` functions only |
| `migrations/0022_internal_edge_functions.sql` | The `internal` functions the Edge Functions call (service role only): `public_form_choices`, `public_referral_create`, `public_referral_attach`, `sms_take_for_send`, `sms_record_result`, `sms_delivery`, `sms_inbound`. Tests in `phase3i_internal_functions.test.sql` |
| `functions/_shared/client.ts` | Service client (schema `internal`), user scoped client, CORS, JSON and constant time compare helpers |
| `tests/*.sql` | Rolled back SQL tests, run with `scripts/db-test.mjs` |

**Migrations are immutable once pushed.** Never edit one that has been applied. Add the next number. An addition to
an enum (for example a new `audit_action` value) goes in its own migration file, because a new enum value cannot be
used in the same transaction that adds it.

## Working with the CLI (v3.5.0)

Version 3 targets the local stack by default, so every command that touches production needs `--remote`.

- **Token.** The CLI reads `SUPABASE_ACCESS_TOKEN`. Set it as a Windows user environment variable and restart the
  terminal or editor so it is inherited. Never paste it into chat or commit it.
- **Project.** `supabase/.temp/project-ref` holds the linked ref. Confirm it says `ulyvcahdbwnojggmjimm` before any
  push. The account holds other projects. Never run `db reset` against a remote.
- **Database password.** Only needed if `db push` asks for it. Set it as `SUPABASE_DB_PASSWORD` in your shell.
- **Agent sessions.** A hosted change needs `--yes` (or `SUPABASE_YES` exported in the shell).

Release routine for each phase:

1. Review the SQL, then `supabase db push --remote --dry-run`, then `supabase db push --remote`. Each file runs in a transaction.
2. Auth or API settings: `supabase config diff` and read it, then `supabase config push`.
3. Functions: `supabase functions deploy <name> --use-api --yes`. Secrets: `supabase secrets set NAME` and type the value at the prompt.
4. `node scripts/db-test.mjs --no-migrations` for the SQL tests (see "Tests").
5. `supabase db advisors --remote --level info`. Fix findings, or record why one is accepted (below).
6. Reference data (roles, permissions, templates, cadence, settings) is an idempotent migration, never `seed.sql`.
   Patient data enters only through the import screen, run by a Manager or Administrator.

### `config.jsonc` is minimal on purpose

`supabase init` writes a full local development file whose defaults are wrong for production (email confirmation off,
for example). `config push` changes only what is declared, so this file declares only what we manage: the exposed API
schemas, site URL and redirects, password rules, email confirmation, the Auth Hook, and `verify_jwt` for each function.
Run `supabase config diff` before every push. Do not paste in a full default file.

The site URL is `http://localhost:5173` while the first Administrator registers through `npm run dev`. At go live it
becomes the deployed staff app address, and that address is added to `additional_redirect_urls`.

## Security model

- **The browser reaches the `api` schema only.** Tables are in `public`, which is not published. The client is created
  with `db: { schema: 'api' }`. `internal` is also exposed but only `service_role` can use it (for Edge Functions).
- **Reads** (from Phase 2) are `SECURITY INVOKER` functions where RLS can do the filtering, or `SECURITY DEFINER` with an explicit `require_permission()` that matches the table's policy (the referrer, practice and notice reads, which join several tables and need helper functions the browser role cannot call). Either way nothing is filtered in the browser.
  **Writes** are `SECURITY DEFINER` functions with `set search_path = ''` whose first line is `require_permission(...)`.
  The actor is always `auth.uid()`, never a value from the request.
- **One permission function.** `public.authorize(permission)` is true only when the signed in user has an active profile
  whose role holds that permission. Policies call `(select public.authorize('referral.view'))` so it runs once per
  statement. A deactivated profile makes it false at once, so a token that is still valid reaches no data.
- **Roles are data.** `roles`, `permissions` and `role_permissions` hold them, so a new role needs no code change.
  Starting grants: Administrator everything. Manager everything except `users.manage` and `roles.manage`. Agent the
  working set. The list is in `0004_reference_data.sql`.
- **No write grants.** `authenticated` has `SELECT` only on tables. `anon` has nothing. Every function is revoked from
  `PUBLIC` and granted explicitly, because Postgres grants `EXECUTE` to everyone on new functions by default.
- **Audit log is append only.** Triggers refuse update, delete and truncate. Rows are plain language summaries with no
  patient names and no old or new values.
- **Attachments** are in the private bucket `referral-attachments` (50 MB, PDF, JPEG, PNG), path `<referral id>/<uuid>`.
  Downloads use signed URLs.
- **Statement timeout** for `authenticated` is 15 seconds. Every list function clamps its limit (default 100, never more than 1,000).

### Registration

- The very first registration, from any domain, becomes **Administrator**. `app_settings.bootstrap_completed` records
  that it happened, so "the table is empty" can never re open that door.
- After that only an address on a domain in `registration_domains` (exact match; seeded with `ethosorthodontics.com.au`) may
  register, and each new person is an **Agent** with access to all rows. An Administrator keeps the list in Settings, Users
  (`api.registration_domains_list`, `_add`, `_remove`, permission `users.manage`, audited). The list is read only at
  registration, so removing a domain never affects an existing account. `app_settings.allowed_email_domain` is no longer
  read (migration 0023); it stays in place and only seeded the list.
- It is enforced twice. The `before_user_created` Auth Hook gives a clear message. The trigger on `auth.users` is the
  hard guarantee and rolls the sign up back if the rule fails.
- Email confirmation is on. With it off anyone could register a made up address on the allowed domain.
- Nobody can change their own role or deactivate themselves, and at least one active Administrator must always remain.
  The guard fires on update and on delete, including the cascade from deleting an `auth.users` row.

### Registering the first Administrator

Until someone registers, anyone holding the project URL and publishable key could register and become Administrator. Do
this straight after Phase 1 is deployed, before anyone else is told about the app:

1. Put the three `VITE_` values in `.env.local` (see `.env.example`) and run `npm run dev`.
2. Open `http://localhost:5173/register` and register with the address you will use every day.
3. Open the confirmation email **in the same browser** (the sign in uses PKCE, so the code verifier lives in the browser that asked).
4. Check: `supabase db query --remote --read-only "select email, role_key from public.profiles"` shows one Administrator.

### Recovering Administrator access

Untested on production. Run it in one transaction and check the result before you commit. Use it if the wrong person
registered first or the only Administrator is locked out.

```sql
begin;
alter table public.profiles disable trigger profiles_guard;
-- A profile outlives its login (history is attached to the profile). Delete the profile too if it has no history,
-- otherwise leave it: it becomes a person with no login and keeps its initials.
delete from public.profiles where lower(email) = 'wrong.person@example.com'
  and not exists (select 1 from public.referrals r where r.assigned_to = profiles.id or r.created_by = profiles.id)
  and not exists (select 1 from public.contact_attempts c where c.staff_id = profiles.id);
delete from auth.users where email = 'wrong.person@example.com';
alter table public.profiles enable trigger profiles_guard;
update public.app_settings set bootstrap_completed = false where id = 'default';
-- The next registration is an Administrator again.
commit;
```

### Email

The built in Supabase email is used (a handful of users). By Supabase's published limits it is rate limited to a couple
of messages an hour and may deliver only to members of the Supabase organisation. Before go live, confirm a
confirmation email reaches an Ethos address that is not a member. If it does not, invite the staff to the organisation
or add a custom SMTP sender. Do not turn confirmation off to work around it.

### Advisor findings we accept

| Finding | Why it stays |
|---|---|
| `authenticated_security_definer_function_executable` on the `api` write functions and the user functions | They are the API. Each one calls `require_permission` first (or checks the caller's own profile) and refuses everyone else |
| `auth_leaked_password_protection` | Needs the Pro plan (the Management API answers 402 when asked to turn it on, and `config.jsonc` has no key for it). Covered for now by the 12 character minimum with letters and numbers. Turn it on if the plan changes |
| `unused_index` on foreign key and sort indexes | The tables are empty until the import. Revisit after the 2026 load in Phase 4 |
| `rls_enabled_no_policy` on `reference_counters` | Intended: nobody but the definer function `next_reference_number()` touches it. An explicit deny policy goes in the next migration to silence it |

## Tests

`scripts/db-test.mjs` runs each `supabase/tests/*.sql` file against production inside a transaction that ends in a
deliberate error carrying the results, so nothing is ever committed. It refuses any file containing a real `commit`.

```
node scripts/db-test.mjs --no-migrations       # run the test files against what is already deployed
node scripts/db-test.mjs --fresh               # also run the first registration test (only before anyone has registered)
node scripts/db-test.mjs --file phase1_access  # one file
```

The first user test (`fresh_registration`) only means something while the database has no users, so run it with
`--fresh` before the first real registration and never after. The live Auth Hook is called by the Auth service, not by
SQL, so the tests call the hook function directly with crafted events and the real path is proved by real sign ups.

`npm run check:permissions` compares the permission list in `src/domain/permissions.ts` with `0004_reference_data.sql`
(keys and each role's grants) and fails on any difference. It also compares the grants that `tests/_helpers.sql`
resets Manager and Agent to at the start of every test run. Run it whenever either side changes.

Roles are editable live (see "Role management"), so the tests never trust the live grants: `_helpers.sql` puts Manager and
Agent back to the shipped defaults inside the rolled back transaction first. `npx tsx scripts/check-role-grid.ts`
checks the switch on and off rule the role grid uses.

## Tracker import

The browser reads the workbook in a Web Worker and sends parsed rows; the server decides everything else
(`0015_import.sql`, adapter `src/data/supabase/imports.ts`). Calls are small and safe to repeat: staging sends 150 rows a call,
commit applies 100 rows a call until the server says `done`, rollback removes 200 a call. If a call fails after the first
chunk the screen says the import is part way: press Commit again to finish it, or roll it back from Import history.

- **Checked again on the server.** Every candidate passes `referral_clean_input`, the rule set for a referral typed into
  the app, at stage and again at commit. A row that fails becomes an error in the app's own words and never blocks the others.
- **Matching** is by name and phone (the tracker has no date of birth). A patient already in the app may have a date of
  birth in their key, so matching compares name and phone and then the dates of birth: the same or a missing one matches,
  two different known ones are a conflict left for a person, and several equal candidates are a conflict too.
- **Unchanged** means the same source row was already applied by a committed batch that was not rolled back. Previews,
  abandoned attempts and rolled back batches never hide a row. Importing the same file twice creates nothing.
- **New or merge is decided at commit**, in file order, from what exists then. A merge fills blanks, keeps the earliest
  received date and the furthest step, adds contact attempts that are not there, closes an open referral the file says is
  closed (with the file's date) and never reopens or changes a closed one.
- **No side effects.** Contact attempts are inserted directly, so an import queues no text, raises no notice and closes
  nothing by the cadence rules. One audit entry per batch. The cadence scheduler (not built yet) must treat imported open
  referrals as backlog and never text patients about historic steps.
- **Rollback** removes only referrals the batch created that nobody has touched since it finished writing (and that have no
  files or texts). Others are kept and counted (`ImportBatch.kept`). Merged changes are not undone.
- **Previews** are not listed in the history. A preview nobody committed is deleted after a day. A part applied batch
  stays in the history as "Part imported" so it can be finished or rolled back.
- **Referrer names.** The tracker's referrer text stays as typed until the Referrer Master is loaded. `matchNames` pages the
  whole master and accepts only an exact first and last name match (a probable match could link the wrong referrer).
  The master itself is loaded from the same screen, then referrals are linked: see "Referrer Master and linking".

## Referrer Master and linking

The Referrer Master workbook is loaded from the Import screen (file type "Referrer master", Administrator and Manager).
The browser parses it in the same Web Worker, then sends practices, referrers, other sources and patient referrers, then Edge history in chunks of 300 rows
(`0016_referrer_master.sql`). Every call is an upsert, so a call can be repeated and the whole file can be loaded again
later with a newer export. A failure after the first chunk says the load is part way: load the same file again.

- **Matching.** Referrers on Referrer ID (R and digits, anything else is ignored). Practices on name and postcode.
  A referrer is joined to its practice on the **Current Practice name** (case, punctuation and spacing ignored), because a
  referrer's own postcode often differs from the practice's (82 of 2,925 do, 43 are blank); the postcode only chooses
  between practices that share a name. A practice name that is not on the Practices tab, or a blank one, leaves the referrer
  unlinked: no practice is created from a referrer row, so a practice cannot be added twice. The practice's segment is kept. History on referrer, date and Edge patient
  reference. A clinic or orthodontist id the database does not know becomes empty. Patient names are never held.
- **One list of referrers, three kinds.** A professional in a practice (type is their professional type), an **Other source**
  (the Other Sources tab: Website, Family Member, Staff, BBC and so on, type `Other source`) and a **Patient referrer** (the
  Patient Referrers tab: a previous patient who referred someone, type `Patient referrer`, held by the patient's name). The
  Referrers page already filters by type. Sources and patient referrers have no Referrer ID in the workbook, so they match on
  the Edge name (`edge_name`, for example "Family Member (Other)") and take ids from their own range, R900001 upwards, so a
  newer export with more professionals cannot collide; a referrer added by hand skips that range. Their counts come from the
  tab. Their history attaches through the Edge name on Referral Detail (6,685 of 6,686 rows match). The patients who were
  referred are never stored, only the Edge patient reference. Anyone who can see referrers sees patient referrer names, so
  patient referrers carry the same access rules as the rest of the patient data.
- **A reload** brings segment, type, the referral counts and the last referral date up to date (Edge is the system of
  record) and fills blanks in names, title, phone, email, address, practice and primary clinic or orthodontist. It never
  overwrites details a person corrected in the app, and it can switch a referrer off but never back on.
- **Linking** (`api.referrals_link_referrers`) turns a typed referrer name on a referral into a link when exactly one
  referrer matches. Two rules: a professional or patient referrer by last name and whole first name (the first word of the typed first name, role words such as OHT and Dr
  ignored; the same rule as `parseReferrerText`), and an Other source or Patient referrer by exact name ("FAMILY MEMBER",
  "Website", "Jane Citizen"). A name that fits two referrers by either rule, a first name that is only part of the
  master's, a name with no comma (a practice) or a spelling difference stays typed and is listed on the Import screen (the 50
  commonest, with counts) so a person can pick the referrer on the referral. It runs automatically after a master load and
  on demand from "Link referrals now". Safe to run again. One audit entry when it links anything.
- **Rollback of an import** keeps a referral that linking has since changed (it counts as worked on).
- **Speed.** The name rule is costly, so it runs once per distinct typed name. Do not replace the lookup in
  `referrals_link_referrers` with a join on the name: the planner chose a nested loop and 5 million comparisons.

## Dashboard

`api.dashboard_overview(p_query)` (migration 0056, replacing `api.dashboard_metrics` from 0020) is a stable definer function that
begins with `require_permission('dashboard.view')` (Admin and Manager). The browser sends `{ year }` (2000 to the current year,
default the current year; anything else raises 22023) and gets back one small jsonb of counts. It never receives a referral,
contact or text row, and the page does no counting.

- **Months.** Twelve rows: referrals received in each month of the year (clinic calendar, Australia/Brisbane) and how many of those
  are now booked, with the same two counts for the year before. Booked % is booked divided by received, worked out by the page.
- **Status by month.** The selected year's referrals by received month and current status. The page adds them up for the whole year
  or one month for the pie.
- **By clinic and orthodontist.** The selected year's referrals by preferred clinic and orthodontist, with how many are booked.
- **Top referrers.** The 15 professional referrers (not patient referrers or other sources) with the most referrals received in the year, each with how many are booked.
- **Years.** The earliest year with a referral up to the current year, for the year drop down.

## Role management

Settings, Roles and permissions (needs `roles.manage`, Administrators by default) shows a grid: permissions down, roles
across, grouped by area (work queue and referrals, messages and inbox, referrers, dashboard and history, import,
settings, security). Tick what each role may do and save. It is data, not code: `role_permissions` holds the grants and
`public.authorize()` reads them on every request, so a saved change applies to the very next call a person makes. Their
menus follow when they next sign in or reload, because the permission list is fetched at sign in.

- **Pages follow the permissions.** Every page is guarded by the same permission as its menu item (`src/app/nav.ts` and
  `routes.tsx`). Settings opens for anyone holding any settings permission and each tab shows for its own permission
  (`cadence.edit`, `templates.edit`, `lookups.edit`, `staff.edit`, `users.manage`, `roles.manage`, and `settings.edit`
  for the Session tab).
- **Needs links.** `permissions.requires` says which permissions one cannot work without (editing a referral needs opening
  referrals). The grid switches the needed ones on and off with it, and `api.role_permissions_set` refuses a set that
  breaks a link, naming the problem.
- **Cannot lock anyone out.** The Administrator role is fixed: it always holds every permission, and a trigger grants
  any permission added later to it. Nobody edits the role they hold themselves, and nobody gives a role a permission they
  do not hold themselves. Only the three built in roles exist. Custom roles are not offered yet because the app types the
  role as admin, manager or agent.
- **Audit.** A change writes one `user_role_changed` entry with entity type `role` and a plain summary of the permission
  names added and removed. A save that changes nothing writes nothing.

## Adding a permission

1. Add the key to `PERMISSIONS` in `src/domain/permissions.ts` and to the right role lists there.
2. Add a new migration that inserts it into `permissions` (with `label`, `category`, `description`, `requires` and `sort`
   so it lands in the right place in the role grid) and grants it in `role_permissions` (never edit `0004`).
   Administrator receives it automatically. If Manager or Agent should hold it from the start, add it to their lists in
   `src/domain/permissions.ts` and `supabase/tests/_helpers.sql` as well.
3. Check it in the write function (`perform public.require_permission('x.y')`) and in the policy that guards the read.
4. Use `canDo(user, 'x.y')` in the screen to hide or disable the control, with `denialReason` for the tooltip.
5. Run `npm run check:permissions`, then add an allowed and a denied case to `supabase/tests`.

## Environment variables

| Name | Used by | Notes |
|---|---|---|
| `VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY` | The staff app build | Public by design. **Never** put the service role key, a secret key or the database password in any `VITE_` variable |
| `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY` | Edge Functions | Set by Supabase. The service role key never leaves a function |
| `APP_ORIGINS` | admin-set-user-status | Comma separated allowed browser origins for CORS. Defaults to `http://localhost:5173` |
| `PUBLIC_FORM_ORIGINS` | public-referral-submit | Optional. Comma separated origins allowed to call the function. Unset means any origin (the form sends no cookies) |
| `VITE_TURNSTILE_SITE_KEY`, `VITE_REFERRAL_SUBMIT_URL` | The staff app build (the form is a route in it) | Site key is public and optional: without it the form shows no captcha. The submit address defaults to the project's function URL |
| `TURNSTILE_SECRET_KEY` | public-referral-submit | Optional. Missing means the captcha check is skipped. Once set, every submission needs a passing token, so set `VITE_TURNSTILE_SITE_KEY` first |
| `COAX_API_KEY` | coax-send, coax-sync-locations, coax-poll-enquiries (through `_shared/coax.ts`) | Set only with `supabase secrets set COAX_API_KEY`, never in a `.env` file, never with a `VITE_` prefix (the browser would ship it). The host is fixed in code (`https://api.coax.com.au`), so there is no URL secret. Coax rotates keys on request: rotate the secret, nothing else changes |
| `COAX_WEBHOOK_SECRET` | coax-webhook | Shared with Coax for the HMAC signature |

## Texts and the messaging switch

Texting is always on for staff. Nothing is sent automatically: a text goes to Coax only when a staff member clicks
**Send message** (one referral) or **Send messages** (a selection). A new referral's Coax #1 is not queued when the referral is
received, from the public form or the intake page. It is a step on Today, and **Send message** queues it and sends it.

`app_settings.messaging_enabled` is set to true by migration 0037. It is now a backend emergency stop only, and there is no
screen for it (`settings_update` has no key for it). Flipping it to false refuses every send, so change it only deliberately
and tell staff first. While it is false:

- every send is refused with "Texting is paused, so nothing was sent", and nothing is saved (`require_messaging`). A text
  already queued is not claimed (`internal.sms_take_for_send`);
- `public.queue_cadence_sms` writes nothing, so no new text is queued. A logged call still logs and moves the cadence on.
- `api.sms_resolve_review` and `api.sms_link_inbound` need no Coax and always work.
- `sms.simulate` is refused by the Supabase adapter, so nobody can fabricate texts in production.

One merge field set is rendered on the server: `{patientFirstName}` `{clinicName}` `{clinicPhone}` `{orthoName}`
`{referrerName}` `{reference}` (the old `{{first_name}}` style still works). A missing first name reads "there", other
missing values leave no gap, and a value that holds braces is never read again as a field.

## Coax sends and replies

Migrations 0032 to 0037 add the Coax trail. Edge Functions: `sms-send-now` (staff sends, from the staff app),
`coax-sync-locations` (daily, read only) and `coax-poll-enquiries` (every 30 minutes from 05:00 to 19:00 Brisbane, read only). `coax-send` is deployed but **nothing
invokes it**: the per minute drain was removed in 0037, and its code is unchanged. Only `_shared/coax.ts` and
`_shared/coax_send.ts` call Coax. `coax-webhook` is unchanged and still inert. Migration 0037 is not pushed yet.

- **Locations.** `coax_locations` is synced from `GET /api/v2/business/locations`. A suggestion (phone, then one name match,
  then one address match) is only a hint. A person confirms the clinic in Settings, Lookups, Coax locations. Nothing is sent
  from a location that is not confirmed. A referral with no clinic, or whose clinic has no confirmed location, uses the
  confirmed UMG location (`location_source` says `fallback`). With neither, the text fails with needs review.
- **Manual sending only.** A text goes to Coax only when a staff member clicks Send message or Send messages. Nothing sends on a
  timer, after a public form submission or after a batch. The per minute drain (`coax-send-drain`) was unscheduled in 0037 and
  `internal.coax_drain_if_due` dropped. The daily location sync and enquiry poll jobs stay. The database marks a text `sending`
  before the Coax call. Only a clear answer is `sent` or `failed`. A timeout, a 5xx, or a 200 without a message id and enquiry
  id is `unknown`. Unknown texts are never sent again automatically: staff check Coax first. PUT is never retried.
- **Staff sends ("Send message").** The staff app calls `sms-send-now` with the user's own token, never the Coax key. The function
  queues the text as the caller (`api.sms_send`, `api.sms_queue_due` or `api.sms_resend`, so `sms.send` applies), claims that one
  row, and sends it through `_shared/coax_send.ts`, the same path for every send. Only after a confirmed send it logs the contact
  as the caller (`api.contact_log`, outcome `coax_sent`, `smsMessageId` set, `sendSms` false so the cadence does not queue a
  second text). The answer is `sent`, `failed` (with the reason) or `unknown`. Unknown is never sent again. Where the ids live:
  the Coax message id in `sms_messages.coax_id`, the enquiry id in `sms_messages.coax_enquiry_id` and `coax_enquiries` (for the
  daily reply check). Send messages (Today and the referrals list) runs the same call once per referral, in turn, from
  `api.sms_due_plan`, which lists the eligible rows and the rows skipped with the batch reason. A failed row can be retried, which
  resends the same text. While the emergency stop is off the send is refused. The Coax outcomes are hidden from the outcome sheet
  and the batch log, because a text is sent, not marked.
- **Busy Coax (429).** Coax answers 429 when it is busy. Nothing was sent, so the text is `failed` with the message "Coax is busy.
  Nothing was sent. Try again shortly." Staff retry it when ready. A 429 is never retried automatically. In the bulk dialog that
  row shows as failed and the run carries on with the next referral.
- **Contact fields sent.** The mobile (E.164 `+61`, required), the text, the location id, `meta.sms_message_id` and the name and
  email of the person the mobile belongs to when held. That person is the referral's patient: the name is the first and last name
  on the referral, and the email is the referral's email. A name is sent as `name`. An email is sent as `email` only when it looks
  valid (the same rule as `public.is_email`). An implausible email is left out and the send still goes. The order trail records
  only whether each was sent (`claimed` event, `nameSent` and `emailSent`), never the values.
- **Polling.** Coax has no reply webhook, so `coax-poll-enquiries` reads the open list (50 per page, up to 30 calls a run) and
  applies each enquiry we opened. An enquiry missing from a fully read list gets a detail call and is closed if Coax says so.
  A new last message that is not one of our own texts becomes an inbound row that needs review, once. A status of closed (any
  case) sets `closed_at` and stops polling. Any other non-open status is logged in the order trail. **A closed enquiry never
  changes a referral.**
- **Order trail.** `sms_message_events` is append only (refuses update, delete and truncate, like `audit_log`), with no foreign
  key to `sms_messages` so 0031 referral delete still works. Its detail is redacted (no key, no phone digits, no patient names).
- **Secrets for the jobs.** The jobs call the functions with the service role key, held only in Supabase Vault, never in SQL
  or git. One-off, in the SQL editor, after the migrations (not committed):
  `select vault.create_secret('https://<project-ref>.supabase.co/functions/v1', 'coax_functions_url', 'Edge Functions base address');`
  and `select vault.create_secret('<service role key>', 'service_role_key', 'Bearer for the Coax Edge Functions (cron only)');`.
  Until both exist each job logs a warning and does nothing. Times are UTC: sync 19:00 and poll 19:15 UTC (05:00 and 05:15 AEST).
- **Switch.** `app_settings.messaging_enabled` is true from 0037. It is an emergency stop: false refuses every send (see "Texts and the messaging switch").
- **Tests.** `tests/phase3o_coax.test.sql` (not run yet). `tests/phase3i_internal_functions.test.sql` gained a confirmed location.
  `_shared/coax.test.ts` (Deno, not run yet: Deno is not installed here).

**Known limits (carry into the build):**
1. Coax documents no reply history. The poll sees only `last_message` per enquiry, so an earlier reply can be missed. Each poll
   stores a snapshot so a history endpoint or webhook can be adopted later without a redesign.
2. A reply sent from inside Coax by staff looks like a patient reply, because the list has no direction. It arrives needing review.
3. Whether a follow up text may reuse an open enquiry is undocumented. `CONTINUE_ENQUIRY` in `_shared/coax_send.ts` is `false`, so every text
   opens its own enquiry. The enquiry id is recorded either way.
4. `name` and `email` are sent when held (decided 2026-12-11). Whether Coax needs anything beyond the mobile to accept a text is still to confirm with Coax.
5. Mobile format is documented only by an example (E.164). Normalisation is `toCoaxPhone` in `_shared/coax.ts`.
6. Unknown texts are flagged for review but are not yet listed in the Inbox failed tab (that tab shows `failed` only).
7. Status values other than open and closed are undocumented. They are logged, not acted on.
8. The 5 minute sweep that turned a text left `sending` into `unknown` ran inside the drain, which is gone. A text whose function
   died mid send now stays `sending` until staff check Coax. Decide whether to restore a sweep.
9. Setting the emergency stop to false leaves queued texts queued. They go out only when staff send them again after it is
   turned back on.

## Batch actions

`api.batch_run` applies one action to up to 500 referrals. It needs `referral.batch` first, then the permission the single
action needs (`sms.send`, `contact.log`, `referral.edit` or `referral.view`), so a batch is never a way round a single
action's rule. The selection is explicit ids, the work queue as the screen shows it (resolved by `api.queue_page`
itself, so the filters are never copied; a referral on two rows counts once) or the referral list filters. More than
500 is refused, never cut. Rows are locked in id order and checked again under the lock, every row goes through the same
cores as the single action, and times come from the server. A preview returns the same counts, skipped rows and samples
and writes nothing.

Rules worth knowing: a no contact outcome at step 3 closes the referral as unsuccessful and reaching the patient does not
(the confirmed final step rule). The screens do not offer "Send Coax" in a batch. `api.batch_run` refuses `send_coax` (migration 0037), so a batch cannot
queue a Coax #1 that nothing sends. Texts go out one referral at a time from Send messages.

**Step 0 (Coax #1).** A new referral from the public form or the intake page queues no text. Coax #1 is a step on Today:
**Send message** queues it and sends it in one step, and the step moves on only when Coax accepts it. The intake page does not
send its own text.

## The cadence needs no scheduler

There is no `cadence-scheduler` function. (The Coax jobs in "Coax sends and replies" are separate: they send and poll, they never move a cadence.) The Today queue works out what is due when it is read (from
`referrals.next_action_at`, which the database keeps up to date when a referral or the cadence changes), staff log each call,
and the final call closes the referral on the server (`apply_contact_log`). Nothing closes a referral without a logged call, so
nothing has to run on a timer. Texts are never sent by a schedule (see "Coax sends and replies"). A timed send would need a deliberate decision and a new
internal function.

## Queries, paging and the 1,000 row limit

Supabase (PostgREST) returns at most 1,000 rows per request. The app is built around that limit:

- Every list runs on the server: filters, search, sort and paging, with the total from `count(*) over ()`. The page size
  is 100 (`PAGE_SIZE`) and no request asks for more than 1,000 (`SERVER_MAX_ROWS`).
- The client never downloads a table to filter, search, sort or count it.
- Sort fields are a fixed allow list per list. Each maps to a column inside the function. A client value is never put into SQL.
- Aggregates (queue buckets and counts, dashboard metrics, CSV export, import matching) are database functions.
- `api.users_list` already follows this and is the pattern for the Phase 2 lists.

## Dedupe

`referrals.dedupe_key` is `last name | first name | last 9 phone digits [| DOB]`, normalised the same way as `dedupeKey`
in `src/domain/helpers.ts`. The index is not unique on purpose. A public submission that matches an existing key is kept
and flagged `flag_existing_patient`, so staff can check it. The importer merges copies of the same patient across monthly
tabs. Re importing the same file creates no new rows, because row hashes are stored in `import_rows`.

## Open issues

*Item 2 below is partly done: the Coax contract is confirmed for sends and locations (see "Coax sends and replies"). Still to confirm: webhook, history, mobile format, sandbox, rate limits and key scope.*

1. **Merge field names.** The Settings editor uses `{patientFirstName}`, `{clinicName}`, `{clinicPhone}`, `{orthoName}`,
   `{referrerName}`. `src/domain/templates.ts` still uses `{{first_name}}`, `{{clinic}}`, `{{reference}}`. The send path
   must render one set. The seed uses the new names.
2. **Coax contract.** Request and response shapes in `coax-send` and the webhook payloads are placeholders. The Coax
   documentation and integration are not final, so Phase 3 leaves Coax as a clearly marked placeholder that fails with
   "Coax is not connected" rather than guessing. To be finished later.
3. **Webhook signature.** The header name, encoding and any timestamp need confirming with Coax.
4. **Public form transport.** The form sends JSON today. The Edge Function needs multipart form data (`payload`,
   `cf-turnstile-response`, `file-N`) and the form's content security policy needs the Supabase origin. Phase 3.
5. **Reference numbers** are sequential per year, and the public response returns one. Acceptable as a confirmation
   number, though it reveals approximate volume.
6. **Age group thresholds** (A, Y, C) are assumed in the app and in `public-referral-submit`. Confirm them.
7. **Final step rule (confirmed by the Practice).** Once the 3 month call has been logged with no contact (left
   message, Coax sent or emailed), the referral is flagged as unsuccessful and closed (when the settings allow) with an
   `unsuccessful_contact` notice. Reaching the patient or parent finishes the cadence and does not close it. The
   scheduler must never close a referral without a logged call. This is already how `contact_log` works.
8. **Link a login to a tracker staff record.** `api.user_link_staff` and `api.staff_list` both exist now, so the screen can be built.
9. **Coax #1 ownership.** `referral_create` leaves a new referral at step 0 and queues no text. Phase 3 makes the server
   queue Coax #1 (with the template the person chose on the intake screen, which `NewReferral` does not carry yet) and
   removes the intake page's own send. Until then the intake page still calls `sms.send`, and a failure there no longer
   makes a saved referral look unsaved.
10. **Search rules.** A patient search with digits in it is a reference or phone search only (names never hold digits).
    Names are matched on a normalised form, so O'Shea finds Oshea. Referrer and patient names match separately, so a
    search that mixes both ("Jane Smith Dr Lee") finds nothing.
11. **CSV export** is refused above 20,000 rows. Narrow the filters first.
12. **Reads are `SECURITY DEFINER` from Phase 2b on**, not `SECURITY INVOKER` as the first plan said, because they join
    several tables and need helper functions the browser role cannot call. Table policies no longer govern those reads.
    The permission check inside each function is the rule, and `phase2d_checks.test.sql` fails the build if any definer
    function in `api` (other than `app_bootstrap`) lacks one. Any future row scoping must go inside the functions.
13. **`contacts_list_all`** returns only the newest 1,000 attempts. Today must not use it for "last contact" or "ready to
    book" once real data is loaded. `api.queue_page` (0010) works those out per row in the database instead, and the
    dashboard gets its numbers from `dashboard_overview` (0056).
14. **No `supabase db dump`** was taken before migrations 0007 to 0009 (the tables held no data). Take one before the first
    migration that changes tables holding real referrals.
15. **Queue search and owner.** Today's search follows the referral list rules (item 10). The owner of a row is the staff
    member the referral is assigned to, else the person who logged the latest contact. A reply that matches no referral
    has no owner and shows with no referral, so a search or owner filter hides it.
16. **Queue cutover.** Imported work due before `app_settings.queue_cutover_date` (14 days before the queue clock when
    unset) is the backlog, a tab of its own that never counts in All. Work created in the app is never backlog.
17. **Step 0 with Coax off.** Resolved: staff move referrals on by hand while texting is off (see "Texts and the messaging
    switch"). When the Coax integration is built it turns the switch on and reports sends, with no screen or rule changes.
18. **Text preview and the clinic phone.** The server renders `{clinicPhone}` from the clinic's phone number, but the
    composer preview in the app does not pass it, so a preview can read "or call to book" where a cadence text reads
    "or call 07 1111 2222 to book". Fix with the Coax work.
19. **Queued text and the contact attempt.** A text queued by a logged call is not linked back to that contact attempt
    (`contact_attempts.sms_message_id` stays null for these). Link it when Coax is connected and delivery is reported.
