# Graph Report - referral  (2026-12-17)

## Corpus Check
- 296 files · ~309,668 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 8 file(s) not represented in the graph (top: (none) 6, .example 1, .jsonc 1)

## Summary
- 2643 nodes · 7932 edges · 134 communities (95 shown, 39 thin omitted)
- Extraction: 99% EXTRACTED · 1% INFERRED · 0% AMBIGUOUS · INFERRED: 86 edges (avg confidence: 0.91)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `569e7b70`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- public.referrals
- ContactStepper.tsx
- 0001_schema.sql
- ReferralDetailView.tsx
- r
- cn
- public.sms_messages
- badges.tsx
- TemplatesTab.tsx
- referrals.ts
- CadenceTab.tsx
- anon
- supabase/index.ts
- ReferrerRepository
- UserRepository
- referrer-master.ts
- public.referrers
- DashboardPage.tsx
- ReferralsWorkspace.tsx
- DoNotContactPage.tsx
- ReferrerForm.tsx
- Lint Tooling
- AppShell.tsx
- RolesTab.tsx
- coax.ts
- ReferrersPage.tsx
- digitsOnly
- _helpers.sql
- public.app_settings
- package.json
- ReferrerPanel.tsx
- TypeScript Config
- Design system: Ethos Referrals
- notifyError
- Field
- Product Brand and Safety
- data/hooks.ts
- api.dashboard_metrics
- Referral
- Button
- pg_temp.ref_input
- ImportRepository
- BatchDialog.tsx
- data-table.tsx
- import/types.ts
- dependencies
- inline-edit.tsx
- form.ts
- Ethos Referrals design system
- referrer_history
- TodayPage.tsx
- auth.tsx
- pg_temp.ccand
- src/import/index.ts
- phase3k_clinics_orthodontists_master.test.sql
- Supabase: Ethos Referrals
- check-permissions.mjs
- phase4b_timeline.test.sql
- enums.ts
- NoticesPage.tsx
- parse-client.ts
- phase4c_queue_filters.test.sql
- SmsRepository
- templates.ts
- phase4d_inbox_read.test.sql
- Batch Actions and Permissions
- repository.ts
- NPM Scripts
- NewReferralPage.tsx
- sections.tsx
- phase4f_user_delete.test.sql
- react
- vite.config.ts
- ReferrerDetailPage.tsx
- phase4j_work_queue_rules.test.sql
- SmsComposerDialog.tsx
- Vite Env Types
- button.tsx
- sms_messages
- 0033_coax_trail.sql
- set_updated_at
- 0002_auth_and_permissions.sql
- zod
- ImportReview.tsx
- list-controls.tsx
- audit_log
- next_reference_number
- referrers
- xlsx
- public.clinics
- phase2d_checks.test.sql
- Shared components
- forms.tsx
- public.referrals_csv
- sections.tsx
- Shared components inventory
- normalise.ts
- supabase/index.ts
- LookupRepository
- phase3f_master.test.sql
- AppSettings
- phase2b_referrers.test.sql
- sonner
- import_rows
- internal.coax_invoke
- phase3e_import.test.sql
- phase4e_multi_select.test.sql
- phase3o_coax.test.sql
- UsersTab.tsx
- phase4k_export_permission.test.sql
- phase4_preload_users.test.sql
- phase4i_language_urgent.test.sql
- pg_temp.dcand
- @radix-ui/react-checkbox
- phase4g_owner.test.sql
- @radix-ui/react-radio-group
- @radix-ui/react-select@^2.4.1
- react-hook-form
- clinics
- 0051_multi_select_filters.sql

## God Nodes (most connected - your core abstractions)
1. `Button` - 109 edges
2. `cn()` - 95 edges
3. `react` - 84 edges
4. `notifyError()` - 71 edges
5. `ReferralDetailView()` - 70 edges
6. `notifySuccess()` - 65 edges
7. `Field()` - 62 edges
8. `TodayPage()` - 61 edges
9. `ReferralsWorkspace()` - 59 edges
10. `public.staff` - 55 edges

