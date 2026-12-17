# Graph Report - referral  (2026-12-08)

## Corpus Check
- 227 files · ~226,598 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 9 file(s) not represented in the graph (top: (none) 6, .example 1, .jsonc 1)

## Summary
- 2390 nodes · 6635 edges · 111 communities (87 shown, 24 thin omitted)
- Extraction: 99% EXTRACTED · 1% INFERRED · 0% AMBIGUOUS · INFERRED: 85 edges (avg confidence: 0.91)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `eda3e873`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- public.referrals
- TodayPage.tsx
- 0001_schema.sql
- parts.tsx
- Button
- entities.ts
- ReferralsWorkspace.tsx
- ReferrerForm.tsx
- dependencies
- public.referrers
- referrals.ts
- notifyError
- auth.tsx
- supabase/index.ts
- ReferrerRepository
- PatientDetailsPanel.tsx
- forms.tsx
- Queue Model
- DashboardPage.tsx
- enums.ts
- Supabase: Ethos Referrals
- 0015_import.sql
- Lint Tooling
- BatchDialog.tsx
- vite.config.ts
- Edge Functions (Cadence, Coax)
- LookupsTab.tsx
- TemplatesTab.tsx
- Queries, paging and the 1,000 row limit
- @radix-ui/react-slot@^1.5.0
- ImportRepository
- tracker.ts
- TypeScript Config
- Design system: Ethos Referrals
- Deployment Checklist
- normalise.ts
- Product Brand and Safety
- Button
- referrers
- Referral Repository
- StaffRole
- NoticeEmailDialog.tsx
- Ethos Referrals design system
- @hookform/resolvers
- domain/dashboard.ts
- useAuth
- sonner
- ReferrerDetailPage.tsx
- @radix-ui/react-radio-group
- DoNotContactPage.tsx
- referrer_history
- fields.tsx
- public.referrals_csv
- templates.ts
- domain/index.ts
- parse-client.ts
- @tanstack/react-virtual
- check-permissions.mjs
- ReferForm.tsx
- v_statuses
- SettingsPage.tsx
- list-controls.tsx
- NewReferralPage.tsx
- SmsRepository
- check-role-grid.ts
- contract.ts
- Batch Actions and Permissions
- data/hooks.ts
- NPM Scripts
- referrer_notifications
- Ethos Referrals design system
- referrer-master.ts
- anon
- Graphify Config
- Vite Env Types
- pg_temp.pubform
- sms_messages
- package.json
- set_updated_at
- 0002_auth_and_permissions.sql
- _helpers.sql
- pg_temp.timed
- AppShell.tsx
- audit_log
- next_reference_number
- orthodontists
- phase1_access.test.sql
- NoticesPage.tsx
- phase2d_checks.test.sql
- Shared components
- api.dashboard_metrics
- domain/index.ts
- StaffRole
- ReferralDetailView.tsx
- imports.ts
- form.ts
- phase3f_master.test.sql
- Field
- public.sms_messages
- phase2b_referrers.test.sql
- import_rows
- @radix-ui/react-tabs
- phase3e_import.test.sql
- kpi-card.tsx
- api.referrals_link_referrers

## God Nodes (most connected - your core abstractions)
1. `Button` - 95 edges
2. `react` - 79 edges
3. `cn()` - 78 edges
4. `ReferralDetailView()` - 64 edges
5. `notifyError()` - 61 edges
6. `Field()` - 56 edges
7. `TodayPage()` - 56 edges
8. `Input` - 56 edges
9. `notifySuccess()` - 55 edges
10. `ReferralsWorkspace()` - 53 edges

## Surprising Connections (you probably didn't know these)
- `9.4 Identity and safety` --references--> `maskPhone()`  [INFERRED]
  DESIGN.md → src/domain/helpers.ts
- `10.4 Bulk actions (selection and the batch bar)` --references--> `BatchSelection`  [INFERRED]
  DESIGN.md → src/data/repository.ts
