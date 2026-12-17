# Graph Report - referral  (2026-12-17)

## Corpus Check
- 286 files · ~298,022 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 8 file(s) not represented in the graph (top: (none) 6, .example 1, .jsonc 1)

## Summary
- 2758 nodes · 7598 edges · 127 communities (98 shown, 29 thin omitted)
- Extraction: 99% EXTRACTED · 1% INFERRED · 0% AMBIGUOUS · INFERRED: 86 edges (avg confidence: 0.91)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `eda3e873`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- public.referrals
- ReferralDetailView.tsx
- 0001_schema.sql
- queue-model.ts
- Button
- pg_temp.ref_input
- api.users_list
- public.sms_messages
- data/hooks.ts
- TemplatesTab.tsx
- referrals.ts
- sections.tsx
- 0015_import.sql
- supabase/index.ts
- ReferrerRepository
- UserRepository
- import/types.ts
- 0007_referrers_practices_notices.sql
- DashboardPage.tsx
- TodayPage.tsx
- auth.tsx
- referrer-master.ts
- Lint Tooling
- button.tsx
- RolesTab.tsx
- coax.ts
- package.json
- domain/index.ts
- _helpers.sql
- public.app_settings
- Deploying Ethos Referrals
- BatchDialog.tsx
- TypeScript Config
- Design system: Ethos Referrals
- notifyError
- LookupsTab.tsx
- Product Brand and Safety
- ImportPage.tsx
- public.referrers
- ReferralRepository
- api.dashboard_metrics
- api.queue_page
- entities.ts
- api.user_delete
- ImportReview.tsx
- ReferrerDetailPage.tsx
- dependencies
- SettingsPage.tsx
- form.ts
- Colour tokens (palette v2)
- referrer_history
- ReferralsWorkspace.tsx
- domain/dashboard.ts
- queue-hooks.ts
- src/import/index.ts
- phase3k_clinics_orthodontists_master.test.sql
- Supabase: Ethos Referrals
- check-permissions.mjs
- phase4b_timeline.test.sql
- enums.ts
- permissions.ts
- PatientDetailsPanel.tsx
- phase4c_queue_filters.test.sql
- SmsRepository
- cadence.ts
- phase4d_inbox_read.test.sql
- Batch Actions and Permissions
- repository.ts
- NPM Scripts
- NewReferralPage.tsx
- ReferForm.tsx
- phase4f_user_delete.test.sql
- Field
- vite.config.ts
- public.staff
- public.app_settings
- SendMessagesDialog.tsx
- Vite Env Types
- ReferralFormPage.tsx
- sms_messages
- 0033_coax_trail.sql
- set_updated_at
- 0002_auth_and_permissions.sql
- helpers.ts
- NoticeEmailDialog.tsx
- StaffRole
- audit_log
- next_reference_number
- referrers
- parse-client.ts
- public.clinics
- phase2d_checks.test.sql
- Shared components
- notices.ts
- CalendarDateField.tsx
- sections.tsx
- Shared components inventory
- normalise.ts
- imports.ts
- internal.coax_invoke
- phase3f_master.test.sql
- templates.ts
- phase2b_referrers.test.sql
- LookupRepository
- import_rows
- 0051_multi_select_filters.sql
- phase3e_import.test.sql
- phase4e_multi_select.test.sql
- phase3o_coax.test.sql
- UsersTab.tsx
- phase4_preload_users.test.sql
- api.queue_page
- api.dashboard_overview
- phase4g_owner.test.sql
- main.tsx
- clinics

## God Nodes (most connected - your core abstractions)
1. `Button` - 107 edges
2. `cn()` - 93 edges
3. `react` - 82 edges
4. `notifyError()` - 69 edges
5. `ReferralDetailView()` - 66 edges
6. `notifySuccess()` - 63 edges
7. `Field()` - 60 edges
8. `TodayPage()` - 58 edges
9. `ReferralsWorkspace()` - 57 edges
10. `Input` - 52 edges

## Surprising Connections (you probably didn't know these)
- `10.2 Patterns: summary cards, pill filters and tabs` --references--> `ViewCards()`  [INFERRED]
  DESIGN.md → src/components/ui/view-cards.tsx