## Surprising Connections (you probably didn't know these)
- `9.4 Identity and safety` --references--> `maskPhone()`  [INFERRED]
  DESIGN.md → src/domain/helpers.ts
- `Queries, paging and the 1,000 row limit` --references--> `NoticeRow`  [INFERRED]
  supabase/README.md → src/data/repository.ts
- `Supabase CLI access` --references--> `Referral`  [INFERRED]
  CLAUDE.md → src/domain/entities.ts
- `10.4 Bulk actions (selection and the batch bar)` --references--> `BatchSelection`  [INFERRED]
  DESIGN.md → src/data/repository.ts
- `Queries, paging and the 1,000 row limit` --references--> `ReferralRow`  [INFERRED]
  supabase/README.md → src/data/repository.ts

## Import Cycles
- None detected.

## Hyperedges (group relationships)
- **Public form isolation from the staff app and data** — docs_deploy_public_form, design_public_form, supabase_readme_security_model, product_platform_web [INFERRED 0.85]
- **Capability map enforced in UI, mock repository and database** — product_data_maintenance_and_permissions, product_capability_matrix, supabase_readme_permissions, supabase_readme_security_model [INFERRED 0.95]
- **Server paging pattern across design, data layer and components** — design_server_paging, supabase_readme_queries_paging_and_the_1_000_row_limit, src_components_readme_data_display, design_build_screen_checklist [INFERRED 0.95]

## Communities (134 total, 39 thin omitted)

### Community 0 - "public.referrals"
Cohesion: 0.06
Nodes (27): api.notice_create(), api.attachment_add(), api.attachment_remove(), api.attachments_list(), api.contact_log(), api.referral_get(), api.referral_possible_duplicates(), api.referral_set_age_group() (+19 more)

### Community 1 - "ContactStepper.tsx"
Cohesion: 0.16
Nodes (17): CLOSED_STATUSES, DEFAULT_CADENCE, isOpenStatus(), NextAction, stepDueAt(), trackerStageIndex(), CadenceSettings, ContactAttempt (+9 more)

### Community 2 - "0001_schema.sql"
Cohesion: 0.13
Nodes (31): attachments, attachments_referral, attachments_uploaded_by, contact_attempts, contact_attempts_referral, contact_attempts_sms, contact_attempts_staff_at, import_batches (+23 more)

### Community 3 - "ReferralDetailView.tsx"
Cohesion: 0.05
Nodes (61): IconButton, Sheet(), Timeline(), useAddAttachment(), useAttachmentLink(), useAttachments(), useAudit(), useChangeStatus() (+53 more)

### Community 4 - "r"
Cohesion: 0.08
Nodes (24): api.settings_get(), api.settings_update(), api.staff_create(), api.contacts_list(), api.contacts_list_all(), cadence_steps_recalc, public.apply_contact_log(), public.step_due_at() (+16 more)

### Community 5 - "cn"
Cohesion: 0.09
Nodes (28): 10.2 Patterns: summary cards, pill filters and tabs, Monogram(), Wordmark(), ButtonProps, IconButtonProps, UiIconName, KPI_NUMBER_TONE, KpiCard() (+20 more)

### Community 7 - "public.sms_messages"
Cohesion: 0.06
Nodes (36): write_audit(), audit_log_entity_id, api.sms_resend(), api.sms_resolve_review(), api.sms_send(), public.cadence_template_key(), public.messaging_enabled(), public.queue_cadence_sms() (+28 more)

### Community 8 - "badges.tsx"
Cohesion: 0.13
Nodes (23): 8. Status palette, BadgeProps, MetaBadge(), OutcomeBadge(), ROW_TINT, SmsStatusBadge(), statusRowClass(), TINTED_STATUSES (+15 more)

### Community 9 - "TemplatesTab.tsx"
Cohesion: 0.09
Nodes (32): useSendNow(), cadenceMergeValues(), unresolvedFields(), CoaxRenderContext, coaxVariants(), defaultCoaxKey(), renderCoaxBody(), SendResultPanel() (+24 more)