- `Queries, paging and the 1,000 row limit` --references--> `ReferralRow`  [INFERRED]
  supabase/README.md → src/data/repository.ts
- `Queries, paging and the 1,000 row limit` --references--> `ReferralSortField`  [INFERRED]
  supabase/README.md → src/data/repository.ts
- `Queries, paging and the 1,000 row limit` --references--> `SmsRow`  [INFERRED]
  supabase/README.md → src/data/repository.ts

## Import Cycles
- None detected.

## Hyperedges (group relationships)
- **Public form isolation from the staff app and data** — docs_deploy_public_form, design_public_form, supabase_readme_security_model, product_platform_web [INFERRED 0.85]
- **Capability map enforced in UI, mock repository and database** — product_data_maintenance_and_permissions, product_capability_matrix, supabase_readme_permissions, supabase_readme_security_model [INFERRED 0.95]
- **Server paging pattern across design, data layer and components** — design_server_paging, supabase_readme_queries_paging_and_the_1_000_row_limit, src_components_readme_data_display, design_build_screen_checklist [INFERRED 0.95]

## Communities (111 total, 24 thin omitted)

### Community 0 - "public.referrals"
Cohesion: 0.05
Nodes (28): api.notice_create(), api.attachment_add(), api.attachment_remove(), api.attachments_list(), api.contact_log(), api.contacts_list(), api.contacts_list_all(), api.referral_get() (+20 more)

### Community 1 - "TodayPage.tsx"
Cohesion: 0.06
Nodes (40): Tooltip(), QueueCounts, QueueGroup, QueueRow, QueueSortField, defaultCutoverDay(), shortDate(), CLOSE_REASONS (+32 more)

### Community 2 - "0001_schema.sql"
Cohesion: 0.16
Nodes (25): attachments, attachments_referral, attachments_uploaded_by, contact_attempts, contact_attempts_referral, contact_attempts_sms, contact_attempts_staff_at, import_batches (+17 more)

### Community 3 - "parts.tsx"
Cohesion: 0.10
Nodes (28): 8. Status palette, MetaBadge(), OutcomeBadge(), SmsStatusBadge(), StatusBadge(), UrgentBadge(), DatePicker(), validate() (+20 more)

### Community 4 - "Button"
Cohesion: 0.10
Nodes (38): Button, Checkbox(), Textarea, hasInlineEdit(), Dialog(), DialogProps, escapeUnlessEditing(), PopoverProps (+30 more)

### Community 5 - "entities.ts"
Cohesion: 0.04
Nodes (50): AppSettings, AppSettingsSchema, AppUser, AppUserSchema, AppUserStatus, AppUserStatusSchema, Attachment, AttachmentSchema (+42 more)

### Community 6 - "ReferralsWorkspace.tsx"
Cohesion: 0.07
Nodes (34): 10.4 Bulk actions (selection and the batch bar), Editing: `ui/inline-edit.tsx`, `ui/batch-selection.tsx`, BatchBar(), BatchBarProps, PageSelectCheckbox(), RowSelectCheckbox(), SelectionApi, SelectionContext (+26 more)

### Community 7 - "ReferrerForm.tsx"
Cohesion: 0.09
Nodes (17): useCreatePractice(), useCreateReferrer(), usePracticeSearch(), useUpdatePractice(), useUpdateReferrer(), PracticeInput, ReferrerInput, practiceFieldsSchema (+9 more)

### Community 8 - "dependencies"
Cohesion: 0.08
Nodes (26): dependencies, cmdk@^1.1.1, date-fns@^4.4.0, @fontsource/figtree@^5.3.0, lucide-react@^1.80.0, @radix-ui/react-checkbox@^1.4.1, @radix-ui/react-dialog@^1.3.1, @radix-ui/react-popover@^1.3.1 (+18 more)

### Community 9 - "public.referrers"
Cohesion: 0.05
Nodes (39): api.notice_update(), api.notices_list(), api.notices_page(), api.practice_create(), api.practice_get(), api.practice_update(), api.practices_list(), api.practices_search() (+31 more)

