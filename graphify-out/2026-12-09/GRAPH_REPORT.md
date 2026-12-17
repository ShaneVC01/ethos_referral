# Graph Report - referral  (2026-12-09)

## Corpus Check
- 233 files · ~232,762 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 9 file(s) not represented in the graph (top: (none) 6, .example 1, .jsonc 1)

## Summary
- 2417 nodes · 6737 edges · 118 communities (100 shown, 18 thin omitted)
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
- badges.tsx
- NoticesPage.tsx
- entities.ts
- ReferralsWorkspace.tsx
- data/hooks.ts
- package.json
- public.referrers
- referrals.ts
- notifyError
- auth.tsx
- supabase/index.ts
- ReferrerRepository
- ReferrerPanel.tsx
- LogOutcomeSheet.tsx
- Queue Model
- DashboardPage.tsx
- 0007_referrers_practices_notices.sql
- batch-selection.tsx
- list-controls.tsx
- Lint Tooling
- BatchDialog.tsx
- vite.config.ts
- Edge Functions (Cadence, Coax)
- ReferralsWorkspace
- TemplatesTab.tsx
- overlays.tsx
- sections.tsx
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
- Button
- Ethos Referrals design system
- permissions.ts
- domain/dashboard.ts
- useAuth
- main.tsx
- ReferrerDetailPage.tsx
- cn
- useNow
- referrer_history
- fields.tsx
- useServerList
- templates.ts
- src/import/index.ts
- parse-client.ts
- ContactStepper.tsx
- check-permissions.mjs
- ReferForm.tsx
- api.sms_list
- SettingsPage.tsx
- supabase/dashboard.ts
- NewReferralPage.tsx
- SmsRepository
- RolesTab.tsx
- contract.ts
- Batch Actions and Permissions
- data/hooks.ts
- NPM Scripts
- referrer-master.ts
- domain/index.ts
- CalendarDateField.tsx
- TodayPage
- button.tsx
- helpers.ts
- anon
- Graphify Config
- Vite Env Types
- pg_temp.pubform
- sms_messages
- ReferralFormPage.tsx
- set_updated_at
- 0002_auth_and_permissions.sql
- _helpers.sql
- pill-filter.tsx
- Colour tokens (palette v2)
- AppShell.tsx
- audit_log
- next_reference_number
- orthodontists
- phase1_access.test.sql
- ImportReview.tsx
- Supabase: Ethos Referrals
- phase2d_checks.test.sql
- Shared components
- choices.ts
- notices.ts
- BatchMenu.tsx
- supabase/index.ts
- ReferralDetailView.tsx
- imports.ts
- form.ts
- phase3f_master.test.sql
- queue/index.ts
- public.sms_messages
- phase2b_referrers.test.sql
- referrer_notifications
- import_rows
- LineChart
- phase3e_import.test.sql
- 0015_import.sql

## God Nodes (most connected - your core abstractions)
1. `Button` - 98 edges
2. `react` - 80 edges
3. `cn()` - 78 edges
4. `notifyError()` - 64 edges
5. `ReferralDetailView()` - 60 edges
6. `Field()` - 59 edges
7. `notifySuccess()` - 58 edges
8. `Input` - 57 edges
9. `TodayPage()` - 56 edges
10. `ReferralsWorkspace()` - 53 edges

## Surprising Connections (you probably didn't know these)
- `10.2 Patterns: summary cards, pill filters and tabs` --references--> `ViewCards()`  [INFERRED]
  DESIGN.md → src/components/ui/view-cards.tsx
- `9.4 Identity and safety` --references--> `maskPhone()`  [INFERRED]
  DESIGN.md → src/domain/helpers.ts
- `10.4 Bulk actions (selection and the batch bar)` --references--> `BatchSelection`  [INFERRED]
  DESIGN.md → src/data/repository.ts
- `10.3 Lists: server paging, sorting and filtering (default for every list screen)` --references--> `ReferralRow`  [INFERRED]
  DESIGN.md → src/data/repository.ts
- `10. Components and states` --references--> `showUndoToast()`  [INFERRED]
  DESIGN.md → src/components/ui/toast.tsx

## Import Cycles
- None detected.