### Community 10 - "referrals.ts"
Cohesion: 0.06
Nodes (33): CoaxLocationPage, ContactRepository, DuePlan, Page, QueuePage, SendNowRequest, DuePlanSchema, RawPage (+25 more)

### Community 11 - "CadenceTab.tsx"
Cohesion: 0.14
Nodes (23): Checkbox(), SaveBar(), SaveBarProps, Skeleton(), useRolesMatrix(), useSetRolePermissions(), useSettings(), useSmsTemplates() (+15 more)

### Community 12 - "anon"
Cohesion: 0.05
Nodes (54): audit_log_immutable(), api.audit_list(), api.sms_template_save(), api.sms_templates_list(), api.staff_list(), api.staff_update(), api.notice_update(), api.sms_link_inbound() (+46 more)

### Community 13 - "supabase/index.ts"
Cohesion: 0.08
Nodes (31): RegistrationDomain, dashboard, createSupabaseRepository(), listUsers(), setUserStatus(), smsList(), audit, AuditListSchema (+23 more)

### Community 14 - "ReferrerRepository"
Cohesion: 0.11
Nodes (9): NewReferrerNotice, NoticeRow, ReferrerRepository, Practice, Referrer, ReferrerNotification, NoticeEmailDialogProps, PracticeFormSheetProps (+1 more)

### Community 15 - "UserRepository"
Cohesion: 0.11
Nodes (8): Bootstrap, UserQuery, UserRepository, AppUser, AppUserStatus, RoleInfo, RolesMatrix, StaffRole

### Community 16 - "referrer-master.ts"
Cohesion: 0.24
Nodes (14): codeKey(), hashString(), col(), edgeKey(), get(), intOf(), nameKey(), parseReferrerMaster() (+6 more)

### Community 17 - "public.referrers"
Cohesion: 0.05
Nodes (39): api.users_list(), api.notices_list(), api.notices_page(), api.practice_create(), api.practice_get(), api.practice_update(), api.practices_list(), api.practices_search() (+31 more)

### Community 18 - "DashboardPage.tsx"
Cohesion: 0.13
Nodes (21): arcPath(), BarItem, BarList(), ChartTable, fmtCount, fmtShare(), MonthBars(), MonthSeries (+13 more)

### Community 19 - "ReferralsWorkspace.tsx"
Cohesion: 0.05
Nodes (35): StatusBadge(), LIVE, ReferralFilterQuery, BatchDialogKind, BatchMoreMenu(), DisabledMenuItem(), MenuItem(), dueText() (+27 more)

### Community 20 - "DoNotContactPage.tsx"
Cohesion: 0.10
Nodes (28): DatePicker(), validate(), DatePickerProps, controlClass, useFieldContext(), hasInlineEdit(), defaultMin(), MONTH_NAMES (+20 more)

### Community 21 - "ReferrerForm.tsx"
Cohesion: 0.11
Nodes (27): Combobox(), choose(), onKeyDown(), ComboboxOption, ComboboxProps, useCreatePractice(), useCreateReferrer(), useLookups() (+19 more)

### Community 22 - "Lint Tooling"
Cohesion: 0.09
Nodes (25): devDependencies, eslint@^9.39.5, @eslint/js@^9.39.5, eslint-plugin-react-hooks@^5.2.0, eslint-plugin-react-refresh@^0.5.8, globals@^17.14.0, tailwindcss@^4.3.5, tsx@^4.23.15 (+17 more)

### Community 23 - "AppShell.tsx"
Cohesion: 0.10
Nodes (31): AccountMenu(), AppShell(), BottomLink(), initialsOf(), isActive(), MoreGroup(), SideLink(), ROLE_LABELS (+23 more)

### Community 24 - "RolesTab.tsx"
Cohesion: 0.18
Nodes (8): catalogue, off, on, unchanged, PermissionInfo, sameSet(), togglePermission(), drop()

### Community 25 - "coax.ts"
Cohesion: 0.06
Nodes (51): Enquiry, Target, CoaxEvent, isoDate, MAGIC, Payload, publicReferralSchema, constantTimeEquals() (+43 more)