### Community 10 - "referrals.ts"
Cohesion: 0.09
Nodes (15): ContactRepository, Page, QueuePage, ReferralQuery, AttachmentListSchema, BatchResultSchema, ContactListSchema, QueueCountsSchema (+7 more)

### Community 11 - "notifyError"
Cohesion: 0.09
Nodes (40): 10.1 State copy, 10. Components and states, notifyError(), notifySuccess(), showUndoToast(), useAddRegistrationDomain(), useRegistrationDomains(), useRemoveRegistrationDomain() (+32 more)

### Community 12 - "auth.tsx"
Cohesion: 0.13
Nodes (17): @tanstack/react-query@^5.108.4, @tanstack/react-query, AuthContext, AuthContextValue, AuthProvider(), AuthState, AuthStatus, KNOWN_PERMISSIONS (+9 more)

### Community 13 - "supabase/index.ts"
Cohesion: 0.05
Nodes (26): AuditRepository, DashboardRepository, LookupRepository, RegistrationDomain, SettingsRepository, StaffRepository, UserQuery, dashboard (+18 more)

### Community 15 - "PatientDetailsPanel.tsx"
Cohesion: 0.10
Nodes (11): InlineEdit(), commit(), finish(), InlineEditOption, InlineEditProps, beginInlineEdit(), endInlineEdit(), clinicName() (+3 more)

### Community 16 - "forms.tsx"
Cohesion: 0.12
Nodes (29): RadioGroup(), useLogContact(), useNow(), useSendSms(), useTextingEnabled(), Referral, ReferrerNotification, cadenceMergeValues() (+21 more)

### Community 17 - "Queue Model"
Cohesion: 0.08
Nodes (44): CLOSED_STATUSES, DEFAULT_CADENCE, isOpenStatus(), NextAction, nextAction(), stepDueAt(), trackerStageIndex(), CadenceSettings (+36 more)

### Community 18 - "DashboardPage.tsx"
Cohesion: 0.07
Nodes (44): DashboardQuery, CLINIC_TZ, BarItem, BarList(), ChartTable, Heatmap(), LineChart(), pathFor() (+36 more)

### Community 19 - "enums.ts"
Cohesion: 0.09
Nodes (22): AGE_GROUPS, AUDIT_ACTIONS, AuditAction, CADENCE_STEPS, CadenceStep, CLOSED_REASONS, CONTACT_CHANNELS, CONTACT_OUTCOMES (+14 more)

### Community 20 - "Supabase: Ethos Referrals"
Cohesion: 0.27
Nodes (10): Supabase deployment step, Constraints (cadence, duplicates, copy), Evidence on hand, Apply order, Dedupe, Environment variables, Layout (migrations, seed, functions), Open issues (+2 more)

### Community 21 - "0015_import.sql"
Cohesion: 0.15
Nodes (10): api.import_batches_list(), api.import_commit_chunk(), api.import_rollback_chunk(), api.import_rows_page(), api.import_stage_begin(), api.import_stage_finish(), api.import_stage_rows(), public.import_batch_json() (+2 more)

### Community 22 - "Lint Tooling"
Cohesion: 0.09
Nodes (25): devDependencies, eslint@^9.39.5, @eslint/js@^9.39.5, eslint-plugin-react-hooks@^5.2.0, eslint-plugin-react-refresh@^0.5.8, globals@^17.14.0, tailwindcss@^4.3.5, tsx@^4.23.15 (+17 more)

### Community 23 - "BatchDialog.tsx"
Cohesion: 0.12
Nodes (24): notifyWithAction(), useBatchPreview(), useBatchReferrals(), BATCH_MAX_ROWS, BatchParams, BatchRequest, BatchResult, BatchSelection (+16 more)