## Hyperedges (group relationships)
- **Public form isolation from the staff app and data** — docs_deploy_public_form, design_public_form, supabase_readme_security_model, product_platform_web [INFERRED 0.85]
- **Capability map enforced in UI, mock repository and database** — product_data_maintenance_and_permissions, product_capability_matrix, supabase_readme_permissions, supabase_readme_security_model [INFERRED 0.95]
- **Server paging pattern across design, data layer and components** — design_server_paging, supabase_readme_queries_paging_and_the_1_000_row_limit, src_components_readme_data_display, design_build_screen_checklist [INFERRED 0.95]

## Communities (118 total, 18 thin omitted)

### Community 0 - "public.referrals"
Cohesion: 0.06
Nodes (27): api.referrer_get(), api.referrer_update(), api.attachment_add(), api.attachment_remove(), api.attachments_list(), api.contact_log(), api.contacts_list(), api.contacts_list_all() (+19 more)

### Community 1 - "TodayPage.tsx"
Cohesion: 0.09
Nodes (27): Tooltip(), QueueCounts, QueueGroup, QueueRow, QueueSortField, shortDate(), ReasonKind, CLOSE_REASONS (+19 more)

### Community 2 - "0001_schema.sql"
Cohesion: 0.16
Nodes (25): attachments, attachments_referral, attachments_uploaded_by, contact_attempts, contact_attempts_referral, contact_attempts_sms, contact_attempts_staff_at, import_batches (+17 more)

### Community 3 - "badges.tsx"
Cohesion: 0.19
Nodes (14): BadgeProps, toneClass, UrgentBadge(), PatientIdentityProps, AGE_GROUP_LABELS, Meta, OUTCOME_META, SMS_STATUS_META (+6 more)

### Community 4 - "NoticesPage.tsx"
Cohesion: 0.10
Nodes (33): PageHeader(), EmptyState(), Tabs, TabsContent(), TabsList(), TabsTrigger(), useLinkInbound(), usePractice() (+25 more)

### Community 5 - "entities.ts"
Cohesion: 0.03
Nodes (79): Bootstrap, AppSettings, AppSettingsSchema, AppUser, AppUserSchema, AppUserStatus, AppUserStatusSchema, Attachment (+71 more)

### Community 6 - "ReferralsWorkspace.tsx"
Cohesion: 0.08
Nodes (22): Select, FilterGroup, MonthPicker(), MonthPickerProps, formatMonth(), COLUMNS, EMPTY_FILTERS, Filters (+14 more)

### Community 7 - "data/hooks.ts"
Cohesion: 0.06
Nodes (35): clockListeners, clockNow, queryKeys, subscribeClock(), useBatchReferrals(), useCommitImport(), useCommitMaster(), useCreateBooked() (+27 more)

### Community 8 - "package.json"
Cohesion: 0.06
Nodes (43): dependencies, clsx@^2.1.1, cmdk@^1.1.1, date-fns@^4.4.0, @hookform/resolvers@^3.10.0, lucide-react@^1.80.0, @radix-ui/react-checkbox@^1.4.1, @radix-ui/react-dialog@^1.3.1 (+35 more)

### Community 9 - "public.referrers"
Cohesion: 0.09
Nodes (22): api.referrer_create(), api.referrer_history_page(), public.referrer_validate(), api.referral_create_booked(), api.referral_possible_duplicates(), api.referral_update_details(), api.referrals_export_csv(), api.referrals_list() (+14 more)

### Community 10 - "referrals.ts"
Cohesion: 0.09
Nodes (15): ContactRepository, Page, QueuePage, ReferralQuery, AttachmentListSchema, BatchResultSchema, ContactListSchema, QueueCountsSchema (+7 more)

### Community 11 - "notifyError"
Cohesion: 0.09
Nodes (35): 10.1 State copy, 10. Components and states, notifyError(), notifySuccess(), useAddRegistrationDomain(), useRegistrationDomains(), useRemoveRegistrationDomain(), useRoles() (+27 more)

### Community 12 - "auth.tsx"
Cohesion: 0.20
Nodes (13): AuthContext, AuthContextValue, AuthProvider(), AuthState, AuthStatus, KNOWN_PERMISSIONS, NoAccessReason, ROLE_LABELS (+5 more)

### Community 13 - "supabase/index.ts"
Cohesion: 0.06
Nodes (13): AuditRepository, LookupRepository, SettingsRepository, StaffRepository, audit, AuditListSchema, lookups, LookupsSchema (+5 more)