### Community 26 - "ReferrersPage.tsx"
Cohesion: 0.18
Nodes (16): HeaderSearch(), onKeyDown(), pick(), PageHeader(), PageHeaderProps, PillFilter(), useReferrers(), useReferrerTypes() (+8 more)

### Community 27 - "digitsOnly"
Cohesion: 0.17
Nodes (20): UrgentBadge(), PatientIdentity(), PatientIdentityProps, useReferralMatches(), AGE_GROUP_LABELS, AgeGroup, ageInYears(), clinicDayOf() (+12 more)

### Community 28 - "_helpers.sql"
Cohesion: 0.32
Nodes (5): pg_temp.as_owner(), pg_temp.check_true(), pg_temp.expect_error(), t_log, t_vars

### Community 29 - "public.app_settings"
Cohesion: 0.06
Nodes (43): make_unique_initials(), api.app_bootstrap(), api.roles_list(), api.user_link_staff(), api.user_set_role(), api.user_set_status(), api.batch_run(), public.write_audit_many() (+35 more)

### Community 30 - "package.json"
Cohesion: 0.12
Nodes (16): @fontsource/quicksand@^5.3.0, lucide-react@^1.80.0, @radix-ui/react-dialog@^1.3.1, @radix-ui/react-popover@^1.3.1, @radix-ui/react-tooltip@^1.4.1, @tanstack/react-virtual@^3.14.28, name, private (+8 more)

### Community 31 - "ReferrerPanel.tsx"
Cohesion: 0.21
Nodes (14): KeyValue(), usePractice(), useUpdateReferralDetails(), formatAuMobile(), canDo(), CAPABILITY_REASONS, clinicName(), orthoName() (+6 more)

### Community 32 - "TypeScript Config"
Cohesion: 0.09
Nodes (21): compilerOptions, allowImportingTsExtensions, baseUrl, isolatedModules, jsx, lib, module, moduleResolution (+13 more)

### Community 33 - "Design system: Ethos Referrals"
Cohesion: 0.09
Nodes (23): 10.5 Inline editing (record fields), 11. Interaction rules, 12. Public referral form (`refer.html`), 13. Copy rules, 15. Files, 1. Direction, 2.1 Light (default), 2.2 Dark (+15 more)

### Community 34 - "notifyError"
Cohesion: 0.07
Nodes (49): 10.1 State copy, 10. Components and states, 14. How to build a screen, notifyError(), notifySuccess(), showUndoToast(), CLOSED_REASON_LABELS, confirmRollback() (+41 more)

### Community 35 - "Field"
Cohesion: 0.13
Nodes (19): Badge(), Select, useCoaxLocations(), useConfirmCoaxLocation(), useUpdateLookups(), ClinicDialog(), CoaxCell(), DialogProps (+11 more)

### Community 36 - "Product Brand and Safety"
Cohesion: 0.13
Nodes (19): Icons (Lucide), Identity and safety, Public referral form (refer.html), Ethos Referrals product, Accessibility and Inclusion, Brand commitments, Capabilities in the prototype, Capabilities and Constraints (+11 more)

### Community 37 - "data/hooks.ts"
Cohesion: 0.08
Nodes (42): clockListeners, clockNow, queryKeys, subscribeClock(), useBatchReferrals(), useCommitImport(), useCommitMaster(), useCreateBooked() (+34 more)

### Community 38 - "api.dashboard_metrics"
Cohesion: 0.28
Nodes (4): api.referrer_history_list(), api.dashboard_metrics(), api.dashboard_metrics(), api.dashboard_metrics()

### Community 39 - "Referral"
Cohesion: 0.09
Nodes (10): graphify, Supabase CLI access, ReferralRepository, Attachment, NewReferral, Referral, PatientDetailsPanelProps, SmsComposerDialogProps (+2 more)

### Community 40 - "Button"
Cohesion: 0.13
Nodes (33): Button, Dialog(), BROWSER_TAB_PANEL, BROWSER_TAB_STRIP, BROWSER_TAB_TRIGGER, Tabs, TabsContent(), TabsList() (+25 more)

