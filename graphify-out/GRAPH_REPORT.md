# Graph Report - referral  (2026-12-17)

## Corpus Check
- 296 files · ~309,668 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 8 file(s) not represented in the graph (top: (none) 6, .example 1, .jsonc 1)

## Summary
- 2684 nodes · 7931 edges · 123 communities (93 shown, 30 thin omitted)
- Extraction: 99% EXTRACTED · 1% INFERRED · 0% AMBIGUOUS · INFERRED: 86 edges (avg confidence: 0.91)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `e63349e3`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- public.referrals
- ReferralDetailView.tsx
- 0001_schema.sql
- queue-model.ts
- public.app_settings
- cn
- public.sms_messages
- display.ts
- TemplatesTab.tsx
- referrals.ts
- CadenceTab.tsx
- 0015_import.sql
- supabase/index.ts
- ReferrerRepository
- UserRepository
- referrer-master.ts
- public.clinics
- DashboardPage.tsx
- ReferralsWorkspace.tsx
- DoNotContactPage.tsx
- ReferrerForm.tsx
- Lint Tooling
- LogOutcomeSheet.tsx
- RolesTab.tsx
- coax.ts
- Supabase: Ethos Referrals
- badges.tsx
- _helpers.sql
- public.app_settings
- ReferralFormPage.tsx
- PatientDetailsPanel.tsx
- TypeScript Config
- Design system: Ethos Referrals
- notifyError
- Field
- Product Brand and Safety
- ImportPage.tsx
- 0007_referrers_practices_notices.sql
- Referral
- Button
- pg_temp.ref_input
- ImportRepository
- BatchDialog.tsx
- data-table.tsx
- import/types.ts
- package.json
- Queries, paging and the 1,000 row limit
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
- UsersTab.tsx
- parse-client.ts
- phase4c_queue_filters.test.sql
- SmsRepository
- kpi-card.tsx
- phase4d_inbox_read.test.sql
- Batch Actions and Permissions
- repository.ts
- NPM Scripts
- NewReferralPage.tsx
- sections.tsx
- phase4f_user_delete.test.sql
- Field
- vite.config.ts
- ReferrerDetailPage.tsx
- phase4j_work_queue_rules.test.sql
- SmsComposerDialog.tsx
- Vite Env Types
- sms_messages
- 0033_coax_trail.sql
- set_updated_at
- 0002_auth_and_permissions.sql
- supabase/index.ts
- DoNotContactPage.tsx
- audit_log
- next_reference_number
- referrers
- anon
- phase2d_checks.test.sql
- Shared components
- NoticeEmailDialog.tsx
- sections.tsx
- Shared components inventory
- normalise.ts
- supabase/index.ts
- phase3f_master.test.sql
- phase2b_referrers.test.sql
- main.tsx
- import_rows
- phase3e_import.test.sql
- phase4e_multi_select.test.sql
- phase3o_coax.test.sql
- data/hooks.ts
- phase4k_export_permission.test.sql
- phase4_preload_users.test.sql
- phase4i_language_urgent.test.sql
- pg_temp.dcand
- phase4g_owner.test.sql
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
- `10.2 Patterns: summary cards, pill filters and tabs` --references--> `ViewCards()`  [INFERRED]
  DESIGN.md → src/components/ui/view-cards.tsx
- `Queries, paging and the 1,000 row limit` --references--> `ReferralSortField`  [INFERRED]
  supabase/README.md → src/data/repository.ts
- `Supabase CLI access` --references--> `Referral`  [INFERRED]
  CLAUDE.md → src/domain/entities.ts
- `Queries, paging and the 1,000 row limit` --references--> `ReferralRow`  [INFERRED]
  supabase/README.md → src/data/repository.ts

## Import Cycles
- None detected.

## Hyperedges (group relationships)
- **Public form isolation from the staff app and data** — docs_deploy_public_form, design_public_form, supabase_readme_security_model, product_platform_web [INFERRED 0.85]
- **Capability map enforced in UI, mock repository and database** — product_data_maintenance_and_permissions, product_capability_matrix, supabase_readme_permissions, supabase_readme_security_model [INFERRED 0.95]
- **Server paging pattern across design, data layer and components** — design_server_paging, supabase_readme_queries_paging_and_the_1_000_row_limit, src_components_readme_data_display, design_build_screen_checklist [INFERRED 0.95]

## Communities (123 total, 30 thin omitted)

