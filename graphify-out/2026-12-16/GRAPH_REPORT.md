# Graph Report - referral  (2026-12-16)

## Corpus Check
- 275 files · ~287,032 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 9 file(s) not represented in the graph (top: (none) 6, .example 1, .jsonc 1)

## Summary
- 2681 nodes · 7448 edges · 122 communities (92 shown, 30 thin omitted)
- Extraction: 99% EXTRACTED · 1% INFERRED · 0% AMBIGUOUS · INFERRED: 86 edges (avg confidence: 0.91)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `eda3e873`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- public.referrals
- Button
- 0001_schema.sql
- queue-model.ts
- InboxPage.tsx
- helpers.ts
- public.profiles
- public.sms_messages
- ReferrerForm.tsx
- TemplatesTab.tsx
- referrals.ts
- normalise.ts
- api.referrals_link_referrers
- supabase/index.ts
- ReferrerRepository
- UserRepository
- tracker.ts
- AppShell.tsx
- DashboardPage.tsx
- CalendarDateField.tsx
- 0007_referrers_practices_notices.sql
- parse-client.ts
- Lint Tooling
- permissions.ts
- check-role-grid.ts
- coax.ts
- package.json
- zod
- _helpers.sql
- vite.config.ts
- ImportRepository
- referrer-master.ts
- TypeScript Config
- Design system: Ethos Referrals
- notifyError
- Input
- Product Brand and Safety
- domain/index.ts
- SendMessagesDialog.tsx
- ReferralRepository
- ReferralDetailView.tsx
- api.queue_page
- entities.ts
- DoNotContactPage
- utils.ts
- dependencies
- form.ts
- Ethos Referrals design system
- referrer_history
- TodayPage.tsx
- cn
- src/import/index.ts
- phase3k_clinics_orthodontists_master.test.sql
- Supabase: Ethos Referrals
- check-permissions.mjs
- phase4b_timeline.test.sql
- RolesTab.tsx
- data/hooks.ts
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
- enums.ts
- ReferrerDetailPage.tsx
- anon
- Vite Env Types
- public.clinics
- sms_messages
- 0033_coax_trail.sql
- set_updated_at
- 0002_auth_and_permissions.sql
- ReferralsWorkspace.tsx
- public.app_settings
- contract.ts
- audit_log
- next_reference_number
- referrers
- ReferralFormPage.tsx
- phase2d_checks.test.sql
- Shared components
- notices.ts
- ReferrerPanel.tsx
- sections.tsx
- Shared components inventory
- normalise.ts
- imports.ts
- pg_temp.pubform
- phase3f_master.test.sql
- templates.ts
- phase2b_referrers.test.sql
- phase3c_batch.test.sql
- import_rows
- 0051_multi_select_filters.sql
- phase3e_import.test.sql
- phase4e_multi_select.test.sql
- phase3o_coax.test.sql
- Queries, paging and the 1,000 row limit
- v_statuses
- phase4_preload_users.test.sql
- supabase/index.ts
- sections.tsx
- pg_temp.ccand
- main.tsx
- clinics

## God Nodes (most connected - your core abstractions)
1. `Button` - 107 edges
2. `cn()` - 89 edges
3. `react` - 82 edges
4. `notifyError()` - 67 edges
5. `ReferralDetailView()` - 65 edges
6. `notifySuccess()` - 62 edges
7. `Field()` - 60 edges
8. `TodayPage()` - 59 edges
9. `ReferralsWorkspace()` - 58 edges
10. `Input` - 52 edges

## Surprising Connections (you probably didn't know these)
- `10.4 Bulk actions (selection and the batch bar)` --references--> `BatchSelection`  [INFERRED]
  DESIGN.md → src/data/repository.ts
- `Supabase CLI access` --references--> `Referral`  [INFERRED]
  CLAUDE.md → src/domain/entities.ts
- `Queries, paging and the 1,000 row limit` --references--> `ReferralRow`  [INFERRED]
  supabase/README.md → src/data/repository.ts