### Community 41 - "pg_temp.ref_input"
Cohesion: 0.08
Nodes (8): api.batch_run(), api.referrals_export_csv(), pg_temp.ref_input(), t_ids, pg_temp.mk(), pg_temp.tid(), pg_temp.timed(), t_ids

### Community 42 - "ImportRepository"
Cohesion: 0.24
Nodes (4): ImportRepository, ImportBatch, ImportRow, LinkReferrersResult

### Community 43 - "BatchDialog.tsx"
Cohesion: 0.18
Nodes (16): notifyWithAction(), useBatchPreview(), BatchSkip, BATCH_OUTCOME_OPTIONS, BatchDialog(), batchResultMessage(), blockedReason(), CONFIRM (+8 more)

### Community 44 - "data-table.tsx"
Cohesion: 0.18
Nodes (15): columnLabel(), DataTable(), DataTableProps, Density, hasAccessor(), headerWidth(), isServerSorted(), Pager() (+7 more)

### Community 45 - "import/types.ts"
Cohesion: 0.16
Nodes (18): CoaxLocation, ImportContactDraft, Lookups, StaffRepository, Clinic, ClinicAlias, OrthoAlias, Orthodontist (+10 more)

### Community 46 - "dependencies"
Cohesion: 0.08
Nodes (25): dependencies, clsx@^2.1.1, date-fns@^4.4.0, @fontsource/figtree@^5.3.0, @fontsource/montserrat@^5.3.0, @hookform/resolvers@^3.10.0, @radix-ui/react-slot@^1.5.0, @radix-ui/react-tabs@^1.2.1 (+17 more)

### Community 47 - "inline-edit.tsx"
Cohesion: 0.31
Nodes (7): InlineEdit(), commit(), finish(), InlineEditOption, InlineEditProps, beginInlineEdit(), endInlineEdit()

### Community 48 - "form.ts"
Cohesion: 0.13
Nodes (24): isAuMobile(), parseAuDate(), isoDate, PublicReferralPayload, publicReferralSchema, ageFromTypedDob(), buildPayload(), Errors (+16 more)

### Community 49 - "Ethos Referrals design system"
Cohesion: 0.12
Nodes (18): Ethos Referrals design system, How to build a screen checklist, Dark colour tokens, Light colour tokens, Colour tokens (palette v2), Copy rules, Drawer slide-over panel, Design system files (+10 more)

### Community 50 - "referrer_history"
Cohesion: 0.20
Nodes (10): ortho_aliases, ortho_aliases_lower_alias, ortho_aliases_orthodontist, orthodontists, orthodontists_updated_at, referrer_history, referrer_history_clinic, referrer_history_orthodontist (+2 more)

### Community 51 - "TodayPage.tsx"
Cohesion: 0.08
Nodes (39): 10.4 Bulk actions (selection and the batch bar), Editing: `ui/inline-edit.tsx`, `ui/batch-selection.tsx`, BatchBar(), BatchBarProps, PageSelectCheckbox(), RowSelectCheckbox(), SelectionApi, SelectionContext (+31 more)

### Community 52 - "auth.tsx"
Cohesion: 0.09
Nodes (31): @supabase/supabase-js, @tanstack/react-query, AuthContext, AuthContextValue, AuthProvider(), AuthState, AuthStatus, KNOWN_PERMISSIONS (+23 more)

### Community 54 - "src/import/index.ts"
Cohesion: 0.23
Nodes (11): matchNames(), firstScore(), IndexedReferrer, lastScore(), levenshtein(), MatchConfidence, parseReferrerText(), ReferrerMatch (+3 more)

### Community 55 - "phase3k_clinics_orthodontists_master.test.sql"
Cohesion: 0.40
Nodes (3): pg_temp.prac(), t_dated, t_short

### Community 56 - "Supabase: Ethos Referrals"
Cohesion: 0.13
Nodes (21): 1. Staff app (`referrals.`), 2. Public referral form (`refer.`), 3. Supabase (once the adapter is live), 4. Checks before go live, Checks before go live, Deploying Ethos Referrals, Public referral form deployment (refer hostname), Rollback (+13 more)

### Community 57 - "check-permissions.mjs"
Cohesion: 0.09
Nodes (20): app, block(), db, grants(), grantsIn(), helpers, keysIn(), later (+12 more)