### Community 0 - "public.referrals"
Cohesion: 0.04
Nodes (31): api.attachment_add(), api.attachments_list(), api.contact_log(), api.contacts_list(), api.contacts_list_all(), api.referral_create_booked(), api.referral_get(), api.referral_set_age_group() (+23 more)

### Community 1 - "ReferralDetailView.tsx"
Cohesion: 0.09
Nodes (45): IconButton, Textarea, Dialog(), BROWSER_TAB_PANEL, BROWSER_TAB_STRIP, BROWSER_TAB_TRIGGER, Tabs, TabsContent() (+37 more)

### Community 2 - "0001_schema.sql"
Cohesion: 0.13
Nodes (31): attachments, attachments_referral, attachments_uploaded_by, contact_attempts, contact_attempts_referral, contact_attempts_sms, contact_attempts_staff_at, import_batches (+23 more)

### Community 3 - "queue-model.ts"
Cohesion: 0.07
Nodes (39): CLOSED_STATUSES, DEFAULT_CADENCE, isOpenStatus(), nextAction(), TRACKER_STAGE_LABELS, trackerStageIndex(), CadenceSettings, ContactStepperProps (+31 more)

### Community 4 - "public.app_settings"
Cohesion: 0.16
Nodes (14): public.apply_contact_log(), public.messaging_enabled(), api.registration_domain_add(), api.registration_domain_remove(), api.registration_domains_list(), public.registration_domains, public.registration_refusal(), api.sms_due_plan() (+6 more)

### Community 5 - "cn"
Cohesion: 0.08
Nodes (40): react, EVENTS, Monogram(), Wordmark(), BadgeProps, ButtonProps, ButtonSize, ButtonVariant (+32 more)

### Community 7 - "public.sms_messages"
Cohesion: 0.06
Nodes (40): audit_log_entity_id, cadence_steps_recalc, public.step_due_at(), public.queue_items(), api.sms_link_inbound(), api.sms_resend(), api.sms_resolve_review(), api.sms_send() (+32 more)

### Community 8 - "display.ts"
Cohesion: 0.17
Nodes (11): AGE_GROUP_LABELS, Meta, SMS_STATUS_META, SOURCE_META, SUBMISSION_LABELS, ClosedReason, ReferralSource, SubmissionType (+3 more)

### Community 9 - "TemplatesTab.tsx"
Cohesion: 0.11
Nodes (26): queryKeys, useCreateTemplate(), useDeleteTemplate(), useSaveTemplate(), useUpdateLookups(), ALLOWED, countSms(), FIELD_GROUPS (+18 more)

### Community 10 - "referrals.ts"
Cohesion: 0.09
Nodes (23): ReferralFilterQuery, AttachmentListSchema, BatchResultSchema, ContactListSchema, contacts, DeletedSchema, filters(), queueArgs() (+15 more)

### Community 11 - "CadenceTab.tsx"
Cohesion: 0.19
Nodes (16): SaveBar(), SaveBarProps, useSettings(), useSmsTemplates(), useUpdateSettings(), CadenceForm(), CadenceTab(), CHANNELS (+8 more)

### Community 12 - "0015_import.sql"
Cohesion: 0.09
Nodes (13): public.batch_selection_ids(), api.import_batches_list(), api.import_commit_chunk(), api.import_rollback_chunk(), api.import_stage_begin(), api.import_stage_finish(), api.import_stage_rows(), public.import_batch_json() (+5 more)

### Community 13 - "supabase/index.ts"
Cohesion: 0.06
Nodes (24): LookupRepository, SettingsRepository, StaffRepository, audit, AuditListSchema, CoaxLocationPageSchema, CoaxLocationRowSchema, lookups (+16 more)

### Community 14 - "ReferrerRepository"
Cohesion: 0.11
Nodes (8): NewReferrerNotice, ReferrerRepository, Practice, Referrer, ReferrerNotification, NoticeEmailDialogProps, PracticeFormSheetProps, ReferrerFormSheetProps

### Community 15 - "UserRepository"
Cohesion: 0.12
Nodes (8): Bootstrap, UserQuery, UserRepository, AppUser, AppUserStatus, RoleInfo, RolesMatrix, StaffRole

### Community 16 - "referrer-master.ts"
Cohesion: 0.23
Nodes (15): codeKey(), headerKey(), parsePhoneCell(), col(), edgeKey(), get(), intOf(), nameKey() (+7 more)

