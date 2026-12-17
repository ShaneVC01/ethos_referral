# Graph Report - referral  (2026-12-14)

## Corpus Check
- 250 files · ~256,453 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 9 file(s) not represented in the graph (top: (none) 6, .example 1, .jsonc 1)

## Summary
- 2665 nodes · 7172 edges · 125 communities (94 shown, 31 thin omitted)
- Extraction: 99% EXTRACTED · 1% INFERRED · 0% AMBIGUOUS · INFERRED: 86 edges (avg confidence: 0.91)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `eda3e873`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- public.referrals
- TodayPage.tsx
- 0001_schema.sql
- ReferralDetailView.tsx
- check-role-grid.ts
- entities.ts
- 0038_merge_staff_into_profiles.sql
- 0034_coax_functions.sql
- dependencies
- api.referrals_link_referrers
- referrals.ts
- parse-client.ts
- sonner
- supabase/index.ts
- ReferrerRepository
- Queries, paging and the 1,000 row limit
- api.dashboard_metrics
- Queue Model
- DashboardPage.tsx
- 0007_referrers_practices_notices.sql
- api.batch_run
- ReferralsWorkspace.tsx
- Lint Tooling
- react
- TemplatesTab.tsx
- coax.ts
- supabase/dashboard.ts
- SmsComposerDialog.tsx
- public.referrers
- vite.config.ts
- ImportRepository
- tracker.ts
- TypeScript Config
- Design system: Ethos Referrals
- notifyError
- button.tsx
- Product Brand and Safety
- ImportPage.tsx
- Referral
- Referral Repository
- StaffRole
- form.ts
- referrer-master.ts
- permissions.ts
- AppShell.tsx
- badges.tsx
- package.json
- ReferrerDetailPage.tsx
- public.referrals
- zod
- referrer_history
- fields.tsx
- enums.ts
- templates.ts
- src/import/index.ts
- src/import/index.ts
- forms.tsx
- check-permissions.mjs
- LookupRepository
- v_statuses
- TemplatesTab.tsx
- domain/index.ts
- ReferrerForm.tsx
- SmsRepository
- Colour tokens (palette v2)
- @hookform/resolvers
- Batch Actions and Permissions
- data/hooks.ts
- NPM Scripts
- NewReferralPage.tsx
- normalise.ts
- data/hooks.ts
- auth.tsx
- 0006_lookups_staff_settings.sql
- anon
- Vite Env Types
- api.role_permissions_set
- sms_messages
- 0033_coax_trail.sql
- set_updated_at
- 0002_auth_and_permissions.sql
- Supabase: Ethos Referrals
- Shared components inventory
- contract.ts
- audit_log
- next_reference_number
- clinics
- api.role_permissions_set
- referrers
- phase2d_checks.test.sql
- Shared components
- SendMessagesDialog.tsx
- NoticeEmailDialog.tsx
- ReferForm
- Ethos Referrals design system
- Button
- imports.ts
- phase3f_master.test.sql
- public.sms_messages
- phase2b_referrers.test.sql
- import_rows
- pg_temp.ref_input
- phase3e_import.test.sql
- internal.public_referral_create
- phase3o_coax.test.sql
- api.sms_queue_due
- phase3k_clinics_orthodontists_master.test.sql
- utils.ts
- Supabase: Ethos Referrals
- CommandPalette.tsx
- api.referral_delete
- @radix-ui/react-tabs
- xlsx

## God Nodes (most connected - your core abstractions)
1. `Button` - 102 edges
2. `cn()` - 80 edges
3. `react` - 80 edges
4. `notifyError()` - 66 edges
5. `ReferralDetailView()` - 63 edges
6. `Field()` - 61 edges
7. `notifySuccess()` - 60 edges
8. `TodayPage()` - 57 edges
9. `Input` - 56 edges
10. `ReferralsWorkspace()` - 54 edges

## Surprising Connections (you probably didn't know these)
- `10.2 Patterns: summary cards, pill filters and tabs` --references--> `ViewCards()`  [INFERRED]
  DESIGN.md → src/components/ui/view-cards.tsx