- `Queries, paging and the 1,000 row limit` --references--> `ReferralSortField`  [INFERRED]
  supabase/README.md → src/data/repository.ts
- `11. Interaction rules` --references--> `showUndoToast()`  [INFERRED]
  DESIGN.md → src/components/ui/toast.tsx

## Import Cycles
- None detected.

## Hyperedges (group relationships)
- **Public form isolation from the staff app and data** — docs_deploy_public_form, design_public_form, supabase_readme_security_model, product_platform_web [INFERRED 0.85]
- **Capability map enforced in UI, mock repository and database** — product_data_maintenance_and_permissions, product_capability_matrix, supabase_readme_permissions, supabase_readme_security_model [INFERRED 0.95]
- **Server paging pattern across design, data layer and components** — design_server_paging, supabase_readme_queries_paging_and_the_1_000_row_limit, src_components_readme_data_display, design_build_screen_checklist [INFERRED 0.95]

## Communities (122 total, 30 thin omitted)

### Community 0 - "public.referrals"
Cohesion: 0.05
Nodes (26): api.referrer_create(), api.attachment_add(), api.attachment_remove(), api.attachments_list(), api.contact_log(), api.contacts_list(), api.contacts_list_all(), api.referral_get() (+18 more)

### Community 1 - "Button"
Cohesion: 0.05
Nodes (58): Button, ButtonSize, ButtonVariant, sizes, variants, DatePicker(), DatePickerProps, Checkbox() (+50 more)

### Community 2 - "0001_schema.sql"
Cohesion: 0.13
Nodes (31): attachments, attachments_referral, attachments_uploaded_by, contact_attempts, contact_attempts_referral, contact_attempts_sms, contact_attempts_staff_at, import_batches (+23 more)

### Community 3 - "queue-model.ts"
Cohesion: 0.07
Nodes (33): receivedText(), actionFor(), BUCKET_GROUP_OF, BUCKET_META, BUCKET_ORDER, BucketGroup, BucketKey, buildToCallItems() (+25 more)

### Community 4 - "InboxPage.tsx"
Cohesion: 0.08
Nodes (42): MobileListControls(), PageHeader(), PageHeaderProps, BROWSER_TAB_PANEL, BROWSER_TAB_STRIP, BROWSER_TAB_TRIGGER, Tabs, TabsContent() (+34 more)

### Community 5 - "helpers.ts"
Cohesion: 0.31
Nodes (7): 11. Interaction rules, ageInYears(), deriveAgeGroup(), formatAuMobile(), isAuPostcode(), monthOfRange(), monthRange()

### Community 6 - "public.profiles"
Cohesion: 0.05
Nodes (45): authorize(), handle_new_user(), make_unique_initials(), on_auth_user_created, write_audit(), api.app_bootstrap(), audit_log_entity_id, api.referrals_export_csv() (+37 more)

### Community 7 - "public.sms_messages"
Cohesion: 0.08
Nodes (28): api.sms_link_inbound(), api.sms_resend(), api.sms_resolve_review(), api.sms_send(), public.cadence_template_key(), public.queue_cadence_sms(), public.render_sms_body(), api.batch_run() (+20 more)

### Community 8 - "ReferrerForm.tsx"
Cohesion: 0.06
Nodes (59): Combobox(), choose(), onKeyDown(), ComboboxOption, ComboboxProps, describeSort(), SortSheet(), PillFilter() (+51 more)

### Community 9 - "TemplatesTab.tsx"
Cohesion: 0.07
Nodes (34): queryKeys, Lookups, CoaxRenderContext, coaxVariants(), defaultCoaxKey(), renderCoaxBody(), SendResultPanel(), SmsComposer() (+26 more)

### Community 10 - "referrals.ts"
Cohesion: 0.08
Nodes (21): BatchResult, BatchSelection, ContactRepository, ReferralQuery, AttachmentListSchema, BatchResultSchema, ContactListSchema, DeletedSchema (+13 more)