### Community 17 - "public.clinics"
Cohesion: 0.08
Nodes (44): api.notices_page(), api.referrer_history_page(), api.referrer_history_stats(), api.referrers_list(), api.referrers_search(), public.referrer_validate(), api.referral_possible_duplicates(), api.referrals_export_csv() (+36 more)

### Community 18 - "DashboardPage.tsx"
Cohesion: 0.10
Nodes (26): STATUS_META, arcPath(), BarItem, BarList(), ChartTable, fmtCount, fmtShare(), MonthBars() (+18 more)

### Community 19 - "ReferralsWorkspace.tsx"
Cohesion: 0.06
Nodes (25): statusRowClass(), BatchDialogKind, BatchMoreMenu(), DisabledMenuItem(), MenuItem(), ReferrerLink(), exportReferralsCsv(), useNames() (+17 more)

### Community 20 - "DoNotContactPage.tsx"
Cohesion: 0.08
Nodes (31): DatePicker(), validate(), DatePickerProps, CheckboxProps, controlClass, FieldContext, FieldContextValue, FieldProps (+23 more)

### Community 21 - "ReferrerForm.tsx"
Cohesion: 0.08
Nodes (38): react-router-dom, COPY, Combobox(), choose(), onKeyDown(), ComboboxOption, KeyValue(), useCreatePractice() (+30 more)

### Community 22 - "Lint Tooling"
Cohesion: 0.09
Nodes (25): devDependencies, eslint@^9.39.5, @eslint/js@^9.39.5, eslint-plugin-react-hooks@^5.2.0, eslint-plugin-react-refresh@^0.5.8, globals@^17.14.0, tailwindcss@^4.3.5, tsx@^4.23.15 (+17 more)

### Community 23 - "LogOutcomeSheet.tsx"
Cohesion: 0.14
Nodes (15): Sheet(), useLogContact(), useReferral(), OUTCOME_META, BOOKING_OUTCOMES, CALL_OUTCOMES, LogOutcomeSheet(), NEEDS_REASON (+7 more)

### Community 24 - "RolesTab.tsx"
Cohesion: 0.12
Nodes (15): catalogue, off, on, unchanged, useRolesMatrix(), useSetRolePermissions(), PermissionInfo, RoleGrant (+7 more)

### Community 25 - "coax.ts"
Cohesion: 0.06
Nodes (51): Enquiry, Target, CoaxEvent, isoDate, MAGIC, Payload, publicReferralSchema, constantTimeEquals() (+43 more)

### Community 26 - "Supabase: Ethos Referrals"
Cohesion: 0.27
Nodes (10): Supabase deployment step, Constraints (cadence, duplicates, copy), Evidence on hand, Apply order, Dedupe, Environment variables, Layout (migrations, seed, functions), Open issues (+2 more)

### Community 27 - "badges.tsx"
Cohesion: 0.12
Nodes (31): 8. Status palette, MetaBadge(), OutcomeBadge(), ROW_TINT, SmsStatusBadge(), StatusBadge(), TINTED_STATUSES, toneClass (+23 more)

### Community 28 - "_helpers.sql"
Cohesion: 0.32
Nodes (5): pg_temp.as_owner(), pg_temp.check_true(), pg_temp.expect_error(), t_log, t_vars

### Community 29 - "public.app_settings"
Cohesion: 0.05
Nodes (47): authorize(), handle_new_user(), on_auth_user_created, write_audit(), api.app_bootstrap(), api.roles_list(), api.user_link_staff(), api.user_set_role() (+39 more)

### Community 30 - "ReferralFormPage.tsx"
Cohesion: 0.25
Nodes (6): @fontsource/montserrat@^5.3.0, @fontsource/quicksand@^5.3.0, @fontsource/montserrat, @fontsource/quicksand, router, ReferralFormPage()

### Community 31 - "PatientDetailsPanel.tsx"
Cohesion: 0.29
Nodes (7): useNow(), useUpdateReferralDetails(), canDo(), clinicName(), orthoName(), PatientDetailsPanel(), receivedDate()

### Community 32 - "TypeScript Config"
Cohesion: 0.09
Nodes (21): compilerOptions, allowImportingTsExtensions, baseUrl, isolatedModules, jsx, lib, module, moduleResolution (+13 more)