- `Queries, paging and the 1,000 row limit` --references--> `ReferralRow`  [INFERRED]
  supabase/README.md → src/data/repository.ts
- `Queries, paging and the 1,000 row limit` --references--> `ReferralSortField`  [INFERRED]
  supabase/README.md → src/data/repository.ts
- `10.4 Bulk actions (selection and the batch bar)` --references--> `BatchSelection`  [INFERRED]
  DESIGN.md → src/data/repository.ts
- `11. Interaction rules` --references--> `showUndoToast()`  [INFERRED]
  DESIGN.md → src/components/ui/toast.tsx

## Import Cycles
- None detected.

## Hyperedges (group relationships)
- **Public form isolation from the staff app and data** — docs_deploy_public_form, design_public_form, supabase_readme_security_model, product_platform_web [INFERRED 0.85]
- **Capability map enforced in UI, mock repository and database** — product_data_maintenance_and_permissions, product_capability_matrix, supabase_readme_permissions, supabase_readme_security_model [INFERRED 0.95]
- **Server paging pattern across design, data layer and components** — design_server_paging, supabase_readme_queries_paging_and_the_1_000_row_limit, src_components_readme_data_display, design_build_screen_checklist [INFERRED 0.95]

## Communities (127 total, 29 thin omitted)

### Community 0 - "public.referrals"
Cohesion: 0.06
Nodes (25): api.referrer_create(), api.attachment_add(), api.attachment_remove(), api.attachments_list(), api.contact_log(), api.contacts_list(), api.contacts_list_all(), api.referral_get() (+17 more)

### Community 1 - "ReferralDetailView.tsx"
Cohesion: 0.10
Nodes (28): 8. Status palette, MetaBadge(), OutcomeBadge(), SmsStatusBadge(), StatusBadge(), BROWSER_TAB_PANEL, Timeline(), useAttachmentLink() (+20 more)

### Community 2 - "0001_schema.sql"
Cohesion: 0.13
Nodes (31): attachments, attachments_referral, attachments_uploaded_by, contact_attempts, contact_attempts_referral, contact_attempts_sms, contact_attempts_staff_at, import_batches (+23 more)

### Community 3 - "queue-model.ts"
Cohesion: 0.05
Nodes (47): CALL_WORD, ContactStepper(), ContactStepperProps, NoPhoneTip(), STEP_TIMING, STEP_TITLES, textStep(), BOOKING_OUTCOMES (+39 more)

### Community 4 - "Button"
Cohesion: 0.08
Nodes (49): @radix-ui/react-tabs@^1.2.1, @radix-ui/react-tabs, Monogram(), Wordmark(), Button, describeSort(), MobileListControls(), SortSheet() (+41 more)

### Community 5 - "pg_temp.ref_input"
Cohesion: 0.10
Nodes (9): api.referral_update_details(), public.apply_contact_log(), public.write_owner_audit(), pg_temp.ref_input(), t_ids, pg_temp.mk(), pg_temp.tid(), pg_temp.timed() (+1 more)

### Community 6 - "api.users_list"
Cohesion: 0.12
Nodes (11): api.users_list(), public.referral_filter_args(), api.import_rows_page(), public.referral_filter_args(), api.users_list(), api.users_list(), api.users_update(), profiles_names (+3 more)

### Community 7 - "public.sms_messages"
Cohesion: 0.07
Nodes (31): api.sms_list(), api.sms_link_inbound(), api.sms_resend(), api.sms_resolve_review(), api.sms_send(), internal.public_referral_create(), internal.sms_delivery(), internal.sms_inbound() (+23 more)

### Community 8 - "data/hooks.ts"
Cohesion: 0.06
Nodes (36): clockListeners, clockNow, subscribeClock(), useCommitImport(), useCreatePractice(), useCreateReferrer(), useDeleteReferral(), useInvalidateReferralWorld() (+28 more)

### Community 9 - "TemplatesTab.tsx"
Cohesion: 0.08
Nodes (27): useSendNow(), CoaxRenderContext, coaxVariants(), defaultCoaxKey(), renderCoaxBody(), SendResultPanel(), SmsComposer(), SmsComposerDialog() (+19 more)