### Community 59 - "enums.ts"
Cohesion: 0.06
Nodes (42): AppUserStatusSchema, CadenceSettingsSchema, CadenceStepConfig, CadenceStepConfigSchema, id, isoDate, isoDateTime, NewContactAttemptSchema (+34 more)

### Community 60 - "NoticesPage.tsx"
Cohesion: 0.13
Nodes (17): 10.3 Lists: server paging, sorting and filtering (default for every list screen), @tanstack/react-table, Data display: `ui/data-table.tsx`, `ui/timeline.tsx`, `ui/surfaces.tsx`, PAGE_SIZE, ReferralRow, columnId(), useServerList(), UseServerListOptions (+9 more)

### Community 61 - "parse-client.ts"
Cohesion: 0.16
Nodes (17): MasterLoad, ReferrerHistory, scope, MasterSummary, ParseOutput, WorkerIn, WorkerOut, REFERRER_MASTER_SHEET_NAMES (+9 more)

### Community 63 - "SmsRepository"
Cohesion: 0.16
Nodes (5): QueueRow, SmsRepository, SmsRow, SmsMessage, SmsTemplate

### Community 64 - "templates.ts"
Cohesion: 0.24
Nodes (11): CLINIC_TZ, DEFAULT_SMS_TEMPLATES, LEGACY_TOKENS, MergeValues, normaliseValues(), renderSmsBody(), renderTemplate(), resolveToken() (+3 more)

### Community 66 - "Batch Actions and Permissions"
Cohesion: 0.22
Nodes (10): Bulk actions, Inline editing, Batch actions (rules), Capability matrix (before and after), Capability matrix: before and after, Data maintenance and permissions, Patient detail edits, Editing and bulk actions (InlineEdit, batch selection) (+2 more)

### Community 67 - "repository.ts"
Cohesion: 0.06
Nodes (40): AuditRepository, BatchOutcome, BatchParams, BatchRequest, BatchSample, BookedAtReceipt, ChangeStatusInput, DashboardQuery (+32 more)

### Community 68 - "NPM Scripts"
Cohesion: 0.29
Nodes (7): scripts, build, check:permissions, dev, lint, preview, typecheck

### Community 69 - "NewReferralPage.tsx"
Cohesion: 0.07
Nodes (36): useCreateNotification(), useStaff(), REFERRAL_SOURCES, isAuPhone(), ACCEPTED_TYPES_LABEL_STAFF, ALLOWED_MIME, MAX_FILE_BYTES, MAX_STAGED_FILES (+28 more)

### Community 70 - "sections.tsx"
Cohesion: 0.10
Nodes (21): router, Choice, Choices, EMPTY, useChoices(), PublicButton(), EMPTY_FORM, FormState (+13 more)

### Community 72 - "react"
Cohesion: 0.18
Nodes (27): react, react-router-dom, useAuth(), AuthCallbackPage(), AuthLayout(), AuthLoading(), ForgotPasswordPage(), RequireAuth() (+19 more)

### Community 73 - "vite.config.ts"
Cohesion: 0.20
Nodes (8): @tailwindcss/vite@^4.3.5, vite@^6.4.6, vite-plugin-pwa@^2.0.0, @vitejs/plugin-react@^4.7.0, @tailwindcss/vite, vite, vite-plugin-pwa, @vitejs/plugin-react

### Community 74 - "ReferrerDetailPage.tsx"
Cohesion: 0.28
Nodes (13): useNoticesPage(), useReferrerHistoryPage(), useReferrerHistoryStats(), ReferrerDetailPage(), conversionRate(), financialYearStart(), formatMonths(), formatRate() (+5 more)

### Community 75 - "phase4j_work_queue_rules.test.sql"
Cohesion: 0.83
Nodes (3): pg_temp.mk(), pg_temp.st(), t_j

### Community 76 - "SmsComposerDialog.tsx"
Cohesion: 0.14
Nodes (16): useDuePlan(), BatchResult, BatchSelection, SendNowResult, BatchDialogProps, STAGE_NAMES, Phase, plural() (+8 more)