### Community 33 - "Design system: Ethos Referrals"
Cohesion: 0.08
Nodes (25): 10.2 Patterns: summary cards, pill filters and tabs, 10.5 Inline editing (record fields), 11. Interaction rules, 12. Public referral form (`refer.html`), 13. Copy rules, 14. How to build a screen, 15. Files, 1. Direction (+17 more)

### Community 34 - "notifyError"
Cohesion: 0.12
Nodes (31): 10.1 State copy, 10. Components and states, notifyError(), notifySuccess(), useAddRegistrationDomain(), useRegistrationDomains(), useRemoveRegistrationDomain(), confirmRollback() (+23 more)

### Community 35 - "Field"
Cohesion: 0.11
Nodes (21): Select, useCoaxLocations(), useConfirmCoaxLocation(), CoaxLocation, ClinicDialog(), CoaxCell(), CoaxCellProps, DialogProps (+13 more)

### Community 36 - "Product Brand and Safety"
Cohesion: 0.14
Nodes (17): Icons (Lucide), Identity and safety, Ethos Referrals product, Accessibility and Inclusion, Capabilities in the prototype, Capabilities and Constraints, Evidence on Hand, Operating context (+9 more)

### Community 37 - "ImportPage.tsx"
Cohesion: 0.12
Nodes (31): RadioGroup(), PageHeader(), PageHeaderProps, Panel(), useCommitImport(), useCommitMaster(), useImportRows(), useLinkReferrers() (+23 more)

### Community 38 - "0007_referrers_practices_notices.sql"
Cohesion: 0.06
Nodes (18): api.notice_create(), api.notices_list(), api.practice_create(), api.practice_get(), api.practice_update(), api.practices_list(), api.practices_search(), api.referrer_create() (+10 more)

### Community 39 - "Referral"
Cohesion: 0.06
Nodes (29): graphify, Supabase CLI access, useSendNow(), ReferralRepository, Attachment, NewReferral, Referral, CLINIC_TZ (+21 more)

### Community 40 - "Button"
Cohesion: 0.14
Nodes (31): Badge(), Button, EmptyState(), Skeleton(), useImportBatches(), useLinkInbound(), useMarkSmsRead(), useReferrals() (+23 more)

### Community 41 - "pg_temp.ref_input"
Cohesion: 0.07
Nodes (10): public.referral_filter_args(), public.referral_where(), api.batch_run(), api.referrals_export_csv(), pg_temp.ref_input(), t_ids, pg_temp.mk(), pg_temp.tid() (+2 more)

### Community 42 - "ImportRepository"
Cohesion: 0.27
Nodes (3): ImportRepository, ImportBatch, ImportRow

### Community 43 - "BatchDialog.tsx"
Cohesion: 0.13
Nodes (23): notifyWithAction(), useBatchPreview(), useBatchReferrals(), useLookups(), BATCH_MAX_ROWS, BatchParams, BatchRequest, BatchSkip (+15 more)

### Community 44 - "data-table.tsx"
Cohesion: 0.12
Nodes (24): columnLabel(), DataTable(), DataTableProps, Density, hasAccessor(), headerWidth(), isServerSorted(), Pager() (+16 more)

### Community 45 - "import/types.ts"
Cohesion: 0.17
Nodes (19): ImportContactDraft, Lookups, Clinic, ClinicAlias, OrthoAlias, Orthodontist, RosterEntry, Staff (+11 more)

### Community 46 - "package.json"
Cohesion: 0.06
Nodes (43): dependencies, clsx@^2.1.1, date-fns@^4.4.0, @hookform/resolvers@^3.10.0, lucide-react@^1.80.0, @radix-ui/react-checkbox@^1.4.1, @radix-ui/react-dialog@^1.3.1, @radix-ui/react-popover@^1.3.1 (+35 more)

### Community 47 - "Queries, paging and the 1,000 row limit"
Cohesion: 0.29
Nodes (8): List filter standard (view cards), Server paging, sorting and filtering, Summary cards, pill filters and tabs, Data display (DataTable, ViewCards, Pager), Summary and filters (KpiCard, PillFilter), NoticeRow, ReferrerRow, Queries, paging and the 1,000 row limit

### Community 48 - "form.ts"
Cohesion: 0.18
Nodes (18): parseAuDate(), isoDate, publicReferralSchema, ageFromTypedDob(), buildPayload(), Errors, isFutureIso(), Submitter (+10 more)