### Community 11 - "normalise.ts"
Cohesion: 0.16
Nodes (18): scope, WorkerOut, REFERRER_MASTER_SHEET_NAMES, TRACKER_SHEET_NAMES, headerKey(), assignKeys(), buildPlan(), CLOSED_BY_STATUS (+10 more)

### Community 12 - "api.referrals_link_referrers"
Cohesion: 0.26
Nodes (3): api.referrals_link_referrers(), api.referrals_link_referrers(), api.referrals_link_referrers()

### Community 13 - "supabase/index.ts"
Cohesion: 0.06
Nodes (13): AuditRepository, LookupRepository, SettingsRepository, StaffRepository, AuditListSchema, CoaxLocationPageSchema, CoaxLocationRowSchema, lookups (+5 more)

### Community 16 - "tracker.ts"
Cohesion: 0.14
Nodes (21): Clinic, ClinicAlias, NewReferral, OrthoAlias, Orthodontist, Staff, ContactChannel, ContactOutcome (+13 more)

### Community 17 - "AppShell.tsx"
Cohesion: 0.09
Nodes (34): cmdk, AccountMenu(), AppShell(), BottomLink(), initialsOf(), isActive(), MoreGroup(), SideLink() (+26 more)

### Community 18 - "DashboardPage.tsx"
Cohesion: 0.11
Nodes (24): arcPath(), BarItem, BarList(), ChartTable, fmtCount, fmtShare(), MonthBars(), MonthSeries (+16 more)

### Community 19 - "CalendarDateField.tsx"
Cohesion: 0.18
Nodes (9): date-fns, formatAuDate(), CalendarDateField(), CalendarDateFieldProps, iso(), WEEKDAYS, controlClass, maskDateInput() (+1 more)

### Community 20 - "0007_referrers_practices_notices.sql"
Cohesion: 0.07
Nodes (14): api.notice_create(), api.notice_update(), api.notices_list(), api.practice_create(), api.practice_get(), api.practice_update(), api.practices_list(), api.practices_search() (+6 more)

### Community 21 - "parse-client.ts"
Cohesion: 0.35
Nodes (11): MasterLoad, Practice, Referrer, ReferrerHistory, MasterSummary, ParseKind, ParseProgress, ReferrerMasterResult (+3 more)

### Community 22 - "Lint Tooling"
Cohesion: 0.09
Nodes (25): devDependencies, eslint@^9.39.5, @eslint/js@^9.39.5, eslint-plugin-react-hooks@^5.2.0, eslint-plugin-react-refresh@^0.5.8, globals@^17.14.0, tailwindcss@^4.3.5, tsx@^4.23.15 (+17 more)

### Community 23 - "permissions.ts"
Cohesion: 0.13
Nodes (16): AuthContextValue, AuthState, Bootstrap, RoleInfo, SessionUser, StaffRole, AGENT, canDo() (+8 more)

### Community 24 - "check-role-grid.ts"
Cohesion: 0.20
Nodes (6): catalogue, off, on, unchanged, togglePermission(), drop()

### Community 25 - "coax.ts"
Cohesion: 0.06
Nodes (51): Enquiry, Target, CoaxEvent, isoDate, MAGIC, Payload, publicReferralSchema, constantTimeEquals() (+43 more)

### Community 26 - "package.json"
Cohesion: 0.11
Nodes (18): clsx@^2.1.1, @radix-ui/react-checkbox@^1.4.1, @radix-ui/react-dialog@^1.3.1, @radix-ui/react-tooltip@^1.4.1, @supabase/supabase-js@^2.120.0, @tanstack/react-virtual@^3.14.28, xlsx@https://cdn.sheetjs.com/xlsx-0.20.3/x..., name (+10 more)

### Community 27 - "zod"
Cohesion: 0.33
Nodes (5): zod, count, DashboardOverview, DashboardOverviewSchema, split

### Community 28 - "_helpers.sql"
Cohesion: 0.32
Nodes (5): pg_temp.as_owner(), pg_temp.check_true(), pg_temp.expect_error(), t_log, t_vars