### Community 24 - "vite.config.ts"
Cohesion: 0.20
Nodes (8): @tailwindcss/vite@^4.3.5, vite@^6.4.6, vite-plugin-pwa@^2.0.0, @vitejs/plugin-react@^4.7.0, @tailwindcss/vite, vite, vite-plugin-pwa, @vitejs/plugin-react

### Community 25 - "Edge Functions (Cadence, Coax)"
Cohesion: 0.16
Nodes (10): CoaxEvent, isoDate, MAGIC, Payload, publicReferralSchema, constantTimeEquals(), corsHeaders(), json() (+2 more)

### Community 26 - "LookupsTab.tsx"
Cohesion: 0.17
Nodes (10): useUpdateLookups(), aliasesToText(), buildDraft(), Draft, LookupsEditor(), save(), LookupsTab(), parseAliases() (+2 more)

### Community 27 - "TemplatesTab.tsx"
Cohesion: 0.16
Nodes (16): useSaveTemplate(), ALLOWED, MERGE_FIELDS, renderPreview(), SmsCount, unknownFields(), Draft, GROUP (+8 more)

### Community 28 - "Queries, paging and the 1,000 row limit"
Cohesion: 0.29
Nodes (8): List filter standard (view cards), Server paging, sorting and filtering, Summary cards, pill filters and tabs, Data display (DataTable, ViewCards, Pager), Summary and filters (KpiCard, PillFilter), NoticeRow, ReferrerRow, Queries, paging and the 1,000 row limit

### Community 31 - "tracker.ts"
Cohesion: 0.13
Nodes (22): Clinic, ClinicAlias, NewReferral, OrthoAlias, Orthodontist, Staff, ContactChannel, ContactOutcome (+14 more)

### Community 32 - "TypeScript Config"
Cohesion: 0.09
Nodes (21): compilerOptions, allowImportingTsExtensions, baseUrl, isolatedModules, jsx, lib, module, moduleResolution (+13 more)

### Community 33 - "Design system: Ethos Referrals"
Cohesion: 0.08
Nodes (24): 10.5 Inline editing (record fields), 11. Interaction rules, 12. Public referral form (`refer.html`), 13. Copy rules, 14. How to build a screen, 15. Files, 1. Direction, 2.1 Light (default) (+16 more)

### Community 34 - "Deployment Checklist"
Cohesion: 0.18
Nodes (13): Public referral form (refer.html), 1. Staff app (`referrals.`), 2. Public referral form (`refer.`), 3. Supabase (once the adapter is live), 4. Checks before go live, Checks before go live, Deploying Ethos Referrals, Public referral form deployment (refer hostname) (+5 more)

### Community 35 - "normalise.ts"
Cohesion: 0.13
Nodes (33): cellText(), channelFor(), CLINIC_UTC_OFFSET, dayNoonIso(), dayStartIso(), EXCEL_EPOCH_UTC, headerKey(), isAffirmativeOnly() (+25 more)

### Community 36 - "Product Brand and Safety"
Cohesion: 0.14
Nodes (17): Icons (Lucide), Identity and safety, Ethos Referrals product, Accessibility and Inclusion, Capabilities in the prototype, Capabilities and Constraints, Evidence on Hand, Operating context (+9 more)

### Community 37 - "Button"
Cohesion: 0.09
Nodes (27): useCommitImport(), useCommitMaster(), useInvalidateReferralWorld(), useLinkReferrers(), useSetAgeGroupOverride(), useStageImport(), useUpdateReferralDetails(), MasterLoadProgress (+19 more)

### Community 38 - "referrers"
Cohesion: 0.25
Nodes (8): practices, practices_updated_at, referrers, referrers_name, referrers_practice, referrers_primary_clinic, referrers_primary_orthodontist, practices_name_postcode_norm

### Community 41 - "NoticeEmailDialog.tsx"
Cohesion: 0.19
Nodes (15): useUpdateNotification(), NoticeTemplate, ReferrerNotificationKind, DEFAULT_NOTICE_TEMPLATES, mailtoHref(), MISSING_INFO_OPTIONS, missingItemsText(), NOTICE_KIND_LABELS (+7 more)