### Community 49 - "Ethos Referrals design system"
Cohesion: 0.12
Nodes (18): Ethos Referrals design system, How to build a screen checklist, Dark colour tokens, Light colour tokens, Colour tokens (palette v2), Copy rules, Drawer slide-over panel, Design system files (+10 more)

### Community 50 - "referrer_history"
Cohesion: 0.20
Nodes (10): ortho_aliases, ortho_aliases_lower_alias, ortho_aliases_orthodontist, orthodontists, orthodontists_updated_at, referrer_history, referrer_history_clinic, referrer_history_orthodontist (+2 more)

### Community 51 - "TodayPage.tsx"
Cohesion: 0.07
Nodes (46): 10.4 Bulk actions (selection and the batch bar), Editing: `ui/inline-edit.tsx`, `ui/batch-selection.tsx`, BatchBar(), BatchBarProps, PageSelectCheckbox(), RowSelectCheckbox(), SelectionApi, SelectionContext (+38 more)

### Community 52 - "auth.tsx"
Cohesion: 0.11
Nodes (21): AuthContext, AuthContextValue, AuthProvider(), AuthState, AuthStatus, KNOWN_PERMISSIONS, NoAccessReason, ROLE_LABELS (+13 more)

### Community 54 - "src/import/index.ts"
Cohesion: 0.18
Nodes (15): matchNames(), dedupeKey(), normaliseName(), possibleDuplicates(), nameKey(), firstScore(), IndexedReferrer, lastScore() (+7 more)

### Community 55 - "phase3k_clinics_orthodontists_master.test.sql"
Cohesion: 0.40
Nodes (3): pg_temp.prac(), t_dated, t_short

### Community 56 - "Supabase: Ethos Referrals"
Cohesion: 0.18
Nodes (13): Public referral form (refer.html), 1. Staff app (`referrals.`), 2. Public referral form (`refer.`), 3. Supabase (once the adapter is live), 4. Checks before go live, Checks before go live, Deploying Ethos Referrals, Public referral form deployment (refer hostname) (+5 more)

### Community 57 - "check-permissions.mjs"
Cohesion: 0.09
Nodes (20): app, block(), db, grants(), grantsIn(), helpers, keysIn(), later (+12 more)

### Community 59 - "enums.ts"
Cohesion: 0.07
Nodes (36): AppUserSchema, AppUserStatusSchema, CadenceSettingsSchema, CadenceStepConfig, CadenceStepConfigSchema, id, isoDate, isoDateTime (+28 more)

### Community 60 - "UsersTab.tsx"
Cohesion: 0.17
Nodes (13): 10.3 Lists: server paging, sorting and filtering (default for every list screen), @tanstack/react-table, HeaderSearch(), onKeyDown(), pick(), Data display: `ui/data-table.tsx`, `ui/timeline.tsx`, `ui/surfaces.tsx`, useReferralMatches(), PAGE_SIZE (+5 more)

### Community 61 - "parse-client.ts"
Cohesion: 0.15
Nodes (18): MasterLoad, ReferrerHistory, scope, MasterSummary, ParseKind, ParseOutput, ParseProgress, WorkerIn (+10 more)

### Community 63 - "SmsRepository"
Cohesion: 0.16
Nodes (5): QueueRow, SmsRepository, SmsRow, SmsMessage, SmsTemplate

### Community 64 - "kpi-card.tsx"
Cohesion: 0.39
Nodes (6): KPI_NUMBER_TONE, KpiCard(), KpiCardProps, SoftTone, ViewCardItem, ViewCards()

### Community 66 - "Batch Actions and Permissions"
Cohesion: 0.22
Nodes (10): Bulk actions, Inline editing, Batch actions (rules), Capability matrix (before and after), Capability matrix: before and after, Data maintenance and permissions, Patient detail edits, Editing and bulk actions (InlineEdit, batch selection) (+2 more)

### Community 67 - "repository.ts"
Cohesion: 0.06
Nodes (42): AuditRepository, BatchOutcome, BatchSample, BookedAtReceipt, ChangeStatusInput, CoaxLocationPage, ContactRepository, DashboardQuery (+34 more)

### Community 68 - "NPM Scripts"
Cohesion: 0.29
Nodes (7): scripts, build, check:permissions, dev, lint, preview, typecheck