- `Queries, paging and the 1,000 row limit` --references--> `ReferralSortField`  [INFERRED]
  supabase/README.md → src/data/repository.ts
- `Supabase CLI access` --references--> `Referral`  [INFERRED]
  CLAUDE.md → src/domain/entities.ts
- `11. Interaction rules` --references--> `showUndoToast()`  [INFERRED]
  DESIGN.md → src/components/ui/toast.tsx
- `14. How to build a screen` --references--> `showUndoToast()`  [INFERRED]
  DESIGN.md → src/components/ui/toast.tsx

## Import Cycles
- None detected.

## Hyperedges (group relationships)
- **Public form isolation from the staff app and data** — docs_deploy_public_form, design_public_form, supabase_readme_security_model, product_platform_web [INFERRED 0.85]
- **Capability map enforced in UI, mock repository and database** — product_data_maintenance_and_permissions, product_capability_matrix, supabase_readme_permissions, supabase_readme_security_model [INFERRED 0.95]
- **Server paging pattern across design, data layer and components** — design_server_paging, supabase_readme_queries_paging_and_the_1_000_row_limit, src_components_readme_data_display, design_build_screen_checklist [INFERRED 0.95]

## Communities (125 total, 31 thin omitted)

### Community 0 - "public.referrals"
Cohesion: 0.08
Nodes (15): api.attachment_add(), api.attachments_list(), api.contact_log(), api.referral_get(), api.referral_set_age_group(), api.referral_set_urgent(), api.referrer_referrals(), public.apply_contact_log() (+7 more)

### Community 1 - "TodayPage.tsx"
Cohesion: 0.05
Nodes (68): 10.4 Bulk actions (selection and the batch bar), Editing: `ui/inline-edit.tsx`, `ui/batch-selection.tsx`, BatchBar(), BatchBarProps, PageSelectCheckbox(), RowSelectCheckbox(), SelectionApi, SelectionContext (+60 more)

### Community 2 - "0001_schema.sql"
Cohesion: 0.13
Nodes (31): attachments, attachments_referral, attachments_uploaded_by, contact_attempts, contact_attempts_referral, contact_attempts_sms, contact_attempts_staff_at, import_batches (+23 more)

### Community 3 - "ReferralDetailView.tsx"
Cohesion: 0.07
Nodes (60): Monogram(), Wordmark(), IconButton, Checkbox(), Field(), RadioGroup(), Textarea, hasInlineEdit() (+52 more)

### Community 4 - "check-role-grid.ts"
Cohesion: 0.18
Nodes (8): catalogue, off, on, unchanged, PermissionInfo, sameSet(), togglePermission(), drop()

### Community 5 - "entities.ts"
Cohesion: 0.04
Nodes (52): Bootstrap, AppSettings, AppSettingsSchema, AppUser, AppUserSchema, AppUserStatus, AppUserStatusSchema, Attachment (+44 more)

### Community 6 - "0038_merge_staff_into_profiles.sql"
Cohesion: 0.10
Nodes (21): api.app_bootstrap(), api.staff_list(), api.user_set_role(), api.user_set_status(), api.users_create(), api.users_list(), api.users_update(), on_auth_user_confirmed (+13 more)

### Community 7 - "0034_coax_functions.sql"
Cohesion: 0.08
Nodes (20): sms_message_events_immutable(), api.coax_location_confirm(), api.coax_locations_list(), internal.coax_clinics_for_match(), internal.coax_locations_upsert(), internal.coax_poll_apply(), internal.coax_poll_targets(), internal.coax_resolve_location() (+12 more)

### Community 8 - "dependencies"
Cohesion: 0.07
Nodes (29): dependencies, date-fns@^4.4.0, @fontsource/montserrat@^5.3.0, lucide-react@^1.80.0, @radix-ui/react-checkbox@^1.4.1, @radix-ui/react-dialog@^1.3.1, @radix-ui/react-popover@^1.3.1, @radix-ui/react-radio-group@^1.5.1 (+21 more)

### Community 9 - "api.referrals_link_referrers"
Cohesion: 0.26
Nodes (3): api.referrals_link_referrers(), api.referrals_link_referrers(), api.referrals_link_referrers()