### Community 42 - "Ethos Referrals design system"
Cohesion: 0.12
Nodes (18): Ethos Referrals design system, How to build a screen checklist, Dark colour tokens, Light colour tokens, Colour tokens (palette v2), Copy rules, Drawer slide-over panel, Design system files (+10 more)

### Community 44 - "domain/dashboard.ts"
Cohesion: 0.18
Nodes (10): count, countRow, DashboardMetrics, DashboardMetricsSchema, DashboardSplit, dayRange, labelCount, PeriodKpis (+2 more)

### Community 45 - "useAuth"
Cohesion: 0.11
Nodes (7): react, useAuth(), RequireAuth(), RequirePermission(), COPY, NoAccessPage(), page()

### Community 47 - "ReferrerDetailPage.tsx"
Cohesion: 0.12
Nodes (26): PageHeader(), PageHeaderProps, PillFilter(), useReferrerHistoryPage(), useReferrerHistoryStats(), useReferrers(), useReferrerTypes(), PAGE_SIZE (+18 more)

### Community 49 - "DoNotContactPage.tsx"
Cohesion: 0.12
Nodes (28): Combobox(), choose(), onKeyDown(), ComboboxOption, ComboboxProps, Select, useControlProps(), useFieldContext() (+20 more)

### Community 50 - "referrer_history"
Cohesion: 0.20
Nodes (10): clinic_aliases, clinic_aliases_clinic, clinic_aliases_lower_alias, clinics, clinics_updated_at, referrer_history, referrer_history_clinic, referrer_history_orthodontist (+2 more)

### Community 51 - "fields.tsx"
Cohesion: 0.10
Nodes (29): CheckField(), CheckFieldProps, ChoiceGroup(), ChoiceOption, describedBy(), FieldShell(), FieldShellProps, SelectField() (+21 more)

### Community 52 - "public.referrals_csv"
Cohesion: 0.18
Nodes (4): api.referrals_export_csv(), public.batch_selection_ids(), public.batch_skip_reason(), public.referrals_csv()

### Community 53 - "templates.ts"
Cohesion: 0.27
Nodes (10): SmsTemplate, DEFAULT_SMS_TEMPLATES, LEGACY_TOKENS, MergeValues, normaliseValues(), renderSmsBody(), renderTemplate(), resolveToken() (+2 more)

### Community 54 - "domain/index.ts"
Cohesion: 0.16
Nodes (16): matchNames(), normaliseName(), possibleDuplicates(), REFERRER_MASTER_SHEET_NAMES, TRACKER_SHEET_NAMES, nameKey(), firstScore(), IndexedReferrer (+8 more)

### Community 55 - "parse-client.ts"
Cohesion: 0.23
Nodes (15): MasterLoad, Practice, Referrer, ReferrerHistory, scope, MasterSummary, ParseOutput, WorkerIn (+7 more)

### Community 57 - "check-permissions.mjs"
Cohesion: 0.09
Nodes (18): app, block(), db, grants(), grantsIn(), helpers, problems, quoted() (+10 more)

### Community 58 - "ReferForm.tsx"
Cohesion: 0.09
Nodes (23): router, Choice, Choices, EMPTY, useChoices(), PublicReferralPayload, PublicButton(), EMPTY_FORM (+15 more)

### Community 60 - "SettingsPage.tsx"
Cohesion: 0.11
Nodes (26): SaveBar(), SaveBarProps, KeyValueProps, PanelProps, Skeleton(), useSettings(), useSmsTemplates(), useUpdateSettings() (+18 more)

### Community 61 - "list-controls.tsx"
Cohesion: 0.27
Nodes (9): describeSort(), SortOption, ActiveFilterChip, FilterGroup, MobileListControls(), MobileListControlsProps, SortSheet(), SortSheetProps (+1 more)