### Community 15 - "ReferrerPanel.tsx"
Cohesion: 0.10
Nodes (24): Combobox(), choose(), onKeyDown(), ComboboxOption, ComboboxProps, KeyValue(), useLookups(), usePracticeMap() (+16 more)

### Community 16 - "LogOutcomeSheet.tsx"
Cohesion: 0.12
Nodes (29): RadioGroup(), PatientIdentity(), useChangeStatus(), useLogContact(), useSendSms(), useSmsTemplates(), useTextingEnabled(), formatAuMobile() (+21 more)

### Community 17 - "Queue Model"
Cohesion: 0.09
Nodes (37): CLOSED_STATUSES, DEFAULT_CADENCE, isOpenStatus(), NextAction, nextAction(), stepDueAt(), TRACKER_STAGE_LABELS, trackerStageIndex() (+29 more)

### Community 18 - "DashboardPage.tsx"
Cohesion: 0.11
Nodes (28): BarItem, BarList(), ChartPanel(), ChartTable, Heatmap(), LineSeries, bookedSub(), DashboardBody() (+20 more)

### Community 19 - "0007_referrers_practices_notices.sql"
Cohesion: 0.07
Nodes (17): api.notice_create(), api.notice_update(), api.notices_list(), api.notices_page(), api.practice_create(), api.practice_get(), api.practice_update(), api.practices_list() (+9 more)

### Community 20 - "batch-selection.tsx"
Cohesion: 0.26
Nodes (10): 10.4 Bulk actions (selection and the batch bar), Editing: `ui/inline-edit.tsx`, `ui/batch-selection.tsx`, BatchBar(), BatchBarProps, PageSelectCheckbox(), RowSelectCheckbox(), SelectionApi, SelectionContext (+2 more)

### Community 21 - "list-controls.tsx"
Cohesion: 0.43
Nodes (6): SortOption, MobileListControls(), MobileListControlsProps, SortSheet(), SortSheetProps, Sheet()

### Community 22 - "Lint Tooling"
Cohesion: 0.09
Nodes (25): devDependencies, eslint@^9.39.5, @eslint/js@^9.39.5, eslint-plugin-react-hooks@^5.2.0, eslint-plugin-react-refresh@^0.5.8, globals@^17.14.0, tailwindcss@^4.3.5, tsx@^4.23.15 (+17 more)

### Community 23 - "BatchDialog.tsx"
Cohesion: 0.12
Nodes (21): notifyWithAction(), useBatchPreview(), BATCH_MAX_ROWS, BatchParams, BatchRequest, BatchResult, BatchSelection, BatchSkip (+13 more)

### Community 24 - "vite.config.ts"
Cohesion: 0.20
Nodes (8): @tailwindcss/vite@^4.3.5, vite@^6.4.6, vite-plugin-pwa@^2.0.0, @vitejs/plugin-react@^4.7.0, @tailwindcss/vite, vite, vite-plugin-pwa, @vitejs/plugin-react

### Community 25 - "Edge Functions (Cadence, Coax)"
Cohesion: 0.16
Nodes (10): CoaxEvent, isoDate, MAGIC, Payload, publicReferralSchema, constantTimeEquals(), corsHeaders(), json() (+2 more)

### Community 26 - "ReferralsWorkspace"
Cohesion: 0.14
Nodes (18): 8. Status palette, MetaBadge(), OutcomeBadge(), SmsStatusBadge(), StatusBadge(), DatePicker(), validate(), formatAuDate() (+10 more)

### Community 27 - "TemplatesTab.tsx"
Cohesion: 0.15
Nodes (15): Lookups, useSaveTemplate(), useUpdateLookups(), renderPreview(), unknownFields(), Draft, GROUP, ORDER (+7 more)

### Community 28 - "overlays.tsx"
Cohesion: 0.31
Nodes (7): InlineEdit(), commit(), finish(), InlineEditOption, InlineEditProps, beginInlineEdit(), endInlineEdit()

### Community 29 - "sections.tsx"
Cohesion: 0.27
Nodes (11): CheckField(), ChoiceGroup(), UploadedFile, AttachmentKind, ConsentSection(), FilesSectionProps, WhoSection(), loadScript() (+3 more)