### Community 69 - "NewReferralPage.tsx"
Cohesion: 0.08
Nodes (33): useCreateBooked(), useCreateNotification(), useCreateReferral(), useStaff(), ACCEPTED_TYPES_LABEL_STAFF, ALLOWED_MIME, MAX_FILE_BYTES, MAX_STAGED_FILES (+25 more)

### Community 70 - "sections.tsx"
Cohesion: 0.08
Nodes (28): Choice, Choices, EMPTY, useChoices(), PublicReferralPayload, PublicButton(), EMPTY_FORM, FormState (+20 more)

### Community 72 - "Field"
Cohesion: 0.05
Nodes (65): AccountMenu(), AppShell(), BottomLink(), initialsOf(), isActive(), MoreGroup(), SideLink(), useAuth() (+57 more)

### Community 73 - "vite.config.ts"
Cohesion: 0.20
Nodes (8): @tailwindcss/vite@^4.3.5, vite@^6.4.6, vite-plugin-pwa@^2.0.0, @vitejs/plugin-react@^4.7.0, @tailwindcss/vite, vite, vite-plugin-pwa, @vitejs/plugin-react

### Community 74 - "ReferrerDetailPage.tsx"
Cohesion: 0.19
Nodes (19): useReferrerHistoryPage(), useReferrerHistoryStats(), useReferrers(), ReferrerDetailPage(), PracticeName(), ReferrerCard(), ReferrerNameLink(), ReferrersPage() (+11 more)

### Community 75 - "phase4j_work_queue_rules.test.sql"
Cohesion: 0.83
Nodes (3): pg_temp.mk(), pg_temp.st(), t_j

### Community 76 - "SmsComposerDialog.tsx"
Cohesion: 0.12
Nodes (18): useDuePlan(), BatchResult, BatchSelection, DuePlan, SendNowRequest, SendNowResult, BatchDialogProps, STAGE_NAMES (+10 more)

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
Cohesion: 0.10
Nodes (17): current_staff_id(), guard_profile_change(), make_unique_initials(), on_auth_user_email_changed, permissions, profiles, profiles_email_lower, profiles_guard (+9 more)

### Community 85 - "supabase/index.ts"
Cohesion: 0.13
Nodes (19): DashboardRepository, RegistrationDomain, dashboard, createSupabaseRepository(), listUsers(), setUserStatus(), DuePlanSchema, RawPage (+11 more)

### Community 89 - "DoNotContactPage.tsx"
Cohesion: 0.17
Nodes (16): describeSort(), SortOption, ActiveFilterChip, FilterGroup, MobileListControls(), MobileListControlsProps, SortSheet(), SortSheetProps (+8 more)

### Community 90 - "audit_log"
Cohesion: 0.40
Nodes (5): audit_log, audit_log_at, audit_log_entity, audit_log_no_change, audit_log_no_truncate

### Community 92 - "referrers"
Cohesion: 0.25
Nodes (8): practices, practices_updated_at, referrers, referrers_name, referrers_practice, referrers_primary_clinic, referrers_primary_orthodontist, practices_name_postcode_norm

### Community 97 - "anon"
Cohesion: 0.06
Nodes (49): audit_log_immutable(), api.audit_list(), api.lookups_get(), api.lookups_update(), api.settings_get(), api.settings_update(), api.sms_template_save(), api.sms_templates_list() (+41 more)

### Community 99 - "Shared components"
Cohesion: 0.17
Nodes (12): Actions: `ui/button.tsx`, Brand: `brand/wordmark.tsx`, Drawer: `features/queue/ReferralDrawer.tsx`, Feedback: `ui/toast.tsx`, Forms: `ui/forms.tsx`, Icons: `ui/icons.tsx`, Navigation and layout: `ui/tabs.tsx`, `ui/page-header.tsx`, `ui/split-view.tsx`, Overlays: `ui/overlays.tsx` (+4 more)

### Community 100 - "NoticeEmailDialog.tsx"
Cohesion: 0.16
Nodes (17): useUpdateNotification(), NoticeTemplate, ReferrerNotificationKind, DEFAULT_NOTICE_TEMPLATES, mailtoHref(), MISSING_INFO_OPTIONS, missingItemsText(), NOTICE_KIND_LABELS (+9 more)

### Community 104 - "sections.tsx"
Cohesion: 0.10
Nodes (30): date-fns, CalendarDateField(), CalendarDateFieldProps, iso(), WEEKDAYS, CheckField(), CheckFieldProps, ChoiceGroup() (+22 more)