### Community 10 - "referrals.ts"
Cohesion: 0.08
Nodes (21): CoaxLocationPage, ContactRepository, Page, QueuePage, ReferralFilterQuery, ReferralQuery, AttachmentListSchema, BatchResultSchema (+13 more)

### Community 11 - "parse-client.ts"
Cohesion: 0.36
Nodes (11): MasterLoad, Practice, Referrer, ReferrerHistory, ReferrerNotification, MasterSummary, NoticeEmailDialogProps, ReferrerMasterResult (+3 more)

### Community 13 - "supabase/index.ts"
Cohesion: 0.06
Nodes (25): queryKeys, data, DataRepository, Lookups, RegistrationDomain, UserQuery, createSupabaseRepository(), listUsers() (+17 more)

### Community 15 - "Queries, paging and the 1,000 row limit"
Cohesion: 0.25
Nodes (7): 10.3 Lists: server paging, sorting and filtering (default for every list screen), Data display: `ui/data-table.tsx`, `ui/timeline.tsx`, `ui/surfaces.tsx`, NoticeRow, ReferralRow, ReferrerRow, SmsRow, Queries, paging and the 1,000 row limit

### Community 16 - "api.dashboard_metrics"
Cohesion: 0.17
Nodes (4): api.contacts_list(), api.contacts_list_all(), public.queue_items(), api.dashboard_metrics()

### Community 17 - "Queue Model"
Cohesion: 0.08
Nodes (38): CLOSED_STATUSES, DEFAULT_CADENCE, isOpenStatus(), NextAction, nextAction(), stepDueAt(), TRACKER_STAGE_LABELS, trackerStageIndex() (+30 more)

### Community 18 - "DashboardPage.tsx"
Cohesion: 0.08
Nodes (43): DashboardQuery, CLINIC_TZ, BarItem, BarList(), ChartTable, Heatmap(), LineChart(), pathFor() (+35 more)

### Community 19 - "0007_referrers_practices_notices.sql"
Cohesion: 0.07
Nodes (19): api.notice_create(), api.notices_list(), api.notices_page(), api.practice_create(), api.practice_get(), api.practice_update(), api.practices_list(), api.practices_search() (+11 more)

### Community 20 - "api.batch_run"
Cohesion: 0.15
Nodes (4): internal.public_referral_create(), api.batch_run(), internal.public_referral_create(), internal.sms_claim_row()

### Community 21 - "ReferralsWorkspace.tsx"
Cohesion: 0.07
Nodes (38): StatusBadge(), PatientIdentity(), formatAuDate(), COLUMNS, EMPTY_FILTERS, Filters, NextActionText(), PatientCell() (+30 more)

### Community 22 - "Lint Tooling"
Cohesion: 0.09
Nodes (25): devDependencies, eslint@^9.39.5, @eslint/js@^9.39.5, eslint-plugin-react-hooks@^5.2.0, eslint-plugin-react-refresh@^0.5.8, globals@^17.14.0, tailwindcss@^4.3.5, tsx@^4.23.15 (+17 more)

### Community 23 - "react"
Cohesion: 0.08
Nodes (38): react, react-router-dom, useAuth(), AuthCallbackPage(), AuthLayout(), AuthLoading(), ForgotPasswordPage(), submit() (+30 more)

### Community 24 - "TemplatesTab.tsx"
Cohesion: 0.17
Nodes (16): useSaveTemplate(), ALLOWED, countSms(), MERGE_FIELDS, renderPreview(), SmsCount, unknownFields(), Draft (+8 more)

### Community 25 - "coax.ts"
Cohesion: 0.06
Nodes (51): Enquiry, Target, CoaxEvent, isoDate, MAGIC, Payload, publicReferralSchema, constantTimeEquals() (+43 more)

### Community 27 - "SmsComposerDialog.tsx"
Cohesion: 0.14
Nodes (12): useSendNow(), SendMessagesDialog(), patchRow(), run(), CoaxRenderContext, coaxVariants(), defaultCoaxKey(), renderCoaxBody() (+4 more)