### Community 29 - "vite.config.ts"
Cohesion: 0.20
Nodes (8): @tailwindcss/vite@^4.3.5, vite@^6.4.6, vite-plugin-pwa@^2.0.0, @vitejs/plugin-react@^4.7.0, @tailwindcss/vite, vite, vite-plugin-pwa, @vitejs/plugin-react

### Community 31 - "referrer-master.ts"
Cohesion: 0.21
Nodes (17): digitsOnly(), codeKey(), hashString(), isBlankRow(), parsePhoneCell(), col(), edgeKey(), get() (+9 more)

### Community 32 - "TypeScript Config"
Cohesion: 0.09
Nodes (21): compilerOptions, allowImportingTsExtensions, baseUrl, isolatedModules, jsx, lib, module, moduleResolution (+13 more)

### Community 33 - "Design system: Ethos Referrals"
Cohesion: 0.12
Nodes (17): 10.5 Inline editing (record fields), 12. Public referral form (`refer.html`), 13. Copy rules, 14. How to build a screen, 15. Files, 1. Direction, 2.1 Light (default), 2.2 Dark (+9 more)

### Community 34 - "notifyError"
Cohesion: 0.09
Nodes (39): 10.1 State copy, 10. Components and states, notifyError(), notifySuccess(), showUndoToast(), onCommit(), onCommitMaster(), copy() (+31 more)

### Community 35 - "Input"
Cohesion: 0.10
Nodes (29): Input, Select, useControlProps(), SaveBar(), SaveBarProps, Skeleton(), useCoaxLocations(), useConfirmCoaxLocation() (+21 more)

### Community 36 - "Product Brand and Safety"
Cohesion: 0.13
Nodes (19): Icons (Lucide), Identity and safety, Public referral form (refer.html), Ethos Referrals product, Accessibility and Inclusion, Brand commitments, Capabilities in the prototype, Capabilities and Constraints (+11 more)

### Community 37 - "domain/index.ts"
Cohesion: 0.09
Nodes (35): Badge(), RadioGroup(), useCommitImport(), useCommitMaster(), useImportBatches(), useImportRows(), useLinkReferrers(), useRollbackImport() (+27 more)

### Community 38 - "SendMessagesDialog.tsx"
Cohesion: 0.10
Nodes (21): useDuePlan(), useSendNow(), DuePlan, SendNowRequest, SendNowResult, SmsQuery, DuePlanSchema, RawPage (+13 more)

### Community 40 - "ReferralDetailView.tsx"
Cohesion: 0.08
Nodes (34): useAttachmentLink(), useAttachments(), useAudit(), useContacts(), useReferral(), useReferralNotices(), useRemoveAttachment(), CALL_WORD (+26 more)

### Community 41 - "api.queue_page"
Cohesion: 0.06
Nodes (13): api.queue_page(), api.queue_page(), api.user_delete(), api.user_delete_check(), api.dashboard_metrics(), api.dashboard_metrics(), api.dashboard_overview(), api.dashboard_overview() (+5 more)

### Community 42 - "entities.ts"
Cohesion: 0.04
Nodes (54): AppSettings, AppSettingsSchema, AppUser, AppUserSchema, AppUserStatus, AppUserStatusSchema, Attachment, AttachmentSchema (+46 more)

### Community 44 - "DoNotContactPage"
Cohesion: 0.18
Nodes (12): controlClass, defaultMin(), MONTH_NAMES, monthKey(), MonthPicker(), MonthPickerProps, MultiSelect(), MultiSelectOption (+4 more)

### Community 45 - "utils.ts"
Cohesion: 0.18
Nodes (13): 10.2 Patterns: summary cards, pill filters and tabs, ButtonProps, IconButtonProps, UiIconName, KPI_NUMBER_TONE, KpiCard(), KpiCardProps, SoftTone (+5 more)