### Community 62 - "NewReferralPage.tsx"
Cohesion: 0.05
Nodes (37): useAddAttachment(), useCreateBooked(), useCreateNotification(), useCreateReferral(), useStaff(), ACCEPTED_TYPES_LABEL_STAFF, ALLOWED_MIME, MAX_FILE_BYTES (+29 more)

### Community 63 - "SmsRepository"
Cohesion: 0.13
Nodes (6): SmsQuery, SmsRepository, SmsRow, RawPage, smsActions, SmsRowSchema

### Community 64 - "check-role-grid.ts"
Cohesion: 0.07
Nodes (23): catalogue, off, on, unchanged, CheckboxProps, controlClass, FieldContext, FieldContextValue (+15 more)

### Community 65 - "contract.ts"
Cohesion: 0.31
Nodes (8): isoDate, publicReferralSchema, ACCEPTED_FILE_TYPES, ATTACHMENT_KINDS, MAX_FILE_BYTES, MAX_FILES, NEAREST_CLINIC, NEXT_AVAILABLE_ORTHO

### Community 66 - "Batch Actions and Permissions"
Cohesion: 0.22
Nodes (10): Bulk actions, Inline editing, Batch actions (rules), Capability matrix (before and after), Capability matrix: before and after, Data maintenance and permissions, Patient detail edits, Editing and bulk actions (InlineEdit, batch selection) (+2 more)

### Community 67 - "data/hooks.ts"
Cohesion: 0.05
Nodes (34): clockListeners, clockNow, LIVE, queryKeys, subscribeClock(), data, BatchOutcome, BatchSample (+26 more)

### Community 68 - "NPM Scripts"
Cohesion: 0.29
Nodes (7): scripts, build, check:permissions, dev, lint, preview, typecheck

### Community 70 - "referrer_notifications"
Cohesion: 0.33
Nodes (6): referrer_notifications, referrer_notifications_created_by, referrer_notifications_referral, referrer_notifications_referrer, referrer_notifications_sent_by, referrer_notifications_status

### Community 71 - "Ethos Referrals design system"
Cohesion: 0.18
Nodes (11): Components and states, Shared components inventory, Actions (Button, IconButton), Brand (Wordmark, Monogram), Conventions, ReferralDrawer, Feedback (toasts), Forms (Field, Input, Select, Checkbox, RadioGroup) (+3 more)

### Community 74 - "referrer-master.ts"
Cohesion: 0.23
Nodes (15): codeKey(), hashString(), parsePhoneCell(), col(), edgeKey(), get(), intOf(), nameKey() (+7 more)

### Community 75 - "anon"
Cohesion: 0.07
Nodes (33): audit_log_immutable(), api.app_bootstrap(), api.roles_list(), api.user_link_staff(), api.user_set_role(), api.user_set_status(), api.users_list(), api.audit_list() (+25 more)

### Community 79 - "pg_temp.pubform"
Cohesion: 0.09
Nodes (8): internal.public_referral_create(), internal.public_referral_create(), pg_temp.pubform(), t_ids, t_pub, pg_temp.prac(), t_dated, t_short

### Community 81 - "sms_messages"
Cohesion: 0.33
Nodes (6): sms_messages, sms_messages_referral, sms_messages_reply, sms_messages_review, sms_messages_status, sms_messages_template

### Community 82 - "package.json"
Cohesion: 0.12
Nodes (16): clsx@^2.1.1, @fontsource/montserrat@^5.3.0, @fontsource/quicksand@^5.3.0, @radix-ui/react-tooltip@^1.4.1, react-dom@^18.3.1, react-hook-form@^7.92.0, name, private (+8 more)

### Community 83 - "set_updated_at"
Cohesion: 0.18
Nodes (12): app_settings, app_settings_updated_at, cadence_steps, cadence_steps_template, cadence_steps_updated_at, notice_templates, notice_templates_updated_at, referrers_updated_at (+4 more)