### Community 31 - "tracker.ts"
Cohesion: 0.15
Nodes (20): Clinic, ClinicAlias, NewReferral, OrthoAlias, Orthodontist, Staff, ContactChannel, ContactOutcome (+12 more)

### Community 32 - "TypeScript Config"
Cohesion: 0.09
Nodes (21): compilerOptions, allowImportingTsExtensions, baseUrl, isolatedModules, jsx, lib, module, moduleResolution (+13 more)

### Community 33 - "Design system: Ethos Referrals"
Cohesion: 0.08
Nodes (27): 10.2 Patterns: summary cards, pill filters and tabs, 10.5 Inline editing (record fields), 11. Interaction rules, 12. Public referral form (`refer.html`), 13. Copy rules, 14. How to build a screen, 15. Files, 1. Direction (+19 more)

### Community 34 - "Deployment Checklist"
Cohesion: 0.20
Nodes (12): Public referral form (refer.html), 1. Staff app (`referrals.`), 2. Public referral form (`refer.`), 3. Supabase (once the adapter is live), 4. Checks before go live, Checks before go live, Deploying Ethos Referrals, Public referral form deployment (refer hostname) (+4 more)

### Community 35 - "normalise.ts"
Cohesion: 0.12
Nodes (37): cellText(), channelFor(), CLINIC_UTC_OFFSET, dayNoonIso(), dayStartIso(), EXCEL_EPOCH_UTC, headerKey(), isAffirmativeOnly() (+29 more)

### Community 36 - "Product Brand and Safety"
Cohesion: 0.16
Nodes (16): Identity and safety, Ethos Referrals product, Accessibility and Inclusion, Brand commitments, Capabilities in the prototype, Capabilities and Constraints, Evidence on Hand, Operating context (+8 more)

### Community 37 - "Button"
Cohesion: 0.11
Nodes (28): useImportBatches(), useLinkReferrers(), useRollbackImport(), useStageImport(), MasterLoadProgress, MasterLoadResult, formatDateTime(), BatchHistory() (+20 more)

### Community 38 - "referrers"
Cohesion: 0.25
Nodes (8): practices, practices_updated_at, referrers, referrers_name, referrers_practice, referrers_primary_clinic, referrers_primary_orthodontist, practices_name_postcode_norm

### Community 41 - "Button"
Cohesion: 0.09
Nodes (45): Button, DatePickerProps, Checkbox(), CheckboxProps, controlClass, Field(), FieldContext, FieldContextValue (+37 more)

### Community 42 - "Ethos Referrals design system"
Cohesion: 0.09
Nodes (29): Ethos Referrals design system, How to build a screen checklist, Components and states, Copy rules, Drawer slide-over panel, Design system files, Icons (Lucide), Layout and navigation (+21 more)

### Community 43 - "permissions.ts"
Cohesion: 0.13
Nodes (18): CommandPaletteProps, NAV_GROUPS, NAV_ITEMS, NavGroup, NavItem, AGENT, canDo(), canDoAny() (+10 more)

### Community 44 - "domain/dashboard.ts"
Cohesion: 0.15
Nodes (12): zod@^3.25.76, zod, count, countRow, DashboardMetrics, DashboardMetricsSchema, DashboardSplit, dayRange (+4 more)

### Community 45 - "useAuth"
Cohesion: 0.09
Nodes (33): react-router-dom, useAuth(), AuthCallbackPage(), AuthLayout(), AuthLoading(), ForgotPasswordPage(), submit(), RequireAuth() (+25 more)

### Community 46 - "main.tsx"
Cohesion: 0.15
Nodes (10): @fontsource/figtree@^5.3.0, react-dom@^18.3.1, sonner@^2.0.8, @tanstack/react-query@^5.108.4, @fontsource/figtree, react-dom, sonner, @tanstack/react-query (+2 more)

### Community 47 - "ReferrerDetailPage.tsx"
Cohesion: 0.12
Nodes (26): Badge(), describeSort(), useNoticesPage(), useReferrerHistoryPage(), useReferrerHistoryStats(), useReferrers(), HistorySortField, ReferrerSortField (+18 more)

### Community 48 - "cn"
Cohesion: 0.18
Nodes (11): Monogram(), Wordmark(), PageHeaderProps, SplitView(), SplitViewProps, StepTracker(), StepTrackerProps, STEP_LOG_LABEL (+3 more)