### Community 46 - "dependencies"
Cohesion: 0.07
Nodes (27): dependencies, cmdk@^1.1.1, date-fns@^4.4.0, @hookform/resolvers@^3.10.0, lucide-react@^1.80.0, @radix-ui/react-popover@^1.3.1, @radix-ui/react-radio-group@^1.5.1, @radix-ui/react-select@^2.4.1 (+19 more)

### Community 48 - "form.ts"
Cohesion: 0.27
Nodes (12): isAuMobile(), isAuPhone(), parseAuDate(), ageFromTypedDob(), buildPayload(), Errors, isFutureIso(), Submitter (+4 more)

### Community 49 - "Ethos Referrals design system"
Cohesion: 0.12
Nodes (18): Ethos Referrals design system, How to build a screen checklist, Dark colour tokens, Light colour tokens, Colour tokens (palette v2), Copy rules, Drawer slide-over panel, Design system files (+10 more)

### Community 50 - "referrer_history"
Cohesion: 0.20
Nodes (10): ortho_aliases, ortho_aliases_lower_alias, ortho_aliases_orthodontist, orthodontists, orthodontists_updated_at, referrer_history, referrer_history_clinic, referrer_history_orthodontist (+2 more)

### Community 51 - "TodayPage.tsx"
Cohesion: 0.05
Nodes (54): 10.4 Bulk actions (selection and the batch bar), Editing: `ui/inline-edit.tsx`, `ui/batch-selection.tsx`, statusRowClass(), BatchBar(), BatchBarProps, PageSelectCheckbox(), RowSelectCheckbox(), SelectionApi (+46 more)

### Community 52 - "cn"
Cohesion: 0.07
Nodes (45): 8. Status palette, Monogram(), Wordmark(), BadgeProps, MetaBadge(), OutcomeBadge(), ROW_TINT, SmsStatusBadge() (+37 more)

### Community 54 - "src/import/index.ts"
Cohesion: 0.18
Nodes (14): matchNames(), dedupeKey(), normaliseName(), nameKey(), firstScore(), IndexedReferrer, lastScore(), levenshtein() (+6 more)

### Community 55 - "phase3k_clinics_orthodontists_master.test.sql"
Cohesion: 0.40
Nodes (3): pg_temp.prac(), t_dated, t_short

### Community 56 - "Supabase: Ethos Referrals"
Cohesion: 0.13
Nodes (21): 1. Staff app (`referrals.`), 2. Public referral form (`refer.`), 3. Supabase (once the adapter is live), 4. Checks before go live, Checks before go live, Deploying Ethos Referrals, Public referral form deployment (refer hostname), Rollback (+13 more)

### Community 57 - "check-permissions.mjs"
Cohesion: 0.09
Nodes (18): app, block(), db, grants(), grantsIn(), helpers, problems, quoted() (+10 more)

### Community 60 - "RolesTab.tsx"
Cohesion: 0.19
Nodes (7): useRolesMatrix(), useSetRolePermissions(), sameSet(), RolesTab(), change(), effective(), saveAll()

### Community 61 - "data/hooks.ts"
Cohesion: 0.09
Nodes (34): clockListeners, clockNow, useAddRegistrationDomain(), useBatchReferrals(), useCreateUser(), useDeleteReferral(), useDeleteUser(), useInvalidateReferralWorld() (+26 more)

### Community 64 - "cadence.ts"
Cohesion: 0.18
Nodes (12): graphify, Supabase CLI access, CLOSED_STATUSES, DEFAULT_CADENCE, isOpenStatus(), NextAction, nextAction(), stepDueAt() (+4 more)

### Community 66 - "Batch Actions and Permissions"
Cohesion: 0.22
Nodes (10): Bulk actions, Inline editing, Batch actions (rules), Capability matrix (before and after), Capability matrix: before and after, Data maintenance and permissions, Patient detail edits, Editing and bulk actions (InlineEdit, batch selection) (+2 more)

