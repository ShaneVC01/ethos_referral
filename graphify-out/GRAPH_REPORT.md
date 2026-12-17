# Graph Report - referral  (2026-12-17)

## Corpus Check
- 294 files · ~306,800 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 8 file(s) not represented in the graph (top: (none) 6, .example 1, .jsonc 1)

## Summary
- 2732 nodes · 7762 edges · 140 communities (100 shown, 40 thin omitted)
- Extraction: 99% EXTRACTED · 1% INFERRED · 0% AMBIGUOUS · INFERRED: 86 edges (avg confidence: 0.91)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `71efe875`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- public.referrals
- cn
- 0001_schema.sql
- queue-model.ts
- data/hooks.ts
- LogOutcomeSheet.tsx
- public.sms_messages
- domain/index.ts
- TemplatesTab.tsx
- referrals.ts
- auth.tsx
- anon
- supabase/index.ts
- ReferrerRepository
- UserRepository
- import/types.ts
- 0007_referrers_practices_notices.sql
- DashboardPage.tsx
- TodayPage.tsx
- api.referrals_link_referrers
- referrer-master.ts
- Lint Tooling
- button.tsx
- RolesTab.tsx
- coax.ts
- package.json
- ReferrerPanel.tsx
- _helpers.sql
- public.app_settings
- Supabase: Ethos Referrals
- SmsComposerDialog.tsx
- TypeScript Config
- Design system: Ethos Referrals
- notifyError
- Field
- Product Brand and Safety
- ImportPage.tsx
- public.registration_domains
- ReferralRepository
- InboxPage.tsx
- pg_temp.ref_input
- ImportRepository
- enums.ts
- ReferrerDetailPage.tsx
- ReferrerForm.tsx
- dependencies
- forms.tsx
- form.ts
- Colour tokens (palette v2)
- referrer_history
- ReferralsWorkspace.tsx
- supabase/index.ts
- pg_temp.ccand
- src/import/index.ts
- phase3k_clinics_orthodontists_master.test.sql
- Supabase: Ethos Referrals
- check-permissions.mjs
- phase4b_timeline.test.sql
- enums.ts
- CalendarDateField.tsx
- BatchDialog.tsx
- phase4c_queue_filters.test.sql
- SmsRepository
- data-table.tsx
- phase4d_inbox_read.test.sql
- Batch Actions and Permissions
- repository.ts
- NPM Scripts
- NewReferralPage.tsx
- sections.tsx
- phase4f_user_delete.test.sql
- react
- vite.config.ts
- sonner
- tracker.ts
- SendMessagesDialog.tsx
- Vite Env Types
- @radix-ui/react-tabs
- sms_messages
- 0033_coax_trail.sql
- set_updated_at
- 0002_auth_and_permissions.sql
- patient-identity.tsx
- UiIconName
- permissions.ts
- audit_log
- next_reference_number
- referrers
- parse-client.ts
- public.clinics
- phase2d_checks.test.sql
- Shared components
- domain/index.ts
- sections.tsx
- sections.tsx
- Ethos Referrals design system
- normalise.ts
- imports.ts
- xlsx
- phase3f_master.test.sql
- templates.ts
- phase2b_referrers.test.sql
- LookupRepository
- import_rows
- v_statuses
- phase3e_import.test.sql
- phase4e_multi_select.test.sql
- phase3o_coax.test.sql
- UsersTab.tsx
- RolesTab.tsx
- phase4_preload_users.test.sql
- phase4i_language_urgent.test.sql
- pg_temp.dcand
- messages.ts
- phase4g_owner.test.sql
- choices.ts
- helpers.ts
- 9. Layout and navigation
- clinics
- PersonDialog
- internal.coax_invoke
- 0051_multi_select_filters.sql
- 2. Colour tokens
- 3. Typography
- @radix-ui/react-radio-group
- @radix-ui/react-select@^2.4.1

## God Nodes (most connected - your core abstractions)
1. `Button` - 109 edges
2. `cn()` - 93 edges
3. `react` - 84 edges
4. `notifyError()` - 71 edges
5. `ReferralDetailView()` - 67 edges
6. `notifySuccess()` - 65 edges
7. `Field()` - 62 edges
8. `ReferralsWorkspace()` - 59 edges
9. `TodayPage()` - 59 edges
10. `Input` - 54 edges