### Community 84 - "0002_auth_and_permissions.sql"
Cohesion: 0.08
Nodes (25): current_staff_id(), guard_profile_change(), handle_new_user(), make_unique_initials(), on_auth_user_created, on_auth_user_email_changed, permissions, profiles (+17 more)

### Community 87 - "_helpers.sql"
Cohesion: 0.18
Nodes (7): authorize(), pg_temp.as_owner(), pg_temp.check_true(), pg_temp.expect_error(), t_log, t_vars, pg_temp.agent_has()

### Community 88 - "pg_temp.timed"
Cohesion: 0.43
Nodes (4): pg_temp.mk(), pg_temp.tid(), pg_temp.timed(), t_ids

### Community 89 - "AppShell.tsx"
Cohesion: 0.08
Nodes (35): cmdk, AccountMenu(), AppShell(), BottomLink(), initialsOf(), isActive(), MoreGroup(), SideLink() (+27 more)

### Community 90 - "audit_log"
Cohesion: 0.40
Nodes (5): audit_log, audit_log_at, audit_log_entity, audit_log_no_change, audit_log_no_truncate

### Community 92 - "orthodontists"
Cohesion: 0.25
Nodes (8): clinic_roster, clinic_roster_clinic_day, clinic_roster_orthodontist, ortho_aliases, ortho_aliases_lower_alias, ortho_aliases_orthodontist, orthodontists, orthodontists_updated_at

### Community 96 - "NoticesPage.tsx"
Cohesion: 0.07
Nodes (42): 10.3 Lists: server paging, sorting and filtering (default for every list screen), @tanstack/react-table, Data display: `ui/data-table.tsx`, `ui/timeline.tsx`, `ui/surfaces.tsx`, columnLabel(), DataTable(), DataTableProps, hasAccessor(), headerWidth() (+34 more)

### Community 99 - "Shared components"
Cohesion: 0.17
Nodes (12): Actions: `ui/button.tsx`, Brand: `brand/wordmark.tsx`, Drawer: `features/queue/ReferralDrawer.tsx`, Feedback: `ui/toast.tsx`, Forms: `ui/forms.tsx`, Icons: `ui/icons.tsx`, Navigation and layout: `ui/tabs.tsx`, `ui/page-header.tsx`, `ui/split-view.tsx`, Overlays: `ui/overlays.tsx` (+4 more)

### Community 101 - "domain/index.ts"
Cohesion: 0.08
Nodes (34): BadgeProps, toneClass, ButtonProps, ButtonSize, ButtonVariant, IconButtonProps, sizes, variants (+26 more)

### Community 105 - "StaffRole"
Cohesion: 0.67
Nodes (3): Bootstrap, RoleInfo, StaffRole

### Community 106 - "ReferralDetailView.tsx"
Cohesion: 0.12
Nodes (36): Monogram(), Wordmark(), Badge(), IconButton, Sheet(), Kbd(), KeyValue(), Tabs (+28 more)

### Community 107 - "imports.ts"
Cohesion: 0.07
Nodes (23): zod@^3.25.76, zod, MasterLoadCounts, StageImportRow, ChunkSchema, imports, loadMasterPart(), MasterChunkSchema (+15 more)

### Community 108 - "form.ts"
Cohesion: 0.13
Nodes (24): date-fns, dedupeKey(), digitsOnly(), isAuMobile(), isAuPhone(), maskPhone(), monthOfRange(), monthRange() (+16 more)

### Community 109 - "phase3f_master.test.sql"
Cohesion: 0.47
Nodes (4): pg_temp.mid(), pg_temp.mlast(), t_ids, t_mres

### Community 110 - "Field"
Cohesion: 0.17
Nodes (29): react-router-dom, AuthCallbackPage(), AuthLayout(), AuthLoading(), ForgotPasswordPage(), submit(), LoginPage(), PasswordLogin() (+21 more)