### Community 67 - "repository.ts"
Cohesion: 0.06
Nodes (23): BatchOutcome, BatchSample, CoaxLocationPage, DashboardQuery, DueRow, ImportContactDraft, ImportRowSortField, MasterLoadResult (+15 more)

### Community 68 - "NPM Scripts"
Cohesion: 0.29
Nodes (7): scripts, build, check:permissions, dev, lint, preview, typecheck

### Community 69 - "NewReferralPage.tsx"
Cohesion: 0.05
Nodes (41): useAddAttachment(), useCreateBooked(), useCreateNotification(), useCreateReferral(), useReferralMatches(), useSmsTemplates(), useStaff(), DuplicateCandidate (+33 more)

### Community 70 - "ReferForm.tsx"
Cohesion: 0.12
Nodes (19): Choice, Choices, EMPTY, useChoices(), PublicButton(), EMPTY_FORM, ACCEPTED_MIME, Confirmation() (+11 more)

### Community 72 - "Field"
Cohesion: 0.10
Nodes (46): react, react-router-dom, AuthContext, AuthProvider(), AuthStatus, KNOWN_PERMISSIONS, NoAccessReason, ROLE_LABELS (+38 more)

### Community 73 - "enums.ts"
Cohesion: 0.08
Nodes (25): AGE_GROUPS, AUDIT_ACTIONS, AuditAction, CADENCE_STEPS, CadenceStep, CLOSED_REASONS, ClosedReason, CONTACT_CHANNELS (+17 more)

### Community 74 - "ReferrerDetailPage.tsx"
Cohesion: 0.18
Nodes (15): columnLabel(), DataTable(), DataTableProps, Density, hasAccessor(), headerWidth(), isServerSorted(), Pager() (+7 more)

### Community 75 - "anon"
Cohesion: 0.07
Nodes (40): audit_log_immutable(), api.roles_list(), api.user_link_staff(), api.user_set_role(), api.user_set_status(), api.users_list(), api.audit_list(), api.sms_template_save() (+32 more)

### Community 79 - "public.clinics"
Cohesion: 0.08
Nodes (41): api.lookups_get(), api.lookups_update(), api.notices_page(), api.referrer_history_page(), api.referrer_history_stats(), api.referrers_list(), api.referrers_search(), public.referrer_validate() (+33 more)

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

### Community 85 - "ReferralsWorkspace.tsx"
Cohesion: 0.06
Nodes (40): 10.3 Lists: server paging, sorting and filtering (default for every list screen), @tanstack/react-table, Data display: `ui/data-table.tsx`, `ui/timeline.tsx`, `ui/surfaces.tsx`, SortOption, ActiveFilterChip, FilterGroup, MobileListControlsProps, SortSheetProps (+32 more)

### Community 88 - "public.app_settings"
Cohesion: 0.09
Nodes (22): api.settings_get(), api.settings_update(), api.staff_create(), cadence_steps_recalc, public.apply_contact_log(), public.step_due_at(), public.queue_items(), public.messaging_enabled() (+14 more)

### Community 89 - "contract.ts"
Cohesion: 0.23
Nodes (10): isoDate, PublicReferralPayload, publicReferralSchema, ACCEPTED_FILE_TYPES, ATTACHMENT_KINDS, MAX_FILE_BYTES, MAX_FILES, NEAREST_CLINIC (+2 more)

### Community 90 - "audit_log"
Cohesion: 0.40
Nodes (5): audit_log, audit_log_at, audit_log_entity, audit_log_no_change, audit_log_no_truncate

### Community 92 - "referrers"
Cohesion: 0.25
Nodes (8): practices, practices_updated_at, referrers, referrers_name, referrers_practice, referrers_primary_clinic, referrers_primary_orthodontist, practices_name_postcode_norm

### Community 96 - "ReferralFormPage.tsx"
Cohesion: 0.25
Nodes (6): @fontsource/montserrat@^5.3.0, @fontsource/quicksand@^5.3.0, @fontsource/montserrat, @fontsource/quicksand, router, ReferralFormPage()