### Community 10 - "referrals.ts"
Cohesion: 0.08
Nodes (20): BatchResult, ContactRepository, ReferralQuery, AttachmentListSchema, BatchResultSchema, ContactListSchema, DeletedSchema, filters() (+12 more)

### Community 11 - "sections.tsx"
Cohesion: 0.21
Nodes (13): CheckField(), ChoiceGroup(), todayIso(), UploadedFile, AttachmentKind, AppointmentSection(), ConsentSection(), FilesSectionProps (+5 more)

### Community 12 - "0015_import.sql"
Cohesion: 0.08
Nodes (29): audit_log_immutable(), api.user_link_staff(), api.audit_list(), api.sms_templates_list(), api.staff_list(), api.staff_update(), audit_log_entity_id, api.import_batches_list() (+21 more)

### Community 13 - "supabase/index.ts"
Cohesion: 0.05
Nodes (26): AuditRepository, DashboardRepository, PAGE_SIZE, RegistrationDomain, SettingsRepository, StaffRepository, UserQuery, dashboard (+18 more)

### Community 16 - "import/types.ts"
Cohesion: 0.15
Nodes (20): Clinic, ClinicAlias, NewReferral, OrthoAlias, Orthodontist, Staff, ContactChannel, ContactOutcome (+12 more)

### Community 17 - "0007_referrers_practices_notices.sql"
Cohesion: 0.07
Nodes (14): api.notice_create(), api.notice_update(), api.notices_list(), api.practice_create(), api.practice_get(), api.practice_update(), api.practices_list(), api.practices_search() (+6 more)

### Community 18 - "DashboardPage.tsx"
Cohesion: 0.10
Nodes (25): arcPath(), BarItem, BarList(), ChartTable, fmtCount, fmtShare(), MonthBars(), MonthSeries (+17 more)

### Community 19 - "TodayPage.tsx"
Cohesion: 0.06
Nodes (44): KPI_NUMBER_TONE, KpiCard(), KpiCardProps, SoftTone, ICON_TONE, PillFilter(), PillFilterProps, ViewCardItem (+36 more)

### Community 20 - "auth.tsx"
Cohesion: 0.12
Nodes (26): @supabase/supabase-js, AuthContext, AuthProvider(), AuthStatus, KNOWN_PERMISSIONS, NoAccessReason, ROLE_LABELS, SIGNED_OUT (+18 more)

### Community 21 - "referrer-master.ts"
Cohesion: 0.23
Nodes (15): codeKey(), hashString(), parsePhoneCell(), col(), edgeKey(), get(), intOf(), nameKey() (+7 more)

### Community 22 - "Lint Tooling"
Cohesion: 0.09
Nodes (25): devDependencies, eslint@^9.39.5, @eslint/js@^9.39.5, eslint-plugin-react-hooks@^5.2.0, eslint-plugin-react-refresh@^0.5.8, globals@^17.14.0, tailwindcss@^4.3.5, tsx@^4.23.15 (+17 more)

### Community 23 - "button.tsx"
Cohesion: 0.08
Nodes (40): cmdk, AccountMenu(), AppShell(), BottomLink(), initialsOf(), isActive(), MoreGroup(), SideLink() (+32 more)

### Community 24 - "RolesTab.tsx"
Cohesion: 0.18
Nodes (8): catalogue, off, on, unchanged, PermissionInfo, sameSet(), togglePermission(), drop()

### Community 25 - "coax.ts"
Cohesion: 0.06
Nodes (51): Enquiry, Target, CoaxEvent, isoDate, MAGIC, Payload, publicReferralSchema, constantTimeEquals() (+43 more)

### Community 26 - "package.json"
Cohesion: 0.12
Nodes (16): @radix-ui/react-checkbox@^1.4.1, @radix-ui/react-dialog@^1.3.1, @radix-ui/react-popover@^1.3.1, @radix-ui/react-radio-group@^1.5.1, recharts@^3.11.1, @tanstack/react-virtual@^3.14.28, name, private (+8 more)