### Community 28 - "public.referrers"
Cohesion: 0.11
Nodes (22): api.lookups_get(), api.lookups_update(), api.referrer_create(), api.referrer_history_page(), public.referrer_validate(), api.referral_create_booked(), api.referral_possible_duplicates(), api.referral_update_details() (+14 more)

### Community 29 - "vite.config.ts"
Cohesion: 0.20
Nodes (8): @tailwindcss/vite@^4.3.5, vite@^6.4.6, vite-plugin-pwa@^2.0.0, @vitejs/plugin-react@^4.7.0, @tailwindcss/vite, vite, vite-plugin-pwa, @vitejs/plugin-react

### Community 31 - "tracker.ts"
Cohesion: 0.12
Nodes (28): Clinic, ClinicAlias, NewReferral, OrthoAlias, Orthodontist, Staff, ContactChannel, ContactOutcome (+20 more)

### Community 32 - "TypeScript Config"
Cohesion: 0.09
Nodes (21): compilerOptions, allowImportingTsExtensions, baseUrl, isolatedModules, jsx, lib, module, moduleResolution (+13 more)

### Community 33 - "Design system: Ethos Referrals"
Cohesion: 0.09
Nodes (22): 10.2 Patterns: summary cards, pill filters and tabs, 10.5 Inline editing (record fields), 12. Public referral form (`refer.html`), 13. Copy rules, 14. How to build a screen, 15. Files, 1. Direction, 2.1 Light (default) (+14 more)

### Community 34 - "notifyError"
Cohesion: 0.06
Nodes (53): 10.1 State copy, 10. Components and states, notifyError(), notifySuccess(), showUndoToast(), useAddRegistrationDomain(), useCoaxLocations(), useConfirmCoaxLocation() (+45 more)

### Community 35 - "button.tsx"
Cohesion: 0.28
Nodes (8): ButtonProps, ButtonSize, ButtonVariant, IconButtonProps, sizes, variants, UiIconName, EmptyStateProps

### Community 36 - "Product Brand and Safety"
Cohesion: 0.14
Nodes (17): Icons (Lucide), Identity and safety, Ethos Referrals product, Accessibility and Inclusion, Capabilities in the prototype, Capabilities and Constraints, Evidence on Hand, Operating context (+9 more)

### Community 37 - "ImportPage.tsx"
Cohesion: 0.06
Nodes (38): Badge(), useImportBatches(), useImportRows(), useLinkReferrers(), useRollbackImport(), useStageImport(), ImportRowSortField, ListImportRowsQuery (+30 more)

### Community 38 - "Referral"
Cohesion: 0.25
Nodes (7): graphify, Supabase CLI access, Referral, SmsMessage, TodayItem, ReferralDetailViewProps, ReferralDrawerProps

### Community 41 - "form.ts"
Cohesion: 0.10
Nodes (33): 11. Interaction rules, 9.4 Identity and safety, Status and identity: `ui/badges.tsx`, `ui/patient-identity.tsx`, `ui/step-tracker.tsx`, useReferralMatches(), ageInYears(), dedupeKey(), deriveAgeGroup(), digitsOnly() (+25 more)

### Community 42 - "referrer-master.ts"
Cohesion: 0.21
Nodes (19): cellText(), codeKey(), hashString(), headerKey(), isBlankRow(), parsePhoneCell(), rowHash(), col() (+11 more)

### Community 43 - "permissions.ts"
Cohesion: 0.13
Nodes (19): CommandPaletteProps, NAV_GROUPS, NAV_ITEMS, navForUser(), NavGroup, NavItem, AGENT, canDo() (+11 more)

### Community 44 - "AppShell.tsx"
Cohesion: 0.23
Nodes (13): AccountMenu(), AppShell(), BottomLink(), initialsOf(), isActive(), MoreGroup(), SideLink(), EVENTS (+5 more)

### Community 45 - "badges.tsx"
Cohesion: 0.14
Nodes (18): BadgeProps, toneClass, UrgentBadge(), PatientIdentityProps, AGE_GROUP_LABELS, CLOSED_REASON_LABELS, Meta, OUTCOME_META (+10 more)