### Community 99 - "Shared components"
Cohesion: 0.11
Nodes (18): 9.1 Breakpoints, 9.2 Drawer (slide-over panel), 9.3 Page structure, 9.4 Identity and safety, 9. Layout and navigation, Actions: `ui/button.tsx`, Brand: `brand/wordmark.tsx`, Drawer: `features/queue/ReferralDrawer.tsx` (+10 more)

### Community 100 - "notices.ts"
Cohesion: 0.15
Nodes (7): NoticeTemplate, ReferrerNotificationKind, DEFAULT_NOTICE_TEMPLATES, MISSING_INFO_OPTIONS, NOTICE_KIND_LABELS, NOTICE_TOKENS, NoticeToken

### Community 101 - "ReferrerPanel.tsx"
Cohesion: 0.11
Nodes (18): InlineEdit(), commit(), finish(), InlineEditOption, InlineEditProps, beginInlineEdit(), endInlineEdit(), KeyValue() (+10 more)

### Community 104 - "sections.tsx"
Cohesion: 0.17
Nodes (14): CheckFieldProps, ChoiceOption, describedBy(), FieldShell(), FieldShellProps, SelectField(), SelectFieldProps, TextareaField() (+6 more)

### Community 105 - "Shared components inventory"
Cohesion: 0.18
Nodes (11): Components and states, Shared components inventory, Actions (Button, IconButton), Brand (Wordmark, Monogram), Conventions, ReferralDrawer, Feedback (toasts), Forms (Field, Input, Select, Checkbox, RadioGroup) (+3 more)

### Community 106 - "normalise.ts"
Cohesion: 0.16
Nodes (22): cellText(), channelFor(), CLINIC_UTC_OFFSET, dayNoonIso(), dayStartIso(), EXCEL_EPOCH_UTC, isAffirmativeOnly(), looksLikeDate() (+14 more)

### Community 107 - "imports.ts"
Cohesion: 0.08
Nodes (21): MasterLoadCounts, StageImportRow, ChunkSchema, imports, loadMasterPart(), MasterChunkSchema, MasterFinishSchema, retry() (+13 more)

### Community 108 - "pg_temp.pubform"
Cohesion: 0.16
Nodes (7): api.referral_create_booked(), api.coax_location_confirm(), internal.coax_locations_upsert(), internal.coax_resolve_location(), pg_temp.pubform(), t_ids, t_pub

### Community 109 - "phase3f_master.test.sql"
Cohesion: 0.47
Nodes (4): pg_temp.mid(), pg_temp.mlast(), t_ids, t_mres

### Community 111 - "templates.ts"
Cohesion: 0.20
Nodes (11): SmsTemplate, CLINIC_TZ, DEFAULT_SMS_TEMPLATES, LEGACY_TOKENS, MergeValues, normaliseValues(), renderSmsBody(), renderTemplate() (+3 more)

### Community 113 - "phase3c_batch.test.sql"
Cohesion: 0.47
Nodes (3): pg_temp.mk(), pg_temp.tid(), t_ids

### Community 114 - "import_rows"
Cohesion: 0.29
Nodes (7): import_rows, import_rows_batch_sheet_row, import_rows_referral, import_rows_row_hash, import_rows_applied_hash, import_rows_batch_key, import_rows_batch_seq

### Community 116 - "phase3e_import.test.sql"
Cohesion: 0.38
Nodes (4): pg_temp.icall(), pg_temp.iid(), t_chunk, t_ids

### Community 119 - "Queries, paging and the 1,000 row limit"
Cohesion: 0.25
Nodes (9): List filter standard (view cards), Server paging, sorting and filtering, Summary cards, pill filters and tabs, Data display (DataTable, ViewCards, Pager), Summary and filters (KpiCard, PillFilter), NoticeRow, ReferrerRow, SmsRow (+1 more)

### Community 123 - "supabase/index.ts"
Cohesion: 0.11
Nodes (16): DashboardRepository, DataRepository, RegistrationDomain, UserQuery, dashboard, createSupabaseRepository(), listUsers(), setUserStatus() (+8 more)