### Community 27 - "domain/index.ts"
Cohesion: 0.12
Nodes (23): BadgeProps, ROW_TINT, TINTED_STATUSES, toneClass, ComboboxProps, controlClass, useFieldContext(), DOMAIN_ICON (+15 more)

### Community 28 - "_helpers.sql"
Cohesion: 0.32
Nodes (5): pg_temp.as_owner(), pg_temp.check_true(), pg_temp.expect_error(), t_log, t_vars

### Community 29 - "public.app_settings"
Cohesion: 0.07
Nodes (35): authorize(), write_audit(), api.app_bootstrap(), api.roles_list(), api.user_set_role(), api.user_set_status(), api.referrals_export_csv(), api.role_permissions_set() (+27 more)

### Community 30 - "Deploying Ethos Referrals"
Cohesion: 0.22
Nodes (11): Public referral form (refer.html), 1. Staff app (`referrals.`), 2. Public referral form (`refer.`), 3. Supabase (once the adapter is live), 4. Checks before go live, Checks before go live, Deploying Ethos Referrals, Public referral form deployment (refer hostname) (+3 more)

### Community 31 - "BatchDialog.tsx"
Cohesion: 0.09
Nodes (29): CheckboxProps, FieldContext, FieldContextValue, FieldProps, InputProps, RadioGroupProps, RadioOption, Select (+21 more)

### Community 32 - "TypeScript Config"
Cohesion: 0.09
Nodes (21): compilerOptions, allowImportingTsExtensions, baseUrl, isolatedModules, jsx, lib, module, moduleResolution (+13 more)

### Community 33 - "Design system: Ethos Referrals"
Cohesion: 0.11
Nodes (18): 10.2 Patterns: summary cards, pill filters and tabs, 10.5 Inline editing (record fields), 12. Public referral form (`refer.html`), 13. Copy rules, 14. How to build a screen, 15. Files, 1. Direction, 2.1 Light (default) (+10 more)

### Community 34 - "notifyError"
Cohesion: 0.10
Nodes (37): 10.1 State copy, 10. Components and states, notifyError(), notifySuccess(), showUndoToast(), onCommit(), onCommitMaster(), copy() (+29 more)

### Community 35 - "LookupsTab.tsx"
Cohesion: 0.13
Nodes (17): useCoaxLocations(), useConfirmCoaxLocation(), CoaxLocation, ClinicDialog(), CoaxCell(), CoaxCellProps, DialogProps, Editing (+9 more)

### Community 36 - "Product Brand and Safety"
Cohesion: 0.16
Nodes (16): Identity and safety, Ethos Referrals product, Accessibility and Inclusion, Brand commitments, Capabilities in the prototype, Capabilities and Constraints, Evidence on Hand, Operating context (+8 more)

### Community 37 - "ImportPage.tsx"
Cohesion: 0.10
Nodes (27): RadioGroup(), useCommitMaster(), useImportBatches(), useLinkReferrers(), useRollbackImport(), useStageImport(), MasterLoadProgress, MasterLoadResult (+19 more)

### Community 38 - "public.referrers"
Cohesion: 0.16
Nodes (4): api.referral_get(), api.referrals_list(), api.referrals_summary(), api.referrals_summary()

### Community 40 - "api.dashboard_metrics"
Cohesion: 0.13
Nodes (3): api.dashboard_metrics(), api.dashboard_metrics(), api.batch_run()

### Community 41 - "api.queue_page"
Cohesion: 0.12
Nodes (5): api.queue_page(), api.queue_page(), api.dashboard_overview(), api.queue_page(), api.referrals_summary()

### Community 42 - "entities.ts"
Cohesion: 0.04
Nodes (53): AppSettings, AppSettingsSchema, AppUser, AppUserSchema, AppUserStatus, AppUserStatusSchema, Attachment, AttachmentSchema (+45 more)

### Community 43 - "api.user_delete"
Cohesion: 0.17
Nodes (4): api.user_delete(), api.user_delete_check(), api.user_delete(), api.user_delete_check()

### Community 44 - "ImportReview.tsx"
Cohesion: 0.07
Nodes (35): 10.3 Lists: server paging, sorting and filtering (default for every list screen), @tanstack/react-table, Data display: `ui/data-table.tsx`, `ui/timeline.tsx`, `ui/surfaces.tsx`, columnLabel(), DataTable(), DataTableProps, Density, hasAccessor() (+27 more)