### Community 111 - "public.sms_messages"
Cohesion: 0.11
Nodes (16): audit_log_entity_id, public.apply_status_change(), api.sms_list(), api.sms_link_inbound(), api.sms_resend(), api.sms_resolve_review(), api.sms_send(), public.messaging_enabled() (+8 more)

### Community 114 - "import_rows"
Cohesion: 0.29
Nodes (7): import_rows, import_rows_batch_sheet_row, import_rows_referral, import_rows_row_hash, import_rows_applied_hash, import_rows_batch_key, import_rows_batch_seq

### Community 116 - "phase3e_import.test.sql"
Cohesion: 0.38
Nodes (4): pg_temp.icall(), pg_temp.iid(), t_chunk, t_ids

### Community 118 - "kpi-card.tsx"
Cohesion: 0.33
Nodes (7): 10.2 Patterns: summary cards, pill filters and tabs, KPI_NUMBER_TONE, KpiCard(), KpiCardProps, SoftTone, ViewCardItem, ViewCards()

### Community 124 - "api.referrals_link_referrers"
Cohesion: 0.25
Nodes (3): api.referrals_link_referrers(), api.referrals_link_referrers(), api.referrals_link_referrers()

## Ambiguous Edges - Review These
- `Brand commitments` → `Light colour tokens`  [AMBIGUOUS]
  DESIGN.md · relation: conceptually_related_to
- `Drawer slide-over panel` → `ReferralDrawer`  [AMBIGUOUS]
  src/components/README.md · relation: conceptually_related_to

## Knowledge Gaps
- **19 isolated node(s):** `Checks before go live`, `Rollback`, `Layout (migrations, seed, functions)`, `Capabilities in the prototype`, `Product purpose` (+14 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 788 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **24 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `react` connect `useAuth` to `TodayPage.tsx`, `parts.tsx`, `Button`, `ReferralsWorkspace.tsx`, `ReferrerForm.tsx`, `dependencies`, `notifyError`, `auth.tsx`, `PatientDetailsPanel.tsx`, `forms.tsx`, `DashboardPage.tsx`, `BatchDialog.tsx`, `LookupsTab.tsx`, `TemplatesTab.tsx`, `Button`, `NoticeEmailDialog.tsx`, `ReferrerDetailPage.tsx`, `DoNotContactPage.tsx`, `fields.tsx`, `ReferForm.tsx`, `SettingsPage.tsx`, `list-controls.tsx`, `NewReferralPage.tsx`, `check-role-grid.ts`, `data/hooks.ts`, `package.json`, `AppShell.tsx`, `NoticesPage.tsx`, `domain/index.ts`, `ReferralDetailView.tsx`, `form.ts`, `Field`?**
  _High betweenness centrality (0.061) - this node is a cross-community bridge._
- **What connects `Checks before go live`, `Rollback`, `Layout (migrations, seed, functions)` to the rest of the system?**
  _19 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `public.referrals` be split into smaller, more focused modules?**
  _Cohesion score 0.05323653962492438 - nodes in this community are weakly interconnected._
- **Why does `Design system: Ethos Referrals` connect `Design system: Ethos Referrals` to `NoticesPage.tsx`, `parts.tsx`, `ReferralsWorkspace.tsx`, `Ethos Referrals design system`, `notifyError`, `kpi-card.tsx`?**
  _High betweenness centrality (0.035) - this node is a cross-community bridge._
- **Should `TodayPage.tsx` be split into smaller, more focused modules?**
  _Cohesion score 0.0636734693877551 - nodes in this community are weakly interconnected._

### Low-confidence Hints
_AMBIGUOUS edges — the extractor was unsure. Verify before acting on these._

- **What is the exact relationship between `Brand commitments` and `Light colour tokens`?**
  _Edge tagged AMBIGUOUS (relation: conceptually_related_to) - confidence is low._
- **What is the exact relationship between `Drawer slide-over panel` and `ReferralDrawer`?**
  _Edge tagged AMBIGUOUS (relation: conceptually_related_to) - confidence is low._