### Community 49 - "useNow"
Cohesion: 0.21
Nodes (13): useNow(), DashboardQuery, DashboardPage(), DashboardSkeleton(), useDashboardMetrics(), dayFormatter, dayKey(), DayRange (+5 more)

### Community 50 - "referrer_history"
Cohesion: 0.20
Nodes (10): clinic_aliases, clinic_aliases_clinic, clinic_aliases_lower_alias, clinics, clinics_updated_at, referrer_history, referrer_history_clinic, referrer_history_orthodontist (+2 more)

### Community 51 - "fields.tsx"
Cohesion: 0.15
Nodes (15): CheckFieldProps, ChoiceOption, describedBy(), FieldShell(), FieldShellProps, SelectField(), SelectFieldProps, TextareaField() (+7 more)

### Community 52 - "useServerList"
Cohesion: 0.22
Nodes (9): 10.3 Lists: server paging, sorting and filtering (default for every list screen), Data display: `ui/data-table.tsx`, `ui/timeline.tsx`, `ui/surfaces.tsx`, PAGE_SIZE, SortSpec, columnId(), useDebouncedValue(), useServerList(), UseServerListOptions (+1 more)

### Community 53 - "templates.ts"
Cohesion: 0.27
Nodes (10): SmsTemplate, DEFAULT_SMS_TEMPLATES, LEGACY_TOKENS, MergeValues, normaliseValues(), renderSmsBody(), renderTemplate(), resolveToken() (+2 more)

### Community 54 - "src/import/index.ts"
Cohesion: 0.14
Nodes (17): scope, ParseOutput, WorkerOut, REFERRER_MASTER_SHEET_NAMES, TRACKER_SHEET_NAMES, firstScore(), IndexedReferrer, lastScore() (+9 more)

### Community 55 - "parse-client.ts"
Cohesion: 0.36
Nodes (11): MasterLoad, Practice, Referrer, ReferrerHistory, ReferrerNotification, MasterSummary, NoticeEmailDialogProps, ReferrerMasterResult (+3 more)

### Community 56 - "ContactStepper.tsx"
Cohesion: 0.28
Nodes (9): CadenceSettings, ContactAttempt, Referral, SmsMessage, ContactStepperProps, LogOutcomeSheetProps, TodayInputs, SmsComposerDialogProps (+1 more)

### Community 57 - "check-permissions.mjs"
Cohesion: 0.09
Nodes (18): app, block(), db, grants(), grantsIn(), helpers, problems, quoted() (+10 more)

### Community 58 - "ReferForm.tsx"
Cohesion: 0.13
Nodes (16): PublicButton(), EMPTY_FORM, FormState, ACCEPTED_MIME, Confirmation(), FIELD_IDS, focusField(), newFileId() (+8 more)

### Community 59 - "api.sms_list"
Cohesion: 0.20
Nodes (3): public.referral_filter_args(), api.sms_list(), public.referral_filter_args()

### Community 60 - "SettingsPage.tsx"
Cohesion: 0.11
Nodes (27): react, SaveBar(), SaveBarProps, KeyValueProps, PanelProps, Skeleton(), useSettings(), useStaff() (+19 more)

### Community 62 - "NewReferralPage.tsx"
Cohesion: 0.05
Nodes (38): useCreateNotification(), useReferralMatches(), deriveAgeGroup(), formatDue(), DuplicateCandidate, DuplicateWarning(), ACCEPTED_TYPES_LABEL_STAFF, ALLOWED_MIME (+30 more)

### Community 63 - "SmsRepository"
Cohesion: 0.14
Nodes (5): SmsQuery, SmsRepository, RawPage, smsActions, SmsRowSchema

### Community 64 - "RolesTab.tsx"
Cohesion: 0.11
Nodes (13): catalogue, off, on, unchanged, useRolesMatrix(), useSetRolePermissions(), sameSet(), togglePermission() (+5 more)

### Community 65 - "contract.ts"
Cohesion: 0.31
Nodes (8): isoDate, publicReferralSchema, ACCEPTED_FILE_TYPES, ATTACHMENT_KINDS, MAX_FILE_BYTES, MAX_FILES, NEAREST_CLINIC, NEXT_AVAILABLE_ORTHO