## Surprising Connections (you probably didn't know these)
- `10.4 Bulk actions (selection and the batch bar)` --references--> `BatchSelection`  [INFERRED]
  DESIGN.md → src/data/repository.ts
- `Supabase CLI access` --references--> `Referral`  [INFERRED]
  CLAUDE.md → src/domain/entities.ts
- `10.3 Lists: server paging, sorting and filtering (default for every list screen)` --references--> `ReferralRow`  [INFERRED]
  DESIGN.md → src/data/repository.ts
- `10.2 Patterns: summary cards, pill filters and tabs` --references--> `ViewCards()`  [INFERRED]
  DESIGN.md → src/components/ui/view-cards.tsx
- `11. Interaction rules` --references--> `showUndoToast()`  [INFERRED]
  DESIGN.md → src/components/ui/toast.tsx

## Import Cycles
- None detected.

## Hyperedges (group relationships)
- **Public form isolation from the staff app and data** — docs_deploy_public_form, design_public_form, supabase_readme_security_model, product_platform_web [INFERRED 0.85]
- **Capability map enforced in UI, mock repository and database** — product_data_maintenance_and_permissions, product_capability_matrix, supabase_readme_permissions, supabase_readme_security_model [INFERRED 0.95]
- **Server paging pattern across design, data layer and components** — design_server_paging, supabase_readme_queries_paging_and_the_1_000_row_limit, src_components_readme_data_display, design_build_screen_checklist [INFERRED 0.95]

## Communities (140 total, 40 thin omitted)

### Community 0 - "public.referrals"
Cohesion: 0.04
Nodes (46): api.attachment_add(), api.attachments_list(), api.contact_log(), api.contacts_list(), api.contacts_list_all(), api.referral_get(), api.referral_set_age_group(), api.referral_set_urgent() (+38 more)

### Community 1 - "cn"
Cohesion: 0.09
Nodes (30): Monogram(), Wordmark(), Combobox(), choose(), onKeyDown(), ComboboxProps, controlClass, useFieldContext() (+22 more)

### Community 2 - "0001_schema.sql"
Cohesion: 0.13
Nodes (31): attachments, attachments_referral, attachments_uploaded_by, contact_attempts, contact_attempts_referral, contact_attempts_sms, contact_attempts_staff_at, import_batches (+23 more)

### Community 3 - "queue-model.ts"
Cohesion: 0.06
Nodes (56): CLOSED_STATUSES, DEFAULT_CADENCE, isOpenStatus(), NextAction, nextAction(), stepDueAt(), TRACKER_STAGE_LABELS, trackerStageIndex() (+48 more)

### Community 4 - "data/hooks.ts"
Cohesion: 0.09
Nodes (40): @tanstack/react-query, clockListeners, clockNow, LIVE, subscribeClock(), useAddAttachment(), useAttachmentLink(), useAttachments() (+32 more)

### Community 5 - "LogOutcomeSheet.tsx"
Cohesion: 0.09
Nodes (17): DatePicker(), validate(), DatePickerProps, Checkbox(), formatAuDate(), BOOKING_OUTCOMES, CALL_OUTCOMES, LogOutcomeSheet() (+9 more)

### Community 7 - "public.sms_messages"
Cohesion: 0.07
Nodes (33): audit_log_entity_id, api.referral_create_booked(), api.sms_link_inbound(), api.sms_resend(), api.sms_resolve_review(), api.sms_send(), public.messaging_enabled(), internal.public_referral_create() (+25 more)

### Community 8 - "domain/index.ts"
Cohesion: 0.10
Nodes (28): 8. Status palette, BadgeProps, MetaBadge(), OutcomeBadge(), ROW_TINT, SmsStatusBadge(), statusRowClass(), TINTED_STATUSES (+20 more)

### Community 9 - "TemplatesTab.tsx"
Cohesion: 0.11
Nodes (24): queryKeys, Lookups, useCreateTemplate(), useDeleteTemplate(), useSaveTemplate(), useUpdateLookups(), ALLOWED, countSms() (+16 more)

### Community 10 - "referrals.ts"
Cohesion: 0.07
Nodes (24): CoaxLocationPage, ContactRepository, Page, QueuePage, ReferralFilterQuery, ReferralQuery, AttachmentListSchema, BatchResultSchema (+16 more)