### Community 46 - "package.json"
Cohesion: 0.11
Nodes (18): clsx@^2.1.1, @fontsource/figtree@^5.3.0, @fontsource/quicksand@^5.3.0, @radix-ui/react-slot@^1.5.0, react-dom@^18.3.1, recharts@^3.11.1, @tanstack/react-query@^5.108.4, name (+10 more)

### Community 47 - "ReferrerDetailPage.tsx"
Cohesion: 0.05
Nodes (77): @tanstack/react-table, columnLabel(), DataTable(), DataTableProps, Density, describeSort(), hasAccessor(), headerWidth() (+69 more)

### Community 49 - "zod"
Cohesion: 0.15
Nodes (12): zod@^3.25.76, zod, count, countRow, DashboardMetrics, DashboardMetricsSchema, DashboardSplit, dayRange (+4 more)

### Community 50 - "referrer_history"
Cohesion: 0.20
Nodes (10): ortho_aliases, ortho_aliases_lower_alias, ortho_aliases_orthodontist, orthodontists, orthodontists_updated_at, referrer_history, referrer_history_clinic, referrer_history_orthodontist (+2 more)

### Community 51 - "fields.tsx"
Cohesion: 0.09
Nodes (34): date-fns, CalendarDateField(), CalendarDateFieldProps, iso(), WEEKDAYS, CheckField(), CheckFieldProps, ChoiceGroup() (+26 more)

### Community 52 - "enums.ts"
Cohesion: 0.07
Nodes (27): NoticeTemplate, AGE_GROUPS, AUDIT_ACTIONS, AuditAction, CADENCE_STEPS, CadenceStep, CLOSED_REASONS, CONTACT_CHANNELS (+19 more)

### Community 53 - "templates.ts"
Cohesion: 0.22
Nodes (10): SmsTemplate, DEFAULT_SMS_TEMPLATES, LEGACY_TOKENS, MergeValues, normaliseValues(), renderSmsBody(), renderTemplate(), resolveToken() (+2 more)

### Community 54 - "src/import/index.ts"
Cohesion: 0.18
Nodes (14): matchNames(), normaliseName(), possibleDuplicates(), nameKey(), firstScore(), IndexedReferrer, lastScore(), levenshtein() (+6 more)

### Community 55 - "src/import/index.ts"
Cohesion: 0.19
Nodes (12): scope, ParseOutput, WorkerIn, WorkerOut, REFERRER_MASTER_SHEET_NAMES, TRACKER_SHEET_NAMES, assignKeys(), buildPlan() (+4 more)

### Community 56 - "forms.tsx"
Cohesion: 0.09
Nodes (30): DatePicker(), validate(), DatePickerProps, CheckboxProps, FieldContext, FieldContextValue, FieldProps, Input (+22 more)

### Community 57 - "check-permissions.mjs"
Cohesion: 0.09
Nodes (18): app, block(), db, grants(), grantsIn(), helpers, problems, quoted() (+10 more)

### Community 60 - "TemplatesTab.tsx"
Cohesion: 0.09
Nodes (29): SaveBar(), SaveBarProps, Skeleton(), useRolesMatrix(), useSetRolePermissions(), useSettings(), useSmsTemplates(), useUpdateSettings() (+21 more)

### Community 61 - "domain/index.ts"
Cohesion: 0.24
Nodes (8): DOMAIN_ICON, ICONS, PageHeaderProps, StepTracker(), StepTrackerProps, TimelineItem, toneText, IconKey

### Community 62 - "ReferrerForm.tsx"
Cohesion: 0.07
Nodes (36): Combobox(), choose(), onKeyDown(), ComboboxOption, ComboboxProps, controlClass, KeyValue(), useCreatePractice() (+28 more)

### Community 64 - "Colour tokens (palette v2)"
Cohesion: 0.29
Nodes (7): Dark colour tokens, Light colour tokens, Colour tokens (palette v2), Interaction rules, Status palette, Accessibility and inclusion, Status and identity (badges, PatientIdentity, StepTracker)