### Community 66 - "Batch Actions and Permissions"
Cohesion: 0.25
Nodes (9): Bulk actions, Inline editing, Batch actions (rules), Capability matrix (before and after), Capability matrix: before and after, Data maintenance and permissions, Patient detail edits, Editing and bulk actions (InlineEdit, batch selection) (+1 more)

### Community 67 - "data/hooks.ts"
Cohesion: 0.06
Nodes (21): BatchOutcome, BatchSample, BookedAtReceipt, ChangeStatusInput, ImportContactDraft, NewAttachment, NoticeQuery, NoticeRow (+13 more)

### Community 68 - "NPM Scripts"
Cohesion: 0.29
Nodes (7): scripts, build, check:permissions, dev, lint, preview, typecheck

### Community 69 - "referrer-master.ts"
Cohesion: 0.24
Nodes (14): codeKey(), hashString(), col(), edgeKey(), get(), intOf(), nameKey(), parseReferrerMaster() (+6 more)

### Community 70 - "domain/index.ts"
Cohesion: 0.22
Nodes (12): cmdk, ButtonProps, IconButtonProps, DOMAIN_ICON, ICONS, UiIconName, EmptyStateProps, TimelineItem (+4 more)

### Community 71 - "CalendarDateField.tsx"
Cohesion: 0.18
Nodes (9): date-fns, CalendarDateField(), CalendarDateFieldProps, iso(), WEEKDAYS, controlClass, todayIso(), maskDateInput() (+1 more)

### Community 72 - "TodayPage"
Cohesion: 0.14
Nodes (15): PillFilter(), defaultCutoverDay(), greeting(), OwnerBadge(), TodayPage(), clearAll(), clearListFilters(), ownerPills() (+7 more)

### Community 73 - "button.tsx"
Cohesion: 0.20
Nodes (9): ButtonSize, ButtonVariant, sizes, variants, hasInlineEdit(), DialogProps, escapeUnlessEditing(), PopoverProps (+1 more)

### Community 74 - "helpers.ts"
Cohesion: 0.22
Nodes (11): Status and identity: `ui/badges.tsx`, `ui/patient-identity.tsx`, `ui/step-tracker.tsx`, ageInYears(), CLINIC_TZ, dedupeKey(), digitsOnly(), maskPhone(), monthOfRange(), monthRange() (+3 more)

### Community 75 - "anon"
Cohesion: 0.08
Nodes (31): audit_log_immutable(), api.app_bootstrap(), api.roles_list(), api.user_link_staff(), api.user_set_role(), api.user_set_status(), api.users_list(), api.audit_list() (+23 more)

### Community 79 - "pg_temp.pubform"
Cohesion: 0.07
Nodes (15): internal.public_referral_create(), internal.public_referral_create(), api.lookups_get(), api.lookups_update(), api.lookups_get(), api.lookups_update(), internal.public_referral_create(), public.match_referrer() (+7 more)

### Community 81 - "sms_messages"
Cohesion: 0.33
Nodes (6): sms_messages, sms_messages_referral, sms_messages_reply, sms_messages_review, sms_messages_status, sms_messages_template

### Community 82 - "ReferralFormPage.tsx"
Cohesion: 0.25
Nodes (6): @fontsource/montserrat@^5.3.0, @fontsource/quicksand@^5.3.0, @fontsource/montserrat, @fontsource/quicksand, router, ReferralFormPage()

### Community 83 - "set_updated_at"
Cohesion: 0.18
Nodes (12): app_settings, app_settings_updated_at, cadence_steps, cadence_steps_template, cadence_steps_updated_at, notice_templates, notice_templates_updated_at, referrers_updated_at (+4 more)

### Community 84 - "0002_auth_and_permissions.sql"
Cohesion: 0.07
Nodes (29): current_staff_id(), guard_profile_change(), handle_new_user(), make_unique_initials(), on_auth_user_created, on_auth_user_email_changed, permissions, profiles (+21 more)

### Community 85 - "_helpers.sql"
Cohesion: 0.18
Nodes (7): authorize(), pg_temp.as_owner(), pg_temp.check_true(), pg_temp.expect_error(), t_log, t_vars, pg_temp.agent_has()