### Community 11 - "auth.tsx"
Cohesion: 0.14
Nodes (18): @supabase/supabase-js, AuthContext, AuthContextValue, AuthProvider(), AuthState, AuthStatus, KNOWN_PERMISSIONS, NoAccessReason (+10 more)

### Community 12 - "anon"
Cohesion: 0.06
Nodes (53): audit_log_immutable(), api.user_set_status(), api.audit_list(), api.lookups_get(), api.lookups_update(), api.settings_get(), api.settings_update(), api.sms_template_save() (+45 more)

### Community 13 - "supabase/index.ts"
Cohesion: 0.07
Nodes (15): AuditRepository, PAGE_SIZE, SettingsRepository, StaffRepository, audit, AuditListSchema, CoaxLocationPageSchema, CoaxLocationRowSchema (+7 more)

### Community 16 - "import/types.ts"
Cohesion: 0.18
Nodes (16): Clinic, ClinicAlias, NewReferral, OrthoAlias, Orthodontist, Staff, ContactChannel, ContactOutcome (+8 more)

### Community 17 - "0007_referrers_practices_notices.sql"
Cohesion: 0.07
Nodes (15): api.notice_create(), api.notices_list(), api.practice_create(), api.practice_get(), api.practice_update(), api.practices_list(), api.practices_search(), api.referrer_create() (+7 more)

### Community 18 - "DashboardPage.tsx"
Cohesion: 0.10
Nodes (29): count, DashboardOverview, DashboardOverviewSchema, split, arcPath(), BarItem, BarList(), ChartPanel() (+21 more)

### Community 19 - "TodayPage.tsx"
Cohesion: 0.07
Nodes (41): 10.4 Bulk actions (selection and the batch bar), Editing: `ui/inline-edit.tsx`, `ui/batch-selection.tsx`, BatchBar(), BatchBarProps, PageSelectCheckbox(), RowSelectCheckbox(), SelectionApi, SelectionContext (+33 more)

### Community 20 - "api.referrals_link_referrers"
Cohesion: 0.15
Nodes (5): api.import_rollback_chunk(), api.referrals_link_referrers(), api.referrals_link_referrers(), api.referrals_link_referrers(), referrers_edge_name

### Community 21 - "referrer-master.ts"
Cohesion: 0.21
Nodes (17): digitsOnly(), codeKey(), hashString(), isBlankRow(), parsePhoneCell(), col(), edgeKey(), get() (+9 more)

### Community 22 - "Lint Tooling"
Cohesion: 0.09
Nodes (25): devDependencies, eslint@^9.39.5, @eslint/js@^9.39.5, eslint-plugin-react-hooks@^5.2.0, eslint-plugin-react-refresh@^0.5.8, globals@^17.14.0, tailwindcss@^4.3.5, tsx@^4.23.15 (+17 more)

### Community 23 - "button.tsx"
Cohesion: 0.08
Nodes (37): cmdk, AccountMenu(), AppShell(), BottomLink(), initialsOf(), isActive(), MoreGroup(), SideLink() (+29 more)

### Community 24 - "RolesTab.tsx"
Cohesion: 0.18
Nodes (8): catalogue, off, on, unchanged, PermissionInfo, sameSet(), togglePermission(), drop()

### Community 25 - "coax.ts"
Cohesion: 0.06
Nodes (51): Enquiry, Target, CoaxEvent, isoDate, MAGIC, Payload, publicReferralSchema, constantTimeEquals() (+43 more)

### Community 26 - "package.json"
Cohesion: 0.11
Nodes (18): clsx@^2.1.1, @fontsource/figtree@^5.3.0, @radix-ui/react-checkbox@^1.4.1, @radix-ui/react-popover@^1.3.1, @radix-ui/react-tooltip@^1.4.1, recharts@^3.11.1, tailwind-merge@^3.7.1, name (+10 more)

### Community 27 - "ReferrerPanel.tsx"
Cohesion: 0.11
Nodes (24): graphify, Supabase CLI access, 11. Interaction rules, KeyValue(), Timeline(), usePractice(), useReferral(), useReferrer() (+16 more)

### Community 28 - "_helpers.sql"
Cohesion: 0.32
Nodes (5): pg_temp.as_owner(), pg_temp.check_true(), pg_temp.expect_error(), t_log, t_vars