### Community 45 - "ReferrerDetailPage.tsx"
Cohesion: 0.08
Nodes (50): react-router-dom, Badge(), UrgentBadge(), Combobox(), choose(), onKeyDown(), ComboboxOption, PatientIdentity() (+42 more)

### Community 46 - "dependencies"
Cohesion: 0.08
Nodes (26): dependencies, clsx@^2.1.1, cmdk@^1.1.1, date-fns@^4.4.0, @hookform/resolvers@^3.10.0, lucide-react@^1.80.0, @radix-ui/react-select@^2.4.1, @radix-ui/react-slot@^1.5.0 (+18 more)

### Community 47 - "SettingsPage.tsx"
Cohesion: 0.09
Nodes (31): SaveBar(), SaveBarProps, Skeleton(), useRolesMatrix(), useSetRolePermissions(), useSettings(), useSmsTemplates(), useUpdateSettings() (+23 more)

### Community 48 - "form.ts"
Cohesion: 0.18
Nodes (15): isoDate, PublicReferralPayload, publicReferralSchema, Errors, Submitter, digitsOf(), EMAIL_PATTERN, NAME_PATTERN (+7 more)

### Community 49 - "Colour tokens (palette v2)"
Cohesion: 0.29
Nodes (7): Dark colour tokens, Light colour tokens, Colour tokens (palette v2), Interaction rules, Status palette, Accessibility and inclusion, Status and identity (badges, PatientIdentity, StepTracker)

### Community 50 - "referrer_history"
Cohesion: 0.20
Nodes (10): ortho_aliases, ortho_aliases_lower_alias, ortho_aliases_orthodontist, orthodontists, orthodontists_updated_at, referrer_history, referrer_history_clinic, referrer_history_orthodontist (+2 more)

### Community 51 - "ReferralsWorkspace.tsx"
Cohesion: 0.06
Nodes (44): 10.4 Bulk actions (selection and the batch bar), Editing: `ui/inline-edit.tsx`, `ui/batch-selection.tsx`, statusRowClass(), BatchBar(), BatchBarProps, PageSelectCheckbox(), RowSelectCheckbox(), SelectionApi (+36 more)

### Community 52 - "domain/dashboard.ts"
Cohesion: 0.33
Nodes (5): zod, count, DashboardOverview, DashboardOverviewSchema, split

### Community 53 - "queue-hooks.ts"
Cohesion: 0.15
Nodes (11): @tanstack/react-query@^5.108.4, @tanstack/react-query, LIVE, queryKeys, data, DataRepository, Lookups, ReferralFilterQuery (+3 more)

### Community 54 - "src/import/index.ts"
Cohesion: 0.18
Nodes (14): matchNames(), dedupeKey(), normaliseName(), nameKey(), firstScore(), IndexedReferrer, lastScore(), levenshtein() (+6 more)

### Community 55 - "phase3k_clinics_orthodontists_master.test.sql"
Cohesion: 0.40
Nodes (3): pg_temp.prac(), t_dated, t_short

### Community 56 - "Supabase: Ethos Referrals"
Cohesion: 0.24
Nodes (11): Supabase deployment step, Constraints (cadence, duplicates, copy), Evidence on hand, Apply order, Dedupe, Environment variables, Layout (migrations, seed, functions), Open issues (+3 more)

### Community 57 - "check-permissions.mjs"
Cohesion: 0.09
Nodes (18): app, block(), db, grants(), grantsIn(), helpers, problems, quoted() (+10 more)

### Community 59 - "enums.ts"
Cohesion: 0.06
Nodes (34): AGE_GROUP_LABELS, CLOSED_REASON_LABELS, Meta, OUTCOME_META, SMS_STATUS_META, SOURCE_META, STATUS_META, SUBMISSION_LABELS (+26 more)

### Community 60 - "permissions.ts"
Cohesion: 0.14
Nodes (17): NAV_GROUPS, NAV_ITEMS, navForUser(), NavGroup, AGENT, canDo(), canDoAny(), Capability (+9 more)