### Community 79 - "button.tsx"
Cohesion: 0.15
Nodes (10): EVENTS, ButtonSize, ButtonVariant, sizes, variants, ChartPanel(), count, DashboardPage() (+2 more)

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
Cohesion: 0.12
Nodes (18): authorize(), current_staff_id(), guard_profile_change(), handle_new_user(), on_auth_user_created, on_auth_user_email_changed, permissions, profiles (+10 more)

### Community 85 - "zod"
Cohesion: 0.33
Nodes (5): zod@^3.25.76, zod, count, DashboardOverviewSchema, split

### Community 88 - "ImportReview.tsx"
Cohesion: 0.20
Nodes (13): ActiveFilterChip, EmptyState(), useImportRows(), ImportRowSortField, ListImportRowsQuery, ImportResult, Filter, FILTERS (+5 more)

### Community 89 - "list-controls.tsx"
Cohesion: 0.31
Nodes (8): describeSort(), SortOption, FilterGroup, MobileListControls(), MobileListControlsProps, SortSheet(), SortSheetProps, SectionSort()

### Community 90 - "audit_log"
Cohesion: 0.40
Nodes (5): audit_log, audit_log_at, audit_log_entity, audit_log_no_change, audit_log_no_truncate

### Community 92 - "referrers"
Cohesion: 0.25
Nodes (8): practices, practices_updated_at, referrers, referrers_name, referrers_practice, referrers_primary_clinic, referrers_primary_orthodontist, practices_name_postcode_norm

### Community 97 - "public.clinics"
Cohesion: 0.11
Nodes (26): api.lookups_get(), api.lookups_update(), public.referrer_validate(), api.referral_create_booked(), public.referral_clean_input(), public.sms_merge_values(), internal.public_form_choices(), api.lookups_get() (+18 more)

### Community 99 - "Shared components"
Cohesion: 0.17
Nodes (12): Actions: `ui/button.tsx`, Brand: `brand/wordmark.tsx`, Drawer: `features/queue/ReferralDrawer.tsx`, Feedback: `ui/toast.tsx`, Forms: `ui/forms.tsx`, Icons: `ui/icons.tsx`, Navigation and layout: `ui/tabs.tsx`, `ui/page-header.tsx`, `ui/split-view.tsx`, Overlays: `ui/overlays.tsx` (+4 more)

### Community 100 - "forms.tsx"
Cohesion: 0.14
Nodes (18): CheckboxProps, FieldContext, FieldContextValue, FieldProps, InputProps, RadioGroup(), RadioGroupProps, RadioOption (+10 more)

### Community 101 - "public.referrals_csv"
Cohesion: 0.25
Nodes (3): public.batch_selection_ids(), public.batch_skip_reason(), public.referrals_csv()

### Community 104 - "sections.tsx"
Cohesion: 0.09
Nodes (34): date-fns, CalendarDateField(), CalendarDateFieldProps, iso(), WEEKDAYS, CheckField(), CheckFieldProps, ChoiceGroup() (+26 more)

### Community 105 - "Shared components inventory"
Cohesion: 0.12
Nodes (19): Components and states, List filter standard (view cards), Server paging, sorting and filtering, Summary cards, pill filters and tabs, Shared components inventory, Actions (Button, IconButton), Brand (Wordmark, Monogram), Conventions (+11 more)

### Community 106 - "normalise.ts"
Cohesion: 0.11
Nodes (38): cellText(), channelFor(), CLINIC_UTC_OFFSET, dayNoonIso(), dayStartIso(), EXCEL_EPOCH_UTC, headerKey(), isAffirmativeOnly() (+30 more)

### Community 107 - "supabase/index.ts"
Cohesion: 0.08
Nodes (28): MasterLoadCounts, StageImportRow, ChunkSchema, imports, loadMasterPart(), MasterChunkSchema, MasterFinishSchema, retry() (+20 more)

### Community 109 - "phase3f_master.test.sql"
Cohesion: 0.47
Nodes (4): pg_temp.mid(), pg_temp.mlast(), t_ids, t_mres