### Community 105 - "Shared components inventory"
Cohesion: 0.18
Nodes (11): Components and states, Shared components inventory, Actions (Button, IconButton), Brand (Wordmark, Monogram), Conventions, ReferralDrawer, Feedback (toasts), Forms (Field, Input, Select, Checkbox, RadioGroup) (+3 more)

### Community 106 - "normalise.ts"
Cohesion: 0.10
Nodes (38): cellText(), channelFor(), CLINIC_UTC_OFFSET, dayNoonIso(), dayStartIso(), EXCEL_EPOCH_UTC, hashString(), isAffirmativeOnly() (+30 more)

### Community 107 - "supabase/index.ts"
Cohesion: 0.07
Nodes (29): zod@^3.25.76, zod, MasterLoadCounts, StageImportRow, ChunkSchema, imports, loadMasterPart(), MasterChunkSchema (+21 more)

### Community 109 - "phase3f_master.test.sql"
Cohesion: 0.47
Nodes (4): pg_temp.mid(), pg_temp.mlast(), t_ids, t_mres

### Community 113 - "main.tsx"
Cohesion: 0.15
Nodes (10): @fontsource/figtree@^5.3.0, react-dom@^18.3.1, sonner@^2.0.8, @tanstack/react-query@^5.108.4, @fontsource/figtree, react-dom, sonner, @tanstack/react-query (+2 more)

### Community 114 - "import_rows"
Cohesion: 0.29
Nodes (7): import_rows, import_rows_batch_sheet_row, import_rows_referral, import_rows_row_hash, import_rows_applied_hash, import_rows_batch_key, import_rows_batch_seq

### Community 116 - "phase3e_import.test.sql"
Cohesion: 0.38
Nodes (4): pg_temp.icall(), pg_temp.iid(), t_chunk, t_ids

### Community 120 - "data/hooks.ts"
Cohesion: 0.04
Nodes (25): clockListeners, clockNow, LIVE, subscribeClock(), useCreateUser(), useDeleteUser(), useRefreshPeople(), useRoles() (+17 more)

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
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 773 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **30 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `react` connect `cn` to `ReferralDetailView.tsx`, `TemplatesTab.tsx`, `CadenceTab.tsx`, `DashboardPage.tsx`, `ReferralsWorkspace.tsx`, `DoNotContactPage.tsx`, `ReferrerForm.tsx`, `LogOutcomeSheet.tsx`, `RolesTab.tsx`, `badges.tsx`, `ReferralFormPage.tsx`, `PatientDetailsPanel.tsx`, `notifyError`, `Field`, `ImportPage.tsx`, `Referral`, `Button`, `BatchDialog.tsx`, `data-table.tsx`, `package.json`, `TodayPage.tsx`, `auth.tsx`, `UsersTab.tsx`, `NewReferralPage.tsx`, `sections.tsx`, `Field`, `ReferrerDetailPage.tsx`, `SmsComposerDialog.tsx`, `DoNotContactPage.tsx`, `NoticeEmailDialog.tsx`, `sections.tsx`, `main.tsx`, `data/hooks.ts`?**
  _High betweenness centrality (0.039) - this node is a cross-community bridge._
- **What connects `Actions (Button, IconButton)`, `Brand (Wordmark, Monogram)`, `Conventions` to the rest of the system?**
  _19 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `public.referrals` be split into smaller, more focused modules?**
  _Cohesion score 0.04230769230769231 - nodes in this community are weakly interconnected._
- **Why does `Queries, paging and the 1,000 row limit` connect `Queries, paging and the 1,000 row limit` to `DoNotContactPage.tsx`, `Supabase: Ethos Referrals`, `UsersTab.tsx`, `SmsRepository`?**
  _High betweenness centrality (0.023) - this node is a cross-community bridge._
- **Should `ReferralDetailView.tsx` be split into smaller, more focused modules?**
  _Cohesion score 0.09350649350649351 - nodes in this community are weakly interconnected._

### Low-confidence Hints
_AMBIGUOUS edges — the extractor was unsure. Verify before acting on these._

- **What is the exact relationship between `ReferralDrawer` and `Drawer slide-over panel`?**
  _Edge tagged AMBIGUOUS (relation: conceptually_related_to) - confidence is low._
- **What is the exact relationship between `Brand commitments` and `Light colour tokens`?**
  _Edge tagged AMBIGUOUS (relation: conceptually_related_to) - confidence is low._