### Community 87 - "pill-filter.tsx"
Cohesion: 0.29
Nodes (8): KPI_NUMBER_TONE, KpiCard(), KpiCardProps, SoftTone, ICON_TONE, PillFilterProps, ViewCardItem, ViewCards()

### Community 88 - "Colour tokens (palette v2)"
Cohesion: 0.29
Nodes (7): Dark colour tokens, Light colour tokens, Colour tokens (palette v2), Interaction rules, Status palette, Accessibility and inclusion, Status and identity (badges, PatientIdentity, StepTracker)

### Community 89 - "AppShell.tsx"
Cohesion: 0.18
Nodes (16): AccountMenu(), AppShell(), BottomLink(), initialsOf(), isActive(), MoreGroup(), SideLink(), CommandPalette() (+8 more)

### Community 90 - "audit_log"
Cohesion: 0.40
Nodes (5): audit_log, audit_log_at, audit_log_entity, audit_log_no_change, audit_log_no_truncate

### Community 92 - "orthodontists"
Cohesion: 0.25
Nodes (8): clinic_roster, clinic_roster_clinic_day, clinic_roster_orthodontist, ortho_aliases, ortho_aliases_lower_alias, ortho_aliases_orthodontist, orthodontists, orthodontists_updated_at

### Community 96 - "ImportReview.tsx"
Cohesion: 0.09
Nodes (28): @tanstack/react-table@^8.21.3, @tanstack/react-table, columnLabel(), DataTable(), DataTableProps, Density, hasAccessor(), headerWidth() (+20 more)

### Community 97 - "Supabase: Ethos Referrals"
Cohesion: 0.24
Nodes (11): Supabase deployment step, Constraints (cadence, duplicates, copy), Evidence on hand, Apply order, Dedupe, Environment variables, Layout (migrations, seed, functions), Open issues (+3 more)

### Community 99 - "Shared components"
Cohesion: 0.18
Nodes (11): Actions: `ui/button.tsx`, Brand: `brand/wordmark.tsx`, Drawer: `features/queue/ReferralDrawer.tsx`, Feedback: `ui/toast.tsx`, Forms: `ui/forms.tsx`, Icons: `ui/icons.tsx`, Navigation and layout: `ui/tabs.tsx`, `ui/page-header.tsx`, `ui/split-view.tsx`, Overlays: `ui/overlays.tsx` (+3 more)

### Community 100 - "choices.ts"
Cohesion: 0.28
Nodes (7): Choice, Choices, EMPTY, useChoices(), PublicReferralPayload, SubmitResult, submitUrl()

### Community 101 - "notices.ts"
Cohesion: 0.25
Nodes (7): NoticeTemplate, ReferrerNotificationKind, DEFAULT_NOTICE_TEMPLATES, MISSING_INFO_OPTIONS, NOTICE_KIND_LABELS, NOTICE_TOKENS, NoticeToken

### Community 104 - "BatchMenu.tsx"
Cohesion: 0.47
Nodes (4): BatchDialogKind, BatchMoreMenu(), DisabledMenuItem(), MenuItem()

### Community 105 - "supabase/index.ts"
Cohesion: 0.11
Nodes (16): LIVE, data, DataRepository, ReferralFilterQuery, RegistrationDomain, UserQuery, matchNames(), createSupabaseRepository() (+8 more)

### Community 106 - "ReferralDetailView.tsx"
Cohesion: 0.13
Nodes (25): Kbd(), Timeline(), useAddAttachment(), useAttachmentLink(), useAttachments(), useAudit(), useContacts(), useReferral() (+17 more)

### Community 107 - "imports.ts"
Cohesion: 0.07
Nodes (23): MasterLoadCounts, StageImportRow, ChunkSchema, imports, loadMasterPart(), MasterChunkSchema, MasterFinishSchema, retry() (+15 more)

### Community 108 - "form.ts"
Cohesion: 0.27
Nodes (12): isAuMobile(), isAuPhone(), parseAuDate(), ageFromTypedDob(), buildPayload(), Errors, isFutureIso(), Submitter (+4 more)

### Community 109 - "phase3f_master.test.sql"
Cohesion: 0.47
Nodes (4): pg_temp.mid(), pg_temp.mlast(), t_ids, t_mres

### Community 110 - "queue/index.ts"
Cohesion: 0.53
Nodes (3): ReferralDetailPage(), ReferralFullPage(), ReferralsPage()