### Community 29 - "public.app_settings"
Cohesion: 0.06
Nodes (45): authorize(), handle_new_user(), on_auth_user_created, write_audit(), api.app_bootstrap(), api.roles_list(), api.user_link_staff(), api.user_set_role() (+37 more)

### Community 30 - "Supabase: Ethos Referrals"
Cohesion: 0.24
Nodes (11): Supabase deployment step, Constraints (cadence, duplicates, copy), Evidence on hand, Apply order, Dedupe, Environment variables, Layout (migrations, seed, functions), Open issues (+3 more)

### Community 31 - "SmsComposerDialog.tsx"
Cohesion: 0.11
Nodes (25): Textarea, Dialog(), useSendNow(), useSetUrgent(), useUpdateNotification(), ReferrerNotification, missingItemsText(), noticeTemplatesOf() (+17 more)

### Community 32 - "TypeScript Config"
Cohesion: 0.09
Nodes (21): compilerOptions, allowImportingTsExtensions, baseUrl, isolatedModules, jsx, lib, module, moduleResolution (+13 more)

### Community 33 - "Design system: Ethos Referrals"
Cohesion: 0.18
Nodes (11): 10.5 Inline editing (record fields), 12. Public referral form (`refer.html`), 13. Copy rules, 14. How to build a screen, 15. Files, 1. Direction, 4. Spacing, density and sizes, 5. Shape, borders and elevation (+3 more)

### Community 34 - "notifyError"
Cohesion: 0.09
Nodes (40): 10.1 State copy, 10. Components and states, notifyError(), notifySuccess(), showUndoToast(), confirmRollback(), onCommit(), onCommitMaster() (+32 more)

### Community 35 - "Field"
Cohesion: 0.08
Nodes (37): Field(), Input, SaveBar(), SaveBarProps, Skeleton(), useCoaxLocations(), useConfirmCoaxLocation(), useSettings() (+29 more)

### Community 36 - "Product Brand and Safety"
Cohesion: 0.16
Nodes (16): Identity and safety, Ethos Referrals product, Accessibility and Inclusion, Brand commitments, Capabilities in the prototype, Capabilities and Constraints, Evidence on Hand, Operating context (+8 more)

### Community 37 - "ImportPage.tsx"
Cohesion: 0.09
Nodes (35): Button, ButtonSize, ButtonVariant, sizes, variants, RadioGroup(), EmptyState(), useImportBatches() (+27 more)

### Community 38 - "public.registration_domains"
Cohesion: 0.43
Nodes (6): api.registration_domain_add(), api.registration_domain_remove(), api.registration_domains_list(), public.registration_domains, public.registration_refusal(), public.registration_refusal()

### Community 40 - "InboxPage.tsx"
Cohesion: 0.08
Nodes (39): PageHeader(), BROWSER_TAB_PANEL, BROWSER_TAB_STRIP, BROWSER_TAB_TRIGGER, Tabs, TabsContent(), TabsList(), TabsTrigger() (+31 more)

### Community 41 - "pg_temp.ref_input"
Cohesion: 0.06
Nodes (19): api.queue_page(), api.referral_set_language(), internal.public_referral_create(), public.insert_referral(), public.referral_clean_input(), api.contact_log(), public.apply_contact_log(), public.queue_items() (+11 more)

### Community 43 - "enums.ts"
Cohesion: 0.08
Nodes (25): AGE_GROUPS, AUDIT_ACTIONS, AuditAction, CADENCE_STEPS, CadenceStep, CLOSED_REASONS, ClosedReason, CONTACT_CHANNELS (+17 more)

### Community 44 - "ReferrerDetailPage.tsx"
Cohesion: 0.11
Nodes (26): describeSort(), MobileListControls(), SortSheet(), PageHeaderProps, useReferrerHistoryPage(), useReferrerHistoryStats(), useReferrers(), useReferrerTypes() (+18 more)

### Community 45 - "ReferrerForm.tsx"
Cohesion: 0.09
Nodes (19): useCreatePractice(), useCreateReferrer(), usePracticeSearch(), useUpdatePractice(), useUpdateReferrer(), PracticeInput, ReferrerInput, practiceFieldsSchema (+11 more)