### Community 114 - "import_rows"
Cohesion: 0.29
Nodes (7): import_rows, import_rows_batch_sheet_row, import_rows_referral, import_rows_row_hash, import_rows_applied_hash, import_rows_batch_key, import_rows_batch_seq

### Community 116 - "phase3e_import.test.sql"
Cohesion: 0.38
Nodes (4): pg_temp.icall(), pg_temp.iid(), t_chunk, t_ids

### Community 120 - "UsersTab.tsx"
Cohesion: 0.16
Nodes (21): useAddRegistrationDomain(), useCreateUser(), useDeleteUser(), useRefreshPeople(), useRegistrationDomains(), useRemoveRegistrationDomain(), useRoles(), useSetUserRole() (+13 more)

### Community 125 - "pg_temp.dcand"
Cohesion: 0.83
Nodes (3): pg_temp.dcand(), t_dash, t_ids

### Community 132 - "clinics"
Cohesion: 0.25
Nodes (8): clinic_aliases, clinic_aliases_clinic, clinic_aliases_lower_alias, clinic_roster, clinic_roster_clinic_day, clinic_roster_orthodontist, clinics, clinics_updated_at

## Ambiguous Edges - Review These
- `ReferralDrawer` → `Drawer slide-over panel`  [AMBIGUOUS]
  src/components/README.md · relation: conceptually_related_to
- `Brand commitments` → `Light colour tokens`  [AMBIGUOUS]
  DESIGN.md · relation: conceptually_related_to

## Knowledge Gaps
- **19 isolated node(s):** `Actions (Button, IconButton)`, `Brand (Wordmark, Monogram)`, `Conventions`, `Feedback (toasts)`, `Forms (Field, Input, Select, Checkbox, RadioGroup)` (+14 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 730 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **39 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `react` connect `react` to `ContactStepper.tsx`, `ReferralDetailView.tsx`, `cn`, `badges.tsx`, `TemplatesTab.tsx`, `CadenceTab.tsx`, `DashboardPage.tsx`, `ReferralsWorkspace.tsx`, `DoNotContactPage.tsx`, `ReferrerForm.tsx`, `AppShell.tsx`, `ReferrersPage.tsx`, `package.json`, `ReferrerPanel.tsx`, `notifyError`, `Field`, `data/hooks.ts`, `Button`, `BatchDialog.tsx`, `data-table.tsx`, `dependencies`, `inline-edit.tsx`, `TodayPage.tsx`, `auth.tsx`, `NoticesPage.tsx`, `NewReferralPage.tsx`, `sections.tsx`, `ReferrerDetailPage.tsx`, `SmsComposerDialog.tsx`, `button.tsx`, `ImportReview.tsx`, `list-controls.tsx`, `forms.tsx`, `sections.tsx`, `UsersTab.tsx`?**
  _High betweenness centrality (0.050) - this node is a cross-community bridge._
- **What connects `Actions (Button, IconButton)`, `Brand (Wordmark, Monogram)`, `Conventions` to the rest of the system?**
  _19 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `public.referrals` be split into smaller, more focused modules?**
  _Cohesion score 0.05576441102756892 - nodes in this community are weakly interconnected._
- **Why does `Queries, paging and the 1,000 row limit` connect `Shared components inventory` to `Supabase: Ethos Referrals`, `NoticesPage.tsx`, `ReferrerRepository`, `SmsRepository`?**
  _High betweenness centrality (0.026) - this node is a cross-community bridge._
- **Should `0001_schema.sql` be split into smaller, more focused modules?**
  _Cohesion score 0.12903225806451613 - nodes in this community are weakly interconnected._

### Low-confidence Hints
_AMBIGUOUS edges — the extractor was unsure. Verify before acting on these._

- **What is the exact relationship between `ReferralDrawer` and `Drawer slide-over panel`?**
  _Edge tagged AMBIGUOUS (relation: conceptually_related_to) - confidence is low._
- **What is the exact relationship between `Brand commitments` and `Light colour tokens`?**
  _Edge tagged AMBIGUOUS (relation: conceptually_related_to) - confidence is low._