### Community 66 - "Batch Actions and Permissions"
Cohesion: 0.22
Nodes (10): Bulk actions, Inline editing, Batch actions (rules), Capability matrix (before and after), Capability matrix: before and after, Data maintenance and permissions, Patient detail edits, Editing and bulk actions (InlineEdit, batch selection) (+2 more)

### Community 67 - "data/hooks.ts"
Cohesion: 0.05
Nodes (31): AuditRepository, BatchOutcome, BatchParams, BatchRequest, BatchSample, BatchSkip, BookedAtReceipt, ChangeStatusInput (+23 more)

### Community 68 - "NPM Scripts"
Cohesion: 0.29
Nodes (7): scripts, build, check:permissions, dev, lint, preview, typecheck

### Community 69 - "NewReferralPage.tsx"
Cohesion: 0.07
Nodes (33): useCreateNotification(), useStaff(), ACCEPTED_TYPES_LABEL_STAFF, ALLOWED_MIME, MAX_FILE_BYTES, MAX_STAGED_FILES, BookingState, CLINIC_TZ (+25 more)

### Community 70 - "normalise.ts"
Cohesion: 0.16
Nodes (19): channelFor(), CLINIC_UTC_OFFSET, dayNoonIso(), dayStartIso(), EXCEL_EPOCH_UTC, isAffirmativeOnly(), looksLikeDate(), OUTCOME_RULES (+11 more)

### Community 71 - "data/hooks.ts"
Cohesion: 0.05
Nodes (20): ROLE_LABELS, clockListeners, clockNow, LIVE, subscribeClock(), useCommitImport(), useCommitMaster(), useCreateBooked() (+12 more)

### Community 72 - "auth.tsx"
Cohesion: 0.14
Nodes (15): AuthContext, AuthContextValue, AuthProvider(), AuthState, AuthStatus, KNOWN_PERMISSIONS, NoAccessReason, SIGNED_OUT (+7 more)

### Community 73 - "0006_lookups_staff_settings.sql"
Cohesion: 0.21
Nodes (10): api.settings_get(), api.settings_update(), api.staff_create(), audit_log_entity_id, cadence_steps_recalc, public.step_due_at(), public.cadence_template_key(), public.messaging_enabled() (+2 more)

### Community 75 - "anon"
Cohesion: 0.09
Nodes (31): audit_log_immutable(), api.roles_list(), api.user_set_status(), api.audit_list(), api.sms_template_save(), api.sms_templates_list(), api.staff_list(), api.staff_update() (+23 more)

### Community 79 - "api.role_permissions_set"
Cohesion: 0.19
Nodes (8): api.lookups_get(), api.lookups_update(), api.lookups_get(), api.lookups_update(), internal.public_referral_create(), public.match_referrer(), api.lookups_get(), api.role_permissions_set()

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
Cohesion: 0.07
Nodes (25): authorize(), current_staff_id(), guard_profile_change(), handle_new_user(), make_unique_initials(), on_auth_user_created, on_auth_user_email_changed, permissions (+17 more)

### Community 85 - "Supabase: Ethos Referrals"
Cohesion: 0.18
Nodes (13): Public referral form (refer.html), 1. Staff app (`referrals.`), 2. Public referral form (`refer.`), 3. Supabase (once the adapter is live), 4. Checks before go live, Checks before go live, Deploying Ethos Referrals, Public referral form deployment (refer hostname) (+5 more)

### Community 88 - "Shared components inventory"
Cohesion: 0.18
Nodes (11): Components and states, Shared components inventory, Actions (Button, IconButton), Brand (Wordmark, Monogram), Conventions, ReferralDrawer, Feedback (toasts), Forms (Field, Input, Select, Checkbox, RadioGroup) (+3 more)

### Community 89 - "contract.ts"
Cohesion: 0.31
Nodes (8): isoDate, publicReferralSchema, ACCEPTED_FILE_TYPES, ATTACHMENT_KINDS, MAX_FILE_BYTES, MAX_FILES, NEAREST_CLINIC, NEXT_AVAILABLE_ORTHO