### Community 46 - "dependencies"
Cohesion: 0.07
Nodes (27): dependencies, cmdk@^1.1.1, date-fns@^4.4.0, @fontsource/montserrat@^5.3.0, @fontsource/quicksand@^5.3.0, @hookform/resolvers@^3.10.0, lucide-react@^1.80.0, @radix-ui/react-dialog@^1.3.1 (+19 more)

### Community 47 - "forms.tsx"
Cohesion: 0.13
Nodes (18): CheckboxProps, FieldContext, FieldContextValue, FieldProps, InputProps, RadioGroupProps, RadioOption, Select (+10 more)

### Community 48 - "form.ts"
Cohesion: 0.16
Nodes (20): isAuMobile(), parseAuDate(), isoDate, publicReferralSchema, ageFromTypedDob(), buildPayload(), EMPTY_FORM, Errors (+12 more)

### Community 49 - "Colour tokens (palette v2)"
Cohesion: 0.29
Nodes (7): Dark colour tokens, Light colour tokens, Colour tokens (palette v2), Interaction rules, Status palette, Accessibility and inclusion, Status and identity (badges, PatientIdentity, StepTracker)

### Community 50 - "referrer_history"
Cohesion: 0.20
Nodes (10): ortho_aliases, ortho_aliases_lower_alias, ortho_aliases_orthodontist, orthodontists, orthodontists_updated_at, referrer_history, referrer_history_clinic, referrer_history_orthodontist (+2 more)

### Community 51 - "ReferralsWorkspace.tsx"
Cohesion: 0.07
Nodes (32): StatusBadge(), SortOption, ActiveFilterChip, FilterGroup, MobileListControlsProps, SortSheetProps, COLUMNS, EMPTY_FILTERS (+24 more)

### Community 52 - "supabase/index.ts"
Cohesion: 0.15
Nodes (12): DashboardRepository, DataRepository, RegistrationDomain, UserQuery, dashboard, matchNames(), createSupabaseRepository(), listUsers() (+4 more)

### Community 54 - "src/import/index.ts"
Cohesion: 0.20
Nodes (13): dedupeKey(), normaliseName(), possibleDuplicates(), nameKey(), firstScore(), IndexedReferrer, lastScore(), levenshtein() (+5 more)

### Community 55 - "phase3k_clinics_orthodontists_master.test.sql"
Cohesion: 0.40
Nodes (3): pg_temp.prac(), t_dated, t_short

### Community 56 - "Supabase: Ethos Referrals"
Cohesion: 0.20
Nodes (12): Public referral form (refer.html), 1. Staff app (`referrals.`), 2. Public referral form (`refer.`), 3. Supabase (once the adapter is live), 4. Checks before go live, Checks before go live, Deploying Ethos Referrals, Public referral form deployment (refer hostname) (+4 more)

### Community 57 - "check-permissions.mjs"
Cohesion: 0.09
Nodes (18): app, block(), db, grants(), grantsIn(), helpers, problems, quoted() (+10 more)

### Community 59 - "enums.ts"
Cohesion: 0.04
Nodes (50): AppSettings, AppSettingsSchema, AppUser, AppUserSchema, AppUserStatus, AppUserStatusSchema, Attachment, AttachmentSchema (+42 more)

### Community 60 - "CalendarDateField.tsx"
Cohesion: 0.20
Nodes (8): CalendarDateField(), CalendarDateFieldProps, iso(), WEEKDAYS, controlClass, todayIso(), maskDateInput(), AppointmentSection()

### Community 61 - "BatchDialog.tsx"
Cohesion: 0.13
Nodes (21): notifyWithAction(), useBatchPreview(), BATCH_MAX_ROWS, BatchParams, BatchRequest, BatchResult, BatchSkip, BATCH_OUTCOME_OPTIONS (+13 more)

### Community 64 - "data-table.tsx"
Cohesion: 0.16
Nodes (16): columnLabel(), DataTable(), DataTableProps, Density, hasAccessor(), headerWidth(), isServerSorted(), Pager() (+8 more)

### Community 66 - "Batch Actions and Permissions"
Cohesion: 0.25
Nodes (9): Bulk actions, Inline editing, Batch actions (rules), Capability matrix (before and after), Capability matrix: before and after, Data maintenance and permissions, Patient detail edits, Editing and bulk actions (InlineEdit, batch selection) (+1 more)