### Community 111 - "public.sms_messages"
Cohesion: 0.08
Nodes (23): audit_log_entity_id, public.apply_status_change(), api.sms_link_inbound(), api.sms_resend(), api.sms_resolve_review(), api.sms_send(), public.cadence_template_key(), public.messaging_enabled() (+15 more)

### Community 113 - "referrer_notifications"
Cohesion: 0.33
Nodes (6): referrer_notifications, referrer_notifications_created_by, referrer_notifications_referral, referrer_notifications_referrer, referrer_notifications_sent_by, referrer_notifications_status

### Community 114 - "import_rows"
Cohesion: 0.29
Nodes (7): import_rows, import_rows_batch_sheet_row, import_rows_referral, import_rows_row_hash, import_rows_applied_hash, import_rows_batch_key, import_rows_batch_seq

### Community 115 - "LineChart"
Cohesion: 0.83
Nodes (4): LineChart(), pathFor(), x(), y()

### Community 116 - "phase3e_import.test.sql"
Cohesion: 0.38
Nodes (4): pg_temp.icall(), pg_temp.iid(), t_chunk, t_ids

### Community 124 - "0015_import.sql"
Cohesion: 0.10
Nodes (13): public.batch_selection_ids(), api.import_batches_list(), api.import_commit_chunk(), api.import_rollback_chunk(), api.import_rows_page(), api.import_stage_begin(), api.import_stage_finish(), api.import_stage_rows() (+5 more)

## Ambiguous Edges - Review These
- `Brand commitments` → `Light colour tokens`  [AMBIGUOUS]
  DESIGN.md · relation: conceptually_related_to
- `Drawer slide-over panel` → `ReferralDrawer`  [AMBIGUOUS]
  src/components/README.md · relation: conceptually_related_to

## Knowledge Gaps
- **19 isolated node(s):** `Checks before go live`, `Rollback`, `Capabilities in the prototype`, `Product purpose`, `Dark colour tokens` (+14 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 796 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **18 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `react` connect `SettingsPage.tsx` to `TodayPage.tsx`, `badges.tsx`, `NoticesPage.tsx`, `ReferralsWorkspace.tsx`, `data/hooks.ts`, `package.json`, `notifyError`, `auth.tsx`, `ReferrerPanel.tsx`, `LogOutcomeSheet.tsx`, `DashboardPage.tsx`, `batch-selection.tsx`, `list-controls.tsx`, `BatchDialog.tsx`, `TemplatesTab.tsx`, `overlays.tsx`, `sections.tsx`, `Button`, `Button`, `useAuth`, `main.tsx`, `ReferrerDetailPage.tsx`, `cn`, `fields.tsx`, `useServerList`, `ReferForm.tsx`, `NewReferralPage.tsx`, `RolesTab.tsx`, `domain/index.ts`, `CalendarDateField.tsx`, `button.tsx`, `ReferralFormPage.tsx`, `AppShell.tsx`, `ImportReview.tsx`, `choices.ts`, `BatchMenu.tsx`, `supabase/index.ts`, `ReferralDetailView.tsx`?**
  _High betweenness centrality (0.066) - this node is a cross-community bridge._
- **What connects `Checks before go live`, `Rollback`, `Capabilities in the prototype` to the rest of the system?**
  _19 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `public.referrals` be split into smaller, more focused modules?**
  _Cohesion score 0.05589225589225589 - nodes in this community are weakly interconnected._
- **Why does `Queries, paging and the 1,000 row limit` connect `data/hooks.ts` to `Supabase: Ethos Referrals`, `Ethos Referrals design system`?**
  _High betweenness centrality (0.032) - this node is a cross-community bridge._
- **Should `TodayPage.tsx` be split into smaller, more focused modules?**
  _Cohesion score 0.08870967741935484 - nodes in this community are weakly interconnected._

### Low-confidence Hints
_AMBIGUOUS edges — the extractor was unsure. Verify before acting on these._

- **What is the exact relationship between `Brand commitments` and `Light colour tokens`?**
  _Edge tagged AMBIGUOUS (relation: conceptually_related_to) - confidence is low._
- **What is the exact relationship between `Drawer slide-over panel` and `ReferralDrawer`?**
  _Edge tagged AMBIGUOUS (relation: conceptually_related_to) - confidence is low._