### Community 61 - "PatientDetailsPanel.tsx"
Cohesion: 0.09
Nodes (22): DatePickerProps, Textarea, InlineEdit(), commit(), finish(), InlineEditOption, InlineEditProps, beginInlineEdit() (+14 more)

### Community 64 - "cadence.ts"
Cohesion: 0.18
Nodes (12): graphify, Supabase CLI access, CLOSED_STATUSES, DEFAULT_CADENCE, isOpenStatus(), NextAction, nextAction(), stepDueAt() (+4 more)

### Community 66 - "Batch Actions and Permissions"
Cohesion: 0.22
Nodes (10): Bulk actions, Inline editing, Batch actions (rules), Capability matrix (before and after), Capability matrix: before and after, Data maintenance and permissions, Patient detail edits, Editing and bulk actions (InlineEdit, batch selection) (+2 more)

### Community 67 - "repository.ts"
Cohesion: 0.05
Nodes (30): BatchOutcome, BatchSample, CoaxLocationPage, DashboardQuery, DueRow, ImportContactDraft, ImportRowSortField, NoticeQuery (+22 more)

### Community 68 - "NPM Scripts"
Cohesion: 0.29
Nodes (7): scripts, build, check:permissions, dev, lint, preview, typecheck

### Community 69 - "NewReferralPage.tsx"
Cohesion: 0.06
Nodes (37): DatePicker(), useAddAttachment(), useCreateBooked(), useCreateNotification(), useCreateReferral(), useStaff(), ACCEPTED_TYPES_LABEL_STAFF, ALLOWED_MIME (+29 more)

### Community 70 - "ReferForm.tsx"
Cohesion: 0.11
Nodes (21): Choice, Choices, EMPTY, useChoices(), PublicButton(), EMPTY_FORM, FormState, ACCEPTED_MIME (+13 more)

### Community 72 - "Field"
Cohesion: 0.17
Nodes (24): react, useAuth(), AuthCallbackPage(), AuthLayout(), AuthLoading(), ForgotPasswordPage(), RequireAuth(), RequirePermission() (+16 more)

### Community 73 - "vite.config.ts"
Cohesion: 0.20
Nodes (8): @tailwindcss/vite@^4.3.5, vite@^6.4.6, vite-plugin-pwa@^2.0.0, @vitejs/plugin-react@^4.7.0, @tailwindcss/vite, vite, vite-plugin-pwa, @vitejs/plugin-react

### Community 74 - "public.staff"
Cohesion: 0.20
Nodes (15): handle_new_user(), on_auth_user_created, api.lookups_get(), api.lookups_update(), public.write_audit_many(), api.lookups_get(), api.lookups_update(), api.lookups_get() (+7 more)

### Community 75 - "public.app_settings"
Cohesion: 0.07
Nodes (25): api.settings_get(), api.settings_update(), api.sms_template_save(), api.staff_create(), cadence_steps_recalc, public.apply_contact_log(), public.step_due_at(), public.queue_items() (+17 more)

### Community 76 - "SendMessagesDialog.tsx"
Cohesion: 0.10
Nodes (19): useDuePlan(), BatchSelection, DuePlan, SendNowRequest, SendNowResult, SmsQuery, DuePlanSchema, RawPage (+11 more)

### Community 79 - "ReferralFormPage.tsx"
Cohesion: 0.25
Nodes (6): @fontsource/montserrat@^5.3.0, @fontsource/quicksand@^5.3.0, @fontsource/montserrat, @fontsource/quicksand, router, ReferralFormPage()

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
Cohesion: 0.14
Nodes (15): current_staff_id(), guard_profile_change(), on_auth_user_email_changed, permissions, profiles, profiles_email_lower, profiles_guard, profiles_role (+7 more)

### Community 85 - "helpers.ts"
Cohesion: 0.14
Nodes (19): 11. Interaction rules, AgeGroup, ageInYears(), clinicDayOf(), deriveAgeGroup(), digitsOnly(), formatAuMobile(), formatDate() (+11 more)

### Community 88 - "NoticeEmailDialog.tsx"
Cohesion: 0.18
Nodes (3): useUpdateNotification(), NoticeEmailDialog(), NoticeEmailDialogProps