### Community 124 - "sections.tsx"
Cohesion: 0.18
Nodes (15): CheckField(), ChoiceGroup(), FormState, todayIso(), UploadedFile, AttachmentKind, AppointmentSection(), ConsentSection() (+7 more)

### Community 131 - "main.tsx"
Cohesion: 0.15
Nodes (10): @fontsource/figtree@^5.3.0, react-dom@^18.3.1, sonner@^2.0.8, @tanstack/react-query@^5.108.4, @fontsource/figtree, react-dom, sonner, @tanstack/react-query (+2 more)

### Community 132 - "clinics"
Cohesion: 0.25
Nodes (8): clinic_aliases, clinic_aliases_clinic, clinic_aliases_lower_alias, clinic_roster, clinic_roster_clinic_day, clinic_roster_orthodontist, clinics, clinics_updated_at

## Ambiguous Edges - Review These
- `ReferralDrawer` → `Drawer slide-over panel`  [AMBIGUOUS]
  src/components/README.md · relation: conceptually_related_to
- `Light colour tokens` → `Brand commitments`  [AMBIGUOUS]
  DESIGN.md · relation: conceptually_related_to

## Knowledge Gaps
- **19 isolated node(s):** `Actions (Button, IconButton)`, `Brand (Wordmark, Monogram)`, `Conventions`, `Feedback (toasts)`, `Forms (Field, Input, Select, Checkbox, RadioGroup)` (+14 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 867 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **30 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `react` connect `Field` to `Button`, `main.tsx`, `InboxPage.tsx`, `ReferrerForm.tsx`, `TemplatesTab.tsx`, `AppShell.tsx`, `DashboardPage.tsx`, `CalendarDateField.tsx`, `package.json`, `Input`, `domain/index.ts`, `SendMessagesDialog.tsx`, `ReferralDetailView.tsx`, `DoNotContactPage`, `dependencies`, `TodayPage.tsx`, `cn`, `RolesTab.tsx`, `data/hooks.ts`, `NewReferralPage.tsx`, `ReferForm.tsx`, `ReferrerDetailPage.tsx`, `ReferralsWorkspace.tsx`, `ReferralFormPage.tsx`, `ReferrerPanel.tsx`, `sections.tsx`, `sections.tsx`?**
  _High betweenness centrality (0.050) - this node is a cross-community bridge._
- **What connects `Actions (Button, IconButton)`, `Brand (Wordmark, Monogram)`, `Conventions` to the rest of the system?**
  _19 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `public.referrals` be split into smaller, more focused modules?**
  _Cohesion score 0.05454545454545454 - nodes in this community are weakly interconnected._
- **Why does `cn()` connect `cn` to `Button`, `Shared components`, `Input`, `domain/index.ts`, `ReferrerPanel.tsx`, `InboxPage.tsx`, `ReferrerForm.tsx`, `Field`, `ReferrerDetailPage.tsx`, `ReferralDetailView.tsx`, `DoNotContactPage`, `utils.ts`, `SendMessagesDialog.tsx`, `AppShell.tsx`, `DashboardPage.tsx`, `TodayPage.tsx`, `ReferralsWorkspace.tsx`?**
  _High betweenness centrality (0.035) - this node is a cross-community bridge._
- **Should `Button` be split into smaller, more focused modules?**
  _Cohesion score 0.04934021801491681 - nodes in this community are weakly interconnected._

### Low-confidence Hints
_AMBIGUOUS edges — the extractor was unsure. Verify before acting on these._

- **What is the exact relationship between `ReferralDrawer` and `Drawer slide-over panel`?**
  _Edge tagged AMBIGUOUS (relation: conceptually_related_to) - confidence is low._
- **What is the exact relationship between `Light colour tokens` and `Brand commitments`?**
  _Edge tagged AMBIGUOUS (relation: conceptually_related_to) - confidence is low._