### Community 67 - "repository.ts"
Cohesion: 0.05
Nodes (30): BatchOutcome, BatchSample, BookedAtReceipt, ChangeStatusInput, DashboardQuery, DueRow, ImportContactDraft, MasterLoadProgress (+22 more)

### Community 68 - "NPM Scripts"
Cohesion: 0.29
Nodes (7): scripts, build, check:permissions, dev, lint, preview, typecheck

### Community 69 - "NewReferralPage.tsx"
Cohesion: 0.06
Nodes (39): ComboboxOption, useCreateNotification(), usePracticeMap(), useReferrerSearch(), useStaff(), ACCEPTED_TYPES_LABEL_STAFF, ALLOWED_MIME, MAX_FILE_BYTES (+31 more)

### Community 70 - "sections.tsx"
Cohesion: 0.13
Nodes (17): zod, PublicButton(), FormState, ACCEPTED_MIME, Confirmation(), FIELD_IDS, focusField(), newFileId() (+9 more)

### Community 72 - "react"
Cohesion: 0.11
Nodes (38): react, react-router-dom, useAuth(), AuthCallbackPage(), AuthLayout(), AuthLoading(), ForgotPasswordPage(), submit() (+30 more)

### Community 73 - "vite.config.ts"
Cohesion: 0.20
Nodes (8): @tailwindcss/vite@^4.3.5, vite@^6.4.6, vite-plugin-pwa@^2.0.0, @vitejs/plugin-react@^4.7.0, @tailwindcss/vite, vite, vite-plugin-pwa, @vitejs/plugin-react

### Community 74 - "sonner"
Cohesion: 0.40
Nodes (3): sonner@^2.0.8, sonner, registerAppServiceWorker()

### Community 75 - "tracker.ts"
Cohesion: 0.16
Nodes (17): headerKey(), SplitName, assignKeys(), BOOKING_OUTCOMES, buildPlan(), CLOSED_BY_STATUS, ColPlan, FLAG_RULES (+9 more)

### Community 76 - "SendMessagesDialog.tsx"
Cohesion: 0.15
Nodes (15): useDuePlan(), BatchSelection, DuePlan, SendNowRequest, STAGE_NAMES, Phase, plural(), Row (+7 more)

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

### Community 85 - "patient-identity.tsx"
Cohesion: 0.16
Nodes (9): UrgentBadge(), PatientIdentity(), PatientIdentityProps, useReferralMatches(), formatDue(), DuplicateCandidate, DuplicateWarning(), isLikelyDuplicate() (+1 more)

### Community 88 - "UiIconName"
Cohesion: 0.18
Nodes (13): 10.2 Patterns: summary cards, pill filters and tabs, ButtonProps, IconButtonProps, UiIconName, KPI_NUMBER_TONE, KpiCard(), KpiCardProps, SoftTone (+5 more)

### Community 89 - "permissions.ts"
Cohesion: 0.16
Nodes (13): Bootstrap, RoleInfo, StaffRole, AGENT, canDo(), canDoAny(), Capability, CAPABILITY_REASONS (+5 more)

### Community 90 - "audit_log"
Cohesion: 0.40
Nodes (5): audit_log, audit_log_at, audit_log_entity, audit_log_no_change, audit_log_no_truncate

### Community 92 - "referrers"
Cohesion: 0.25
Nodes (8): practices, practices_updated_at, referrers, referrers_name, referrers_practice, referrers_primary_clinic, referrers_primary_orthodontist, practices_name_postcode_norm

### Community 96 - "parse-client.ts"
Cohesion: 0.17
Nodes (19): MasterLoad, Practice, Referrer, ReferrerHistory, scope, MasterSummary, ParseKind, ParseOutput (+11 more)

### Community 97 - "public.clinics"
Cohesion: 0.08
Nodes (37): api.notices_page(), api.referrer_history_page(), api.referrer_history_stats(), api.referrers_list(), api.referrers_search(), public.referrer_validate(), api.referral_possible_duplicates(), api.referrals_export_csv() (+29 more)

### Community 99 - "Shared components"
Cohesion: 0.18
Nodes (11): Actions: `ui/button.tsx`, Brand: `brand/wordmark.tsx`, Drawer: `features/queue/ReferralDrawer.tsx`, Feedback: `ui/toast.tsx`, Forms: `ui/forms.tsx`, Icons: `ui/icons.tsx`, Navigation and layout: `ui/tabs.tsx`, `ui/page-header.tsx`, `ui/split-view.tsx`, Overlays: `ui/overlays.tsx` (+3 more)