### Community 89 - "StaffRole"
Cohesion: 0.29
Nodes (7): AuthContextValue, AuthState, Bootstrap, RoleInfo, SessionUser, StaffRole, Permission

### Community 90 - "audit_log"
Cohesion: 0.40
Nodes (5): audit_log, audit_log_at, audit_log_entity, audit_log_no_change, audit_log_no_truncate

### Community 92 - "referrers"
Cohesion: 0.25
Nodes (8): practices, practices_updated_at, referrers, referrers_name, referrers_practice, referrers_primary_clinic, referrers_primary_orthodontist, practices_name_postcode_norm

### Community 96 - "parse-client.ts"
Cohesion: 0.22
Nodes (16): MasterLoad, Practice, Referrer, ReferrerHistory, scope, MasterSummary, ParseOutput, WorkerIn (+8 more)

### Community 97 - "public.clinics"
Cohesion: 0.06
Nodes (40): api.notices_page(), api.referrer_history_page(), api.referrer_history_stats(), api.referrers_list(), api.referrers_search(), public.referrer_validate(), api.referral_create_booked(), api.referral_possible_duplicates() (+32 more)

### Community 99 - "Shared components"
Cohesion: 0.11
Nodes (18): 9.1 Breakpoints, 9.2 Drawer (slide-over panel), 9.3 Page structure, 9.4 Identity and safety, 9. Layout and navigation, Actions: `ui/button.tsx`, Brand: `brand/wordmark.tsx`, Drawer: `features/queue/ReferralDrawer.tsx` (+10 more)

### Community 100 - "notices.ts"
Cohesion: 0.15
Nodes (7): NoticeTemplate, ReferrerNotificationKind, DEFAULT_NOTICE_TEMPLATES, MISSING_INFO_OPTIONS, NOTICE_KIND_LABELS, NOTICE_TOKENS, NoticeToken

### Community 101 - "CalendarDateField.tsx"
Cohesion: 0.18
Nodes (9): date-fns, formatAuDate(), CalendarDateField(), CalendarDateFieldProps, iso(), WEEKDAYS, controlClass, maskDateInput() (+1 more)

### Community 104 - "sections.tsx"
Cohesion: 0.17
Nodes (14): CheckFieldProps, ChoiceOption, describedBy(), FieldShell(), FieldShellProps, SelectField(), SelectFieldProps, TextareaField() (+6 more)

### Community 105 - "Shared components inventory"
Cohesion: 0.09
Nodes (29): Ethos Referrals design system, How to build a screen checklist, Components and states, Copy rules, Drawer slide-over panel, Design system files, Icons (Lucide), Layout and navigation (+21 more)

### Community 106 - "normalise.ts"
Cohesion: 0.12
Nodes (36): cellText(), channelFor(), CLINIC_UTC_OFFSET, dayNoonIso(), dayStartIso(), EXCEL_EPOCH_UTC, headerKey(), isAffirmativeOnly() (+28 more)

### Community 107 - "imports.ts"
Cohesion: 0.06
Nodes (22): ImportRepository, MasterLoadCounts, StageImportRow, ChunkSchema, imports, loadMasterPart(), MasterChunkSchema, MasterFinishSchema (+14 more)

### Community 109 - "phase3f_master.test.sql"
Cohesion: 0.47
Nodes (4): pg_temp.mid(), pg_temp.mlast(), t_ids, t_mres

### Community 111 - "templates.ts"
Cohesion: 0.20
Nodes (11): SmsTemplate, CLINIC_TZ, DEFAULT_SMS_TEMPLATES, LEGACY_TOKENS, MergeValues, normaliseValues(), renderSmsBody(), renderTemplate() (+3 more)

### Community 114 - "import_rows"
Cohesion: 0.29
Nodes (7): import_rows, import_rows_batch_sheet_row, import_rows_referral, import_rows_row_hash, import_rows_applied_hash, import_rows_batch_key, import_rows_batch_seq

### Community 115 - "0051_multi_select_filters.sql"
Cohesion: 0.22
Nodes (3): public.referral_filter_args(), public.referral_filter_args(), public.referral_where()