### Community 90 - "audit_log"
Cohesion: 0.40
Nodes (5): audit_log, audit_log_at, audit_log_entity, audit_log_no_change, audit_log_no_truncate

### Community 92 - "clinics"
Cohesion: 0.25
Nodes (8): clinic_aliases, clinic_aliases_clinic, clinic_aliases_lower_alias, clinic_roster, clinic_roster_clinic_day, clinic_roster_orthodontist, clinics, clinics_updated_at

### Community 96 - "api.role_permissions_set"
Cohesion: 0.13
Nodes (9): api.app_bootstrap(), api.user_link_staff(), api.user_set_role(), api.users_list(), public.write_audit_many(), api.role_permissions_set(), api.roles_matrix(), permissions_grant_admin (+1 more)

### Community 97 - "referrers"
Cohesion: 0.25
Nodes (8): practices, practices_updated_at, referrers, referrers_name, referrers_practice, referrers_primary_clinic, referrers_primary_orthodontist, practices_name_postcode_norm

### Community 99 - "Shared components"
Cohesion: 0.18
Nodes (11): Actions: `ui/button.tsx`, Brand: `brand/wordmark.tsx`, Drawer: `features/queue/ReferralDrawer.tsx`, Feedback: `ui/toast.tsx`, Forms: `ui/forms.tsx`, Icons: `ui/icons.tsx`, Navigation and layout: `ui/tabs.tsx`, `ui/page-header.tsx`, `ui/split-view.tsx`, Overlays: `ui/overlays.tsx` (+3 more)

### Community 100 - "SendMessagesDialog.tsx"
Cohesion: 0.10
Nodes (18): useDuePlan(), DuePlan, SendNowRequest, SendNowResult, SmsQuery, DuePlanSchema, RawPage, sendNow() (+10 more)

### Community 101 - "NoticeEmailDialog.tsx"
Cohesion: 0.29
Nodes (10): useUpdateNotification(), formatDateTime(), mailtoHref(), missingItemsText(), NOTICE_KIND_LABELS, noticeTemplatesOf(), renderNotice(), unresolvedNoticeFields() (+2 more)

### Community 104 - "ReferForm"
Cohesion: 0.09
Nodes (23): router, Choice, Choices, EMPTY, useChoices(), PublicReferralPayload, PublicButton(), EMPTY_FORM (+15 more)

### Community 105 - "Ethos Referrals design system"
Cohesion: 0.14
Nodes (16): Ethos Referrals design system, How to build a screen checklist, Copy rules, Drawer slide-over panel, Design system files, Layout and navigation, List filter standard (view cards), Motion (+8 more)

### Community 106 - "Button"
Cohesion: 0.09
Nodes (26): 8. Status palette, MetaBadge(), OutcomeBadge(), SmsStatusBadge(), Button, useLinkInbound(), useReferrals(), useResendSms() (+18 more)

### Community 107 - "imports.ts"
Cohesion: 0.08
Nodes (21): MasterLoadCounts, StageImportRow, ChunkSchema, imports, loadMasterPart(), MasterChunkSchema, MasterFinishSchema, retry() (+13 more)

### Community 109 - "phase3f_master.test.sql"
Cohesion: 0.47
Nodes (4): pg_temp.mid(), pg_temp.mlast(), t_ids, t_mres

### Community 111 - "public.sms_messages"
Cohesion: 0.12
Nodes (16): public.apply_status_change(), api.sms_link_inbound(), api.sms_resend(), api.sms_resolve_review(), api.sms_send(), public.queue_cadence_sms(), api.batch_run(), api.referrals_export_csv() (+8 more)

### Community 114 - "import_rows"
Cohesion: 0.29
Nodes (7): import_rows, import_rows_batch_sheet_row, import_rows_referral, import_rows_row_hash, import_rows_applied_hash, import_rows_batch_key, import_rows_batch_seq

### Community 115 - "pg_temp.ref_input"
Cohesion: 0.10
Nodes (12): pg_temp.ref_input(), t_ids, pg_temp.qref(), t_ids, pg_temp.tref(), t_ids, pg_temp.agent_has(), pg_temp.dcand() (+4 more)

### Community 116 - "phase3e_import.test.sql"
Cohesion: 0.38
Nodes (4): pg_temp.icall(), pg_temp.iid(), t_chunk, t_ids

### Community 117 - "internal.public_referral_create"
Cohesion: 0.24
Nodes (4): internal.public_referral_create(), public.claim_profile(), public.write_audit(), public.write_audit_many()

### Community 120 - "phase3k_clinics_orthodontists_master.test.sql"
Cohesion: 0.33
Nodes (3): pg_temp.prac(), t_dated, t_short

### Community 123 - "utils.ts"
Cohesion: 0.21
Nodes (9): KPI_NUMBER_TONE, KpiCard(), KpiCardProps, SoftTone, ICON_TONE, PillFilterProps, SplitView(), SplitViewProps (+1 more)

### Community 124 - "Supabase: Ethos Referrals"
Cohesion: 0.27
Nodes (10): Supabase deployment step, Constraints (cadence, duplicates, copy), Evidence on hand, Apply order, Dedupe, Environment variables, Layout (migrations, seed, functions), Open issues (+2 more)

### Community 125 - "CommandPalette.tsx"
Cohesion: 0.36
Nodes (5): cmdk@^1.1.1, cmdk, CommandPalette(), PaletteReferralResults(), PaletteReferralResultsProps

### Community 128 - "api.referral_delete"
Cohesion: 0.14
Nodes (5): api.referral_delete(), pg_temp.mk(), pg_temp.tid(), pg_temp.timed(), t_ids

## Ambiguous Edges - Review These
- `Light colour tokens` → `Brand commitments`  [AMBIGUOUS]
  DESIGN.md · relation: conceptually_related_to
- `Drawer slide-over panel` → `ReferralDrawer`  [AMBIGUOUS]
  src/components/README.md · relation: conceptually_related_to

## Knowledge Gaps
- **19 isolated node(s):** `Dark colour tokens`, `Motion`, `Page structure`, `Shape, borders and elevation`, `Spacing, density and sizes` (+14 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 873 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **31 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `react` connect `react` to `TodayPage.tsx`, `ReferralDetailView.tsx`, `dependencies`, `DashboardPage.tsx`, `ReferralsWorkspace.tsx`, `TemplatesTab.tsx`, `SmsComposerDialog.tsx`, `notifyError`, `button.tsx`, `ImportPage.tsx`, `AppShell.tsx`, `badges.tsx`, `package.json`, `ReferrerDetailPage.tsx`, `fields.tsx`, `forms.tsx`, `TemplatesTab.tsx`, `domain/index.ts`, `ReferrerForm.tsx`, `NewReferralPage.tsx`, `data/hooks.ts`, `auth.tsx`, `SendMessagesDialog.tsx`, `NoticeEmailDialog.tsx`, `ReferForm`, `Button`, `utils.ts`, `CommandPalette.tsx`?**
  _High betweenness centrality (0.052) - this node is a cross-community bridge._
- **What connects `Dark colour tokens`, `Motion`, `Page structure` to the rest of the system?**
  _19 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `public.referrals` be split into smaller, more focused modules?**
  _Cohesion score 0.07557354925775979 - nodes in this community are weakly interconnected._
- **Why does `Queries, paging and the 1,000 row limit` connect `Queries, paging and the 1,000 row limit` to `Ethos Referrals design system`, `Supabase: Ethos Referrals`, `ReferrerDetailPage.tsx`?**
  _High betweenness centrality (0.025) - this node is a cross-community bridge._
- **Should `TodayPage.tsx` be split into smaller, more focused modules?**
  _Cohesion score 0.04847937368262571 - nodes in this community are weakly interconnected._

### Low-confidence Hints
_AMBIGUOUS edges — the extractor was unsure. Verify before acting on these._

- **What is the exact relationship between `Light colour tokens` and `Brand commitments`?**
  _Edge tagged AMBIGUOUS (relation: conceptually_related_to) - confidence is low._
- **What is the exact relationship between `Drawer slide-over panel` and `ReferralDrawer`?**
  _Edge tagged AMBIGUOUS (relation: conceptually_related_to) - confidence is low._