### Community 100 - "domain/index.ts"
Cohesion: 0.20
Nodes (9): NoticeTemplate, ReferrerNotificationKind, DEFAULT_NOTICE_TEMPLATES, mailtoHref(), MISSING_INFO_OPTIONS, NOTICE_KIND_LABELS, NOTICE_TOKENS, NoticeToken (+1 more)

### Community 101 - "sections.tsx"
Cohesion: 0.27
Nodes (11): CheckField(), ChoiceGroup(), UploadedFile, AttachmentKind, ConsentSection(), FilesSectionProps, WhoSection(), loadScript() (+3 more)

### Community 104 - "sections.tsx"
Cohesion: 0.15
Nodes (15): CheckFieldProps, ChoiceOption, describedBy(), FieldShell(), FieldShellProps, SelectField(), SelectFieldProps, TextareaField() (+7 more)

### Community 105 - "Ethos Referrals design system"
Cohesion: 0.09
Nodes (29): Ethos Referrals design system, How to build a screen checklist, Components and states, Copy rules, Drawer slide-over panel, Design system files, Icons (Lucide), Layout and navigation (+21 more)

### Community 106 - "normalise.ts"
Cohesion: 0.15
Nodes (23): ReferralStatus, cellText(), channelFor(), CLINIC_UTC_OFFSET, dayNoonIso(), dayStartIso(), EXCEL_EPOCH_UTC, isAffirmativeOnly() (+15 more)

### Community 107 - "imports.ts"
Cohesion: 0.08
Nodes (20): MasterLoadCounts, StageImportRow, ChunkSchema, imports, loadMasterPart(), MasterChunkSchema, MasterFinishSchema, retry() (+12 more)

### Community 109 - "phase3f_master.test.sql"
Cohesion: 0.47
Nodes (4): pg_temp.mid(), pg_temp.mlast(), t_ids, t_mres

### Community 111 - "templates.ts"
Cohesion: 0.20
Nodes (11): SmsTemplate, CLINIC_TZ, DEFAULT_SMS_TEMPLATES, LEGACY_TOKENS, MergeValues, normaliseValues(), renderSmsBody(), renderTemplate() (+3 more)

### Community 114 - "import_rows"
Cohesion: 0.29
Nodes (7): import_rows, import_rows_batch_sheet_row, import_rows_referral, import_rows_row_hash, import_rows_applied_hash, import_rows_batch_key, import_rows_batch_seq

### Community 115 - "v_statuses"
Cohesion: 0.18
Nodes (6): public.referral_filter_args(), public.referral_filter_args(), api.sms_list(), api.sms_mark_read(), public.referral_filter_args(), public.referral_where()

### Community 116 - "phase3e_import.test.sql"
Cohesion: 0.38
Nodes (4): pg_temp.icall(), pg_temp.iid(), t_chunk, t_ids

### Community 120 - "UsersTab.tsx"
Cohesion: 0.11
Nodes (21): 10.3 Lists: server paging, sorting and filtering (default for every list screen), @tanstack/react-table, Data display: `ui/data-table.tsx`, `ui/timeline.tsx`, `ui/surfaces.tsx`, useAddRegistrationDomain(), useDeleteUser(), useRegistrationDomains(), useRemoveRegistrationDomain(), useRoles() (+13 more)

### Community 121 - "RolesTab.tsx"
Cohesion: 0.27
Nodes (7): Badge(), useRolesMatrix(), useSetRolePermissions(), RolesTab(), change(), effective(), saveAll()

### Community 125 - "pg_temp.dcand"
Cohesion: 0.83
Nodes (3): pg_temp.dcand(), t_dash, t_ids

### Community 127 - "messages.ts"
Cohesion: 0.20
Nodes (8): SendNowResult, SmsQuery, DuePlanSchema, RawPage, sendNow(), SendNowResultSchema, smsActions, SmsRowSchema

### Community 129 - "choices.ts"
Cohesion: 0.28
Nodes (7): Choice, Choices, EMPTY, useChoices(), PublicReferralPayload, SubmitResult, submitUrl()