### Community 116 - "phase3e_import.test.sql"
Cohesion: 0.38
Nodes (4): pg_temp.icall(), pg_temp.iid(), t_chunk, t_ids

### Community 120 - "UsersTab.tsx"
Cohesion: 0.17
Nodes (22): Input, Dialog(), useAddRegistrationDomain(), useCreateUser(), useDeleteUser(), useRefreshPeople(), useRegistrationDomains(), useRemoveRegistrationDomain() (+14 more)

### Community 123 - "api.queue_page"
Cohesion: 0.24
Nodes (3): api.queue_page(), pg_temp.qref(), t_ids

### Community 125 - "api.dashboard_overview"
Cohesion: 0.24
Nodes (4): api.dashboard_overview(), pg_temp.dcand(), t_dash, t_ids

### Community 130 - "main.tsx"
Cohesion: 0.18
Nodes (8): @fontsource/figtree@^5.3.0, react-dom@^18.3.1, sonner@^2.0.8, @fontsource/figtree, react-dom, sonner, registerAppServiceWorker(), queryClient

### Community 132 - "clinics"
Cohesion: 0.25
Nodes (8): clinic_aliases, clinic_aliases_clinic, clinic_aliases_lower_alias, clinic_roster, clinic_roster_clinic_day, clinic_roster_orthodontist, clinics, clinics_updated_at

## Ambiguous Edges - Review These
- `Drawer slide-over panel` → `ReferralDrawer`  [AMBIGUOUS]
  src/components/README.md · relation: conceptually_related_to
- `Brand commitments` → `Light colour tokens`  [AMBIGUOUS]
  DESIGN.md · relation: conceptually_related_to

## Knowledge Gaps
- **19 isolated node(s):** `Motion`, `Page structure`, `Shape, borders and elevation`, `Spacing, density and sizes`, `Typography` (+14 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 902 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **29 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `react` connect `Field` to `ReferralDetailView.tsx`, `main.tsx`, `queue-model.ts`, `Button`, `data/hooks.ts`, `TemplatesTab.tsx`, `sections.tsx`, `DashboardPage.tsx`, `TodayPage.tsx`, `auth.tsx`, `button.tsx`, `package.json`, `domain/index.ts`, `BatchDialog.tsx`, `LookupsTab.tsx`, `ImportPage.tsx`, `ImportReview.tsx`, `ReferrerDetailPage.tsx`, `dependencies`, `SettingsPage.tsx`, `ReferralsWorkspace.tsx`, `queue-hooks.ts`, `PatientDetailsPanel.tsx`, `NewReferralPage.tsx`, `ReferForm.tsx`, `SendMessagesDialog.tsx`, `ReferralFormPage.tsx`, `NoticeEmailDialog.tsx`, `CalendarDateField.tsx`, `sections.tsx`, `UsersTab.tsx`?**
  _High betweenness centrality (0.056) - this node is a cross-community bridge._
- **What connects `Motion`, `Page structure`, `Shape, borders and elevation` to the rest of the system?**
  _19 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `public.referrals` be split into smaller, more focused modules?**
  _Cohesion score 0.05957767722473605 - nodes in this community are weakly interconnected._
- **Why does `Ethos Referrals design system` connect `Shared components inventory` to `Design system: Ethos Referrals`, `Batch Actions and Permissions`, `Product Brand and Safety`, `Colour tokens (palette v2)`, `Deploying Ethos Referrals`?**
  _High betweenness centrality (0.027) - this node is a cross-community bridge._
- **Should `ReferralDetailView.tsx` be split into smaller, more focused modules?**
  _Cohesion score 0.09841269841269841 - nodes in this community are weakly interconnected._

### Low-confidence Hints
_AMBIGUOUS edges — the extractor was unsure. Verify before acting on these._

- **What is the exact relationship between `Drawer slide-over panel` and `ReferralDrawer`?**
  _Edge tagged AMBIGUOUS (relation: conceptually_related_to) - confidence is low._
- **What is the exact relationship between `Brand commitments` and `Light colour tokens`?**
  _Edge tagged AMBIGUOUS (relation: conceptually_related_to) - confidence is low._