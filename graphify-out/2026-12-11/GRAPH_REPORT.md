# Graph Report - referral  (2026-12-11)

## Corpus Check
- 250 files · ~250,976 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 9 file(s) not represented in the graph (top: (none) 6, .example 1, .jsonc 1)

## Summary
- 2591 nodes · 7086 edges · 111 communities (84 shown, 27 thin omitted)
- Extraction: 99% EXTRACTED · 1% INFERRED · 0% AMBIGUOUS · INFERRED: 87 edges (avg confidence: 0.91)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `eda3e873`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- public.referrals
- TodayPage.tsx
- 0001_schema.sql
- cn
- check-role-grid.ts
- entities.ts
- enums.ts
- 0034_coax_functions.sql
- dependencies
- api.referrals_link_referrers
- referrals.ts
- notifyError
- sonner
- supabase/index.ts
- ReferrerRepository
- tracker.ts
- api.dashboard_metrics
- Queue Model
- DashboardPage.tsx
- 0007_referrers_practices_notices.sql
- public.cadence_steps
- ReferralsWorkspace.tsx
- Lint Tooling
- BatchDialog.tsx
- cadence.ts
- coax.ts
- supabase/index.ts
- SmsComposerDialog.tsx
- eslint.config.js
- ReferrerPanel.tsx
- ImportRepository
- tracker.ts
- TypeScript Config
- Design system: Ethos Referrals
- Deployment Checklist
- domain/index.ts
- Product Brand and Safety
- Button
- import-worker.ts
- Referral Repository
- StaffRole
- _helpers.sql
- @radix-ui/react-checkbox
- permissions.ts
- domain/dashboard.ts
- useAuth
- package.json
- ReferrerDetailPage.tsx
- @radix-ui/react-tabs
- @radix-ui/react-tooltip
- referrer_history
- sections.tsx
- badges.tsx
- templates.ts
- src/import/index.ts
- parse-client.ts
- ReferralDetailView.tsx
- check-permissions.mjs
- @supabase/supabase-js
- v_statuses
- SettingsPage.tsx
- xlsx
- data/hooks.ts
- SmsRepository
- 0023_registration_domains.sql
- Batch Actions and Permissions
- repository.ts
- NPM Scripts
- NewReferralPage.tsx
- normalise.ts
- helpers.ts
- auth.tsx
- referrer-master.ts
- form.ts
- anon
- Vite Env Types
- pg_temp.pubform
- sms_messages
- 0033_coax_trail.sql
- set_updated_at
- 0002_auth_and_permissions.sql
- Supabase: Ethos Referrals
- Ethos Referrals design system
- audit_log
- next_reference_number
- clinics
- phase1_access.test.sql
- phase2d_checks.test.sql
- Shared components
- SendMessagesDialog.tsx
- notices.ts
- ReferForm
- Colour tokens (palette v2)
- Button
- imports.ts
- phase3f_master.test.sql
- public.sms_messages
- phase2b_referrers.test.sql
- import_rows
- phase3e_import.test.sql
- phase3o_coax.test.sql

## God Nodes (most connected - your core abstractions)
1. `Button` - 102 edges
2. `react` - 82 edges
3. `cn()` - 80 edges
4. `notifyError()` - 67 edges
5. `ReferralDetailView()` - 63 edges
6. `notifySuccess()` - 61 edges
7. `Field()` - 59 edges
8. `TodayPage()` - 57 edges
9. `Input` - 57 edges
10. `ReferralsWorkspace()` - 54 edges

## Surprising Connections (you probably didn't know these)
- `10.2 Patterns: summary cards, pill filters and tabs` --references--> `ViewCards()`  [INFERRED]
  DESIGN.md → src/components/ui/view-cards.tsx
- `10.4 Bulk actions (selection and the batch bar)` --references--> `BatchSelection`  [INFERRED]
  DESIGN.md → src/data/repository.ts
- `Supabase CLI access` --references--> `Referral`  [INFERRED]
  CLAUDE.md → src/domain/entities.ts
- `Queries, paging and the 1,000 row limit` --references--> `ReferralRow`  [INFERRED]
  supabase/README.md → src/data/repository.ts
- `Queries, paging and the 1,000 row limit` --references--> `ReferralSortField`  [INFERRED]
  supabase/README.md → src/data/repository.ts

## Import Cycles
- None detected.

## Hyperedges (group relationships)
- **Public form isolation from the staff app and data** — docs_deploy_public_form, design_public_form, supabase_readme_security_model, product_platform_web [INFERRED 0.85]
- **Capability map enforced in UI, mock repository and database** — product_data_maintenance_and_permissions, product_capability_matrix, supabase_readme_permissions, supabase_readme_security_model [INFERRED 0.95]
- **Server paging pattern across design, data layer and components** — design_server_paging, supabase_readme_queries_paging_and_the_1_000_row_limit, src_components_readme_data_display, design_build_screen_checklist [INFERRED 0.95]

## Communities (111 total, 27 thin omitted)

### Community 0 - "public.referrals"
Cohesion: 0.07
Nodes (19): api.attachment_add(), api.attachments_list(), api.contact_log(), api.referral_get(), api.referral_set_age_group(), api.referral_set_urgent(), api.referrals_summary(), api.referrer_referrals() (+11 more)

### Community 1 - "TodayPage.tsx"
Cohesion: 0.06
Nodes (50): 10.4 Bulk actions (selection and the batch bar), Editing: `ui/inline-edit.tsx`, `ui/batch-selection.tsx`, BatchBar(), BatchBarProps, PageSelectCheckbox(), RowSelectCheckbox(), SelectionApi, SelectionContext (+42 more)

### Community 2 - "0001_schema.sql"
Cohesion: 0.13
Nodes (31): attachments, attachments_referral, attachments_uploaded_by, contact_attempts, contact_attempts_referral, contact_attempts_sms, contact_attempts_staff_at, import_batches (+23 more)

### Community 3 - "cn"
Cohesion: 0.09
Nodes (33): Monogram(), Wordmark(), UrgentBadge(), KPI_NUMBER_TONE, KpiCard(), KpiCardProps, SoftTone, PageHeader() (+25 more)

### Community 4 - "check-role-grid.ts"
Cohesion: 0.18
Nodes (8): catalogue, off, on, unchanged, PermissionInfo, sameSet(), togglePermission(), drop()

### Community 5 - "entities.ts"
Cohesion: 0.04
Nodes (52): Bootstrap, AppSettings, AppSettingsSchema, AppUser, AppUserSchema, AppUserStatus, AppUserStatusSchema, Attachment (+44 more)

### Community 6 - "enums.ts"
Cohesion: 0.09
Nodes (22): AGE_GROUPS, AUDIT_ACTIONS, AuditAction, CADENCE_STEPS, CadenceStep, CLOSED_REASONS, CONTACT_CHANNELS, CONTACT_OUTCOMES (+14 more)

### Community 7 - "0034_coax_functions.sql"
Cohesion: 0.05
Nodes (25): make_unique_initials(), internal.public_referral_create(), sms_message_events_immutable(), api.coax_location_confirm(), api.coax_locations_list(), internal.coax_clinics_for_match(), internal.coax_locations_upsert(), internal.coax_poll_apply() (+17 more)

### Community 8 - "dependencies"
Cohesion: 0.07
Nodes (27): dependencies, cmdk@^1.1.1, @fontsource/figtree@^5.3.0, @fontsource/montserrat@^5.3.0, @hookform/resolvers@^3.10.0, lucide-react@^1.80.0, @radix-ui/react-radio-group@^1.5.1, @radix-ui/react-select@^2.4.1 (+19 more)

### Community 9 - "api.referrals_link_referrers"
Cohesion: 0.21
Nodes (4): api.referrals_link_referrers(), practices_name_postcode_norm, api.referrals_link_referrers(), api.referrals_link_referrers()

### Community 10 - "referrals.ts"
Cohesion: 0.08
Nodes (21): CoaxLocationPage, ContactRepository, Page, QueuePage, ReferralFilterQuery, ReferralQuery, AttachmentListSchema, BatchResultSchema (+13 more)

### Community 11 - "notifyError"
Cohesion: 0.06
Nodes (53): 10.1 State copy, 10. Components and states, 14. How to build a screen, ROLE_LABELS, notifyError(), notifySuccess(), showUndoToast(), useAddRegistrationDomain() (+45 more)

### Community 12 - "sonner"
Cohesion: 0.40
Nodes (3): sonner@^2.0.8, sonner, registerAppServiceWorker()

### Community 13 - "supabase/index.ts"
Cohesion: 0.05
Nodes (16): queryKeys, AuditRepository, LookupRepository, Lookups, SettingsRepository, StaffRepository, AuditListSchema, CoaxLocationPageSchema (+8 more)

### Community 15 - "tracker.ts"
Cohesion: 0.21
Nodes (14): ReferralFlags, headerKey(), assignKeys(), buildPlan(), CLOSED_BY_STATUS, ColPlan, FLAG_RULES, mergeGroup() (+6 more)

### Community 16 - "api.dashboard_metrics"
Cohesion: 0.14
Nodes (7): api.contacts_list(), api.contacts_list_all(), public.queue_items(), api.dashboard_metrics(), pg_temp.dcand(), t_dash, t_ids

### Community 17 - "Queue Model"
Cohesion: 0.08
Nodes (36): nextAction(), stepDueAt(), CadenceSettings, ContactAttempt, SmsMessage, actionFor(), BUCKET_GROUP_OF, BUCKET_META (+28 more)

### Community 18 - "DashboardPage.tsx"
Cohesion: 0.09
Nodes (44): DashboardQuery, BarItem, BarList(), ChartPanel(), ChartTable, Heatmap(), LineChart(), pathFor() (+36 more)

### Community 19 - "0007_referrers_practices_notices.sql"
Cohesion: 0.05
Nodes (41): api.lookups_get(), api.lookups_update(), api.notice_create(), api.notices_list(), api.notices_page(), api.practice_create(), api.practice_get(), api.practice_update() (+33 more)

### Community 20 - "public.cadence_steps"
Cohesion: 0.26
Nodes (8): api.settings_get(), api.settings_update(), api.staff_create(), audit_log_entity_id, cadence_steps_recalc, public.step_due_at(), public.messaging_enabled(), api.settings_get()

### Community 21 - "ReferralsWorkspace.tsx"
Cohesion: 0.06
Nodes (39): 8. Status palette, MetaBadge(), OutcomeBadge(), SmsStatusBadge(), StatusBadge(), SortOption, ActiveFilterChip, FilterGroup (+31 more)

### Community 22 - "Lint Tooling"
Cohesion: 0.09
Nodes (23): devDependencies, eslint@^9.39.5, tailwindcss@^4.3.5, @tailwindcss/vite@^4.3.5, tsx@^4.23.15, @types/node@^26.6.10, @types/react@^18.3.32, @types/react-dom@^18.3.7 (+15 more)

### Community 23 - "BatchDialog.tsx"
Cohesion: 0.13
Nodes (22): notifyWithAction(), useBatchPreview(), BATCH_MAX_ROWS, BatchParams, BatchRequest, BatchResult, BatchSkip, BATCH_OUTCOME_OPTIONS (+14 more)

### Community 24 - "cadence.ts"
Cohesion: 0.20
Nodes (9): graphify, Supabase CLI access, CLOSED_STATUSES, DEFAULT_CADENCE, isOpenStatus(), NextAction, TRACKER_STAGE_LABELS, trackerStageIndex() (+1 more)

### Community 25 - "coax.ts"
Cohesion: 0.06
Nodes (51): Enquiry, Target, CoaxEvent, isoDate, MAGIC, Payload, publicReferralSchema, constantTimeEquals() (+43 more)

### Community 26 - "supabase/index.ts"
Cohesion: 0.10
Nodes (18): data, DashboardRepository, DataRepository, RegistrationDomain, UserQuery, dashboard, matchNames(), createSupabaseRepository() (+10 more)

### Community 27 - "SmsComposerDialog.tsx"
Cohesion: 0.10
Nodes (26): useSendNow(), useSmsTemplates(), CoaxRenderContext, coaxVariants(), defaultCoaxKey(), renderCoaxBody(), SendResultPanel(), SmsComposer() (+18 more)

### Community 28 - "eslint.config.js"
Cohesion: 0.18
Nodes (10): @eslint/js@^9.39.5, eslint-plugin-react-hooks@^5.2.0, eslint-plugin-react-refresh@^0.5.8, globals@^17.14.0, typescript-eslint@^8.74.0, @eslint/js, eslint-plugin-react-hooks, eslint-plugin-react-refresh (+2 more)

### Community 29 - "ReferrerPanel.tsx"
Cohesion: 0.21
Nodes (10): Combobox(), choose(), onKeyDown(), ComboboxOption, ComboboxProps, useReferrerSearch(), phoneText(), ReferrerPanel() (+2 more)

### Community 31 - "tracker.ts"
Cohesion: 0.17
Nodes (17): Clinic, ClinicAlias, NewReferral, OrthoAlias, Orthodontist, Staff, ContactChannel, SplitName (+9 more)

### Community 32 - "TypeScript Config"
Cohesion: 0.09
Nodes (21): compilerOptions, allowImportingTsExtensions, baseUrl, isolatedModules, jsx, lib, module, moduleResolution (+13 more)

### Community 33 - "Design system: Ethos Referrals"
Cohesion: 0.10
Nodes (21): 10.2 Patterns: summary cards, pill filters and tabs, 10.5 Inline editing (record fields), 12. Public referral form (`refer.html`), 13. Copy rules, 15. Files, 1. Direction, 2.1 Light (default), 2.2 Dark (+13 more)

### Community 34 - "Deployment Checklist"
Cohesion: 0.24
Nodes (10): 1. Staff app (`referrals.`), 2. Public referral form (`refer.`), 3. Supabase (once the adapter is live), 4. Checks before go live, Checks before go live, Deploying Ethos Referrals, Public referral form deployment (refer hostname), Rollback (+2 more)

### Community 35 - "domain/index.ts"
Cohesion: 0.07
Nodes (35): lucide-react, CheckboxProps, controlClass, FieldContext, FieldContextValue, FieldProps, InputProps, RadioGroupProps (+27 more)

### Community 36 - "Product Brand and Safety"
Cohesion: 0.13
Nodes (19): Icons (Lucide), Identity and safety, Public referral form (refer.html), Ethos Referrals product, Accessibility and Inclusion, Brand commitments, Capabilities in the prototype, Capabilities and Constraints (+11 more)

### Community 37 - "Button"
Cohesion: 0.14
Nodes (24): RadioGroup(), useCommitImport(), useCommitMaster(), useImportBatches(), useLinkReferrers(), useRollbackImport(), useStageImport(), formatDateTime() (+16 more)

### Community 38 - "import-worker.ts"
Cohesion: 0.25
Nodes (7): scope, WorkerIn, WorkerOut, REFERRER_MASTER_SHEET_NAMES, TRACKER_SHEET_NAMES, CellValue, SheetInput

### Community 41 - "_helpers.sql"
Cohesion: 0.38
Nodes (4): pg_temp.check_true(), pg_temp.expect_error(), t_log, t_vars

### Community 43 - "permissions.ts"
Cohesion: 0.06
Nodes (50): cmdk, AccountMenu(), AppShell(), BottomLink(), initialsOf(), isActive(), MoreGroup(), SideLink() (+42 more)

### Community 44 - "domain/dashboard.ts"
Cohesion: 0.17
Nodes (11): zod, count, countRow, DashboardMetrics, DashboardMetricsSchema, DashboardSplit, dayRange, labelCount (+3 more)

### Community 45 - "useAuth"
Cohesion: 0.10
Nodes (27): react, react-router-dom, AuthCallbackPage(), AuthLayout(), AuthLoading(), ForgotPasswordPage(), RequireAuth(), RequirePermission() (+19 more)

### Community 46 - "package.json"
Cohesion: 0.12
Nodes (16): clsx@^2.1.1, @fontsource/quicksand@^5.3.0, @radix-ui/react-dialog@^1.3.1, @radix-ui/react-popover@^1.3.1, react-hook-form@^7.92.0, @tanstack/react-query@^5.108.4, name, private (+8 more)

### Community 47 - "ReferrerDetailPage.tsx"
Cohesion: 0.09
Nodes (40): 10.3 Lists: server paging, sorting and filtering (default for every list screen), @tanstack/react-table, Data display: `ui/data-table.tsx`, `ui/timeline.tsx`, `ui/surfaces.tsx`, Badge(), EmptyState(), useLookups(), usePractice(), useReferrer() (+32 more)

### Community 50 - "referrer_history"
Cohesion: 0.12
Nodes (17): ortho_aliases, ortho_aliases_lower_alias, ortho_aliases_orthodontist, orthodontists, orthodontists_updated_at, practices, practices_updated_at, referrer_history (+9 more)

### Community 51 - "sections.tsx"
Cohesion: 0.08
Nodes (35): date-fns@^4.4.0, date-fns, CalendarDateField(), CalendarDateFieldProps, iso(), WEEKDAYS, CheckField(), CheckFieldProps (+27 more)

### Community 52 - "badges.tsx"
Cohesion: 0.13
Nodes (20): BadgeProps, toneClass, PatientIdentityProps, AGE_GROUP_LABELS, CLOSED_REASON_LABELS, Meta, OUTCOME_META, SMS_STATUS_META (+12 more)

### Community 53 - "templates.ts"
Cohesion: 0.22
Nodes (10): SmsTemplate, DEFAULT_SMS_TEMPLATES, LEGACY_TOKENS, MergeValues, normaliseValues(), renderSmsBody(), renderTemplate(), resolveToken() (+2 more)

### Community 54 - "src/import/index.ts"
Cohesion: 0.24
Nodes (10): firstScore(), IndexedReferrer, lastScore(), levenshtein(), MatchConfidence, parseReferrerText(), ReferrerMatch, ReferrerMatcher (+2 more)

### Community 55 - "parse-client.ts"
Cohesion: 0.29
Nodes (13): MasterLoad, Practice, Referrer, ReferrerHistory, ReferrerNotification, MasterSummary, ParseKind, ParseProgress (+5 more)

### Community 56 - "ReferralDetailView.tsx"
Cohesion: 0.05
Nodes (67): IconButton, DatePicker(), validate(), DatePickerProps, Checkbox(), useFieldContext(), Dialog(), DialogProps (+59 more)

### Community 57 - "check-permissions.mjs"
Cohesion: 0.09
Nodes (18): app, block(), db, grants(), grantsIn(), helpers, problems, quoted() (+10 more)

### Community 60 - "SettingsPage.tsx"
Cohesion: 0.09
Nodes (33): useAuth(), SaveBar(), SaveBarProps, Skeleton(), useRolesMatrix(), useSetRolePermissions(), useSettings(), useStaff() (+25 more)

### Community 62 - "data/hooks.ts"
Cohesion: 0.05
Nodes (39): clockListeners, clockNow, LIVE, subscribeClock(), useBatchReferrals(), useCreateBooked(), useCreatePractice(), useCreateReferral() (+31 more)

### Community 64 - "0023_registration_domains.sql"
Cohesion: 0.48
Nodes (5): api.registration_domain_add(), api.registration_domain_remove(), api.registration_domains_list(), public.registration_domains, public.registration_refusal()

### Community 66 - "Batch Actions and Permissions"
Cohesion: 0.22
Nodes (10): Bulk actions, Inline editing, Batch actions (rules), Capability matrix (before and after), Capability matrix: before and after, Data maintenance and permissions, Patient detail edits, Editing and bulk actions (InlineEdit, batch selection) (+2 more)

### Community 67 - "repository.ts"
Cohesion: 0.04
Nodes (34): useImportRows(), BatchOutcome, BatchSample, CoaxLocation, DueRow, ImportContactDraft, ImportRowSortField, ListImportRowsQuery (+26 more)

### Community 68 - "NPM Scripts"
Cohesion: 0.29
Nodes (7): scripts, build, check:permissions, dev, lint, preview, typecheck

### Community 69 - "NewReferralPage.tsx"
Cohesion: 0.06
Nodes (33): useAddAttachment(), useCreateNotification(), ACCEPTED_TYPES_LABEL_STAFF, ALLOWED_MIME, MAX_FILE_BYTES, MAX_STAGED_FILES, BookingState, CLINIC_TZ (+25 more)

### Community 70 - "normalise.ts"
Cohesion: 0.17
Nodes (22): cellText(), channelFor(), CLINIC_UTC_OFFSET, dayNoonIso(), dayStartIso(), EXCEL_EPOCH_UTC, isAffirmativeOnly(), looksLikeDate() (+14 more)

### Community 71 - "helpers.ts"
Cohesion: 0.13
Nodes (19): 11. Interaction rules, useReferralMatches(), ageInYears(), CLINIC_TZ, dedupeKey(), deriveAgeGroup(), formatAuMobile(), formatDue() (+11 more)

### Community 72 - "auth.tsx"
Cohesion: 0.11
Nodes (26): AuthContext, AuthContextValue, AuthProvider(), AuthState, AuthStatus, KNOWN_PERMISSIONS, NoAccessReason, SIGNED_OUT (+18 more)

### Community 73 - "referrer-master.ts"
Cohesion: 0.23
Nodes (15): codeKey(), hashString(), isBlankRow(), col(), edgeKey(), get(), intOf(), nameKey() (+7 more)

### Community 74 - "form.ts"
Cohesion: 0.15
Nodes (24): digitsOnly(), isAuMobile(), isAuPhone(), parseAuDate(), isoDate, publicReferralSchema, ageFromTypedDob(), buildPayload() (+16 more)

### Community 75 - "anon"
Cohesion: 0.07
Nodes (32): audit_log_immutable(), api.app_bootstrap(), api.roles_list(), api.user_link_staff(), api.user_set_role(), api.user_set_status(), api.users_list(), api.audit_list() (+24 more)

### Community 79 - "pg_temp.pubform"
Cohesion: 0.07
Nodes (14): internal.public_referral_create(), api.lookups_get(), api.lookups_update(), api.lookups_get(), api.lookups_update(), internal.public_referral_create(), public.match_referrer(), api.referral_delete() (+6 more)

### Community 81 - "sms_messages"
Cohesion: 0.29
Nodes (7): sms_messages, sms_messages_referral, sms_messages_reply, sms_messages_review, sms_messages_status, sms_messages_template, sms_messages_enquiry

### Community 82 - "0033_coax_trail.sql"
Cohesion: 0.28
Nodes (12): coax_enquiries, coax_enquiries_open_poll, coax_enquiries_referral, coax_enquiries_updated_at, coax_locations, coax_locations_one_per_clinic, coax_locations_updated_at, sms_message_events (+4 more)

### Community 83 - "set_updated_at"
Cohesion: 0.18
Nodes (12): app_settings, app_settings_updated_at, cadence_steps, cadence_steps_template, cadence_steps_updated_at, notice_templates, notice_templates_updated_at, referrers_updated_at (+4 more)

### Community 84 - "0002_auth_and_permissions.sql"
Cohesion: 0.06
Nodes (33): authorize(), current_staff_id(), guard_profile_change(), handle_new_user(), on_auth_user_created, on_auth_user_email_changed, permissions, profiles (+25 more)

### Community 85 - "Supabase: Ethos Referrals"
Cohesion: 0.24
Nodes (11): Supabase deployment step, Constraints (cadence, duplicates, copy), Evidence on hand, Apply order, Dedupe, Environment variables, Layout (migrations, seed, functions), Open issues (+3 more)

### Community 88 - "Ethos Referrals design system"
Cohesion: 0.09
Nodes (27): Ethos Referrals design system, How to build a screen checklist, Components and states, Copy rules, Drawer slide-over panel, Design system files, Layout and navigation, List filter standard (view cards) (+19 more)

### Community 90 - "audit_log"
Cohesion: 0.40
Nodes (5): audit_log, audit_log_at, audit_log_entity, audit_log_no_change, audit_log_no_truncate

### Community 92 - "clinics"
Cohesion: 0.25
Nodes (8): clinic_aliases, clinic_aliases_clinic, clinic_aliases_lower_alias, clinic_roster, clinic_roster_clinic_day, clinic_roster_orthodontist, clinics, clinics_updated_at

### Community 99 - "Shared components"
Cohesion: 0.14
Nodes (14): 9.4 Identity and safety, Actions: `ui/button.tsx`, Brand: `brand/wordmark.tsx`, Drawer: `features/queue/ReferralDrawer.tsx`, Feedback: `ui/toast.tsx`, Forms: `ui/forms.tsx`, Icons: `ui/icons.tsx`, Navigation and layout: `ui/tabs.tsx`, `ui/page-header.tsx`, `ui/split-view.tsx` (+6 more)

### Community 100 - "SendMessagesDialog.tsx"
Cohesion: 0.10
Nodes (19): useDuePlan(), BatchSelection, DuePlan, SendNowRequest, SendNowResult, SmsQuery, DuePlanSchema, RawPage (+11 more)

### Community 101 - "notices.ts"
Cohesion: 0.25
Nodes (7): NoticeTemplate, ReferrerNotificationKind, DEFAULT_NOTICE_TEMPLATES, MISSING_INFO_OPTIONS, NOTICE_KIND_LABELS, NOTICE_TOKENS, NoticeToken

### Community 104 - "ReferForm"
Cohesion: 0.09
Nodes (23): router, Choice, Choices, EMPTY, useChoices(), PublicReferralPayload, PublicButton(), EMPTY_FORM (+15 more)

### Community 105 - "Colour tokens (palette v2)"
Cohesion: 0.29
Nodes (7): Dark colour tokens, Light colour tokens, Colour tokens (palette v2), Interaction rules, Status palette, Accessibility and inclusion, Status and identity (badges, PatientIdentity, StepTracker)

### Community 106 - "Button"
Cohesion: 0.09
Nodes (41): Button, columnLabel(), DataTable(), DataTableProps, Density, describeSort(), hasAccessor(), headerWidth() (+33 more)

### Community 107 - "imports.ts"
Cohesion: 0.08
Nodes (21): MasterLoadCounts, StageImportRow, ChunkSchema, imports, loadMasterPart(), MasterChunkSchema, MasterFinishSchema, retry() (+13 more)

### Community 109 - "phase3f_master.test.sql"
Cohesion: 0.47
Nodes (4): pg_temp.mid(), pg_temp.mlast(), t_ids, t_mres

### Community 111 - "public.sms_messages"
Cohesion: 0.11
Nodes (17): api.sms_link_inbound(), api.sms_resend(), api.sms_resolve_review(), api.sms_send(), public.cadence_template_key(), public.queue_cadence_sms(), public.render_sms_body(), api.batch_run() (+9 more)

### Community 114 - "import_rows"
Cohesion: 0.29
Nodes (7): import_rows, import_rows_batch_sheet_row, import_rows_referral, import_rows_row_hash, import_rows_applied_hash, import_rows_batch_key, import_rows_batch_seq

### Community 116 - "phase3e_import.test.sql"
Cohesion: 0.38
Nodes (4): pg_temp.icall(), pg_temp.iid(), t_chunk, t_ids

## Ambiguous Edges - Review These
- `Light colour tokens` → `Brand commitments`  [AMBIGUOUS]
  DESIGN.md · relation: conceptually_related_to
- `Drawer slide-over panel` → `ReferralDrawer`  [AMBIGUOUS]
  src/components/README.md · relation: conceptually_related_to

## Knowledge Gaps
- **19 isolated node(s):** `Dark colour tokens`, `Checks before go live`, `Rollback`, `Capabilities in the prototype`, `Product purpose` (+14 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 849 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **27 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `react` connect `useAuth` to `TodayPage.tsx`, `cn`, `dependencies`, `notifyError`, `DashboardPage.tsx`, `ReferralsWorkspace.tsx`, `BatchDialog.tsx`, `SmsComposerDialog.tsx`, `ReferrerPanel.tsx`, `domain/index.ts`, `Button`, `permissions.ts`, `package.json`, `ReferrerDetailPage.tsx`, `sections.tsx`, `badges.tsx`, `ReferralDetailView.tsx`, `SettingsPage.tsx`, `data/hooks.ts`, `repository.ts`, `NewReferralPage.tsx`, `auth.tsx`, `SendMessagesDialog.tsx`, `ReferForm`, `Button`?**
  _High betweenness centrality (0.057) - this node is a cross-community bridge._
- **What connects `Dark colour tokens`, `Checks before go live`, `Rollback` to the rest of the system?**
  _19 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `public.referrals` be split into smaller, more focused modules?**
  _Cohesion score 0.06765327695560254 - nodes in this community are weakly interconnected._
- **Why does `Design system: Ethos Referrals` connect `Design system: Ethos Referrals` to `TodayPage.tsx`, `helpers.ts`, `notifyError`, `ReferrerDetailPage.tsx`, `ReferralsWorkspace.tsx`, `Ethos Referrals design system`?**
  _High betweenness centrality (0.024) - this node is a cross-community bridge._
- **Should `TodayPage.tsx` be split into smaller, more focused modules?**
  _Cohesion score 0.056051587301587304 - nodes in this community are weakly interconnected._

### Low-confidence Hints
_AMBIGUOUS edges — the extractor was unsure. Verify before acting on these._

- **What is the exact relationship between `Light colour tokens` and `Brand commitments`?**
  _Edge tagged AMBIGUOUS (relation: conceptually_related_to) - confidence is low._
- **What is the exact relationship between `Drawer slide-over panel` and `ReferralDrawer`?**
  _Edge tagged AMBIGUOUS (relation: conceptually_related_to) - confidence is low._