### Community 130 - "helpers.ts"
Cohesion: 0.32
Nodes (6): date-fns, AgeGroup, ageInYears(), deriveAgeGroup(), monthOfRange(), monthRange()

### Community 131 - "9. Layout and navigation"
Cohesion: 0.29
Nodes (7): 9.1 Breakpoints, 9.2 Drawer (slide-over panel), 9.3 Page structure, 9.4 Identity and safety, 9. Layout and navigation, Status and identity: `ui/badges.tsx`, `ui/patient-identity.tsx`, `ui/step-tracker.tsx`, maskPhone()

### Community 132 - "clinics"
Cohesion: 0.25
Nodes (8): clinic_aliases, clinic_aliases_clinic, clinic_aliases_lower_alias, clinic_roster, clinic_roster_clinic_day, clinic_roster_orthodontist, clinics, clinics_updated_at

### Community 133 - "PersonDialog"
Cohesion: 0.38
Nodes (6): useCreateUser(), useRefreshPeople(), useUpdateUser(), PersonDialog(), done(), submit()

### Community 136 - "2. Colour tokens"
Cohesion: 0.67
Nodes (3): 2.1 Light (default), 2.2 Dark, 2. Colour tokens

### Community 137 - "3. Typography"
Cohesion: 0.67
Nodes (3): 3.1 Families, 3.2 Scale (fixed rem, ratio about 1.2, not fluid), 3. Typography

## Ambiguous Edges - Review These
- `ReferralDrawer` → `Drawer slide-over panel`  [AMBIGUOUS]
  src/components/README.md · relation: conceptually_related_to
- `Light colour tokens` → `Brand commitments`  [AMBIGUOUS]
  DESIGN.md · relation: conceptually_related_to

## Knowledge Gaps
- **19 isolated node(s):** `Actions (Button, IconButton)`, `Brand (Wordmark, Monogram)`, `Conventions`, `Feedback (toasts)`, `Forms (Field, Input, Select, Checkbox, RadioGroup)` (+14 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 860 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **40 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `react` connect `react` to `cn`, `choices.ts`, `data/hooks.ts`, `LogOutcomeSheet.tsx`, `domain/index.ts`, `TemplatesTab.tsx`, `auth.tsx`, `DashboardPage.tsx`, `TodayPage.tsx`, `button.tsx`, `package.json`, `ReferrerPanel.tsx`, `SmsComposerDialog.tsx`, `notifyError`, `Field`, `ImportPage.tsx`, `InboxPage.tsx`, `ReferrerDetailPage.tsx`, `ReferrerForm.tsx`, `dependencies`, `forms.tsx`, `ReferralsWorkspace.tsx`, `CalendarDateField.tsx`, `BatchDialog.tsx`, `data-table.tsx`, `NewReferralPage.tsx`, `sections.tsx`, `SendMessagesDialog.tsx`, `sections.tsx`, `sections.tsx`, `UsersTab.tsx`, `RolesTab.tsx`?**
  _High betweenness centrality (0.060) - this node is a cross-community bridge._
- **What connects `Actions (Button, IconButton)`, `Brand (Wordmark, Monogram)`, `Conventions` to the rest of the system?**
  _19 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `public.referrals` be split into smaller, more focused modules?**
  _Cohesion score 0.03895131086142322 - nodes in this community are weakly interconnected._
- **Why does `Design system: Ethos Referrals` connect `Design system: Ethos Referrals` to `notifyError`, `9. Layout and navigation`, `2. Colour tokens`, `Ethos Referrals design system`, `3. Typography`, `domain/index.ts`, `TodayPage.tsx`, `UiIconName`, `ReferrerPanel.tsx`, `UsersTab.tsx`?**
  _High betweenness centrality (0.030) - this node is a cross-community bridge._
- **Should `cn` be split into smaller, more focused modules?**
  _Cohesion score 0.09146341463414634 - nodes in this community are weakly interconnected._

### Low-confidence Hints
_AMBIGUOUS edges — the extractor was unsure. Verify before acting on these._

- **What is the exact relationship between `ReferralDrawer` and `Drawer slide-over panel`?**
  _Edge tagged AMBIGUOUS (relation: conceptually_related_to) - confidence is low._
- **What is the exact relationship between `Light colour tokens` and `Brand commitments`?**
  _Edge tagged AMBIGUOUS (relation: conceptually_related_to) - confidence is low._