# Graph Report - referral  (2026-12-17)

## Corpus Check
- 294 files · ~306,696 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 8 file(s) not represented in the graph (top: (none) 6, .example 1, .jsonc 1)

## Summary
- 2731 nodes · 7761 edges · 128 communities (87 shown, 41 thin omitted)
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
- Button
- data/hooks.ts
- public.sms_messages
- display.ts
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
- LookupsTab.tsx
- Product Brand and Safety
- ImportPage.tsx
- public.app_settings
- ReferralRepository
- InboxPage.tsx
- pg_temp.ref_input
- ImportRepository
- ReferrerPicker.tsx
- ReferrerDetailPage.tsx
- ReferrerForm.tsx
- dependencies
- CadenceTab.tsx
- form.ts
- Ethos Referrals design system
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
- ReferralDrawer.tsx
- phase4c_queue_filters.test.sql
- SmsRepository
- 0012_batch.sql
- phase4d_inbox_read.test.sql
- Batch Actions and Permissions
- repository.ts
- NPM Scripts
- NewReferralPage.tsx
- sections.tsx
- phase4f_user_delete.test.sql
- react
- vite.config.ts
- main.tsx
- @hookform/resolvers
- SendMessagesDialog.tsx
- Vite Env Types
- @radix-ui/react-tabs
- sms_messages
- 0033_coax_trail.sql
- set_updated_at
- 0002_auth_and_permissions.sql
- helpers.ts
- react-dom
- sonner
- audit_log
- next_reference_number
- referrers
- parse-client.ts
- public.clinics
- phase2d_checks.test.sql
- Shared components
- domain/index.ts
- sections.tsx
- Shared components inventory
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
- @radix-ui/react-slot@^1.5.0
- phase4_preload_users.test.sql
- phase4i_language_urgent.test.sql
- pg_temp.dcand
- phase4g_owner.test.sql
- clinics

## God Nodes (most connected - your core abstractions)
1. `Button` - 109 edges
2. `cn()` - 93 edges
3. `react` - 84 edges
4. `notifyError()` - 71 edges
5. `ReferralDetailView()` - 67 edges
6. `notifySuccess()` - 65 edges
7. `Field()` - 62 edges
8. `TodayPage()` - 59 edges
9. `ReferralsWorkspace()` - 58 edges
10. `Input` - 54 edges

## Surprising Connections (you probably didn't know these)
- `10.2 Patterns: summary cards, pill filters and tabs` --references--> `ViewCards()`  [INFERRED]
  DESIGN.md → src/components/ui/view-cards.tsx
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

## Communities (128 total, 41 thin omitted)

### Community 0 - "public.referrals"
Cohesion: 0.05
Nodes (28): api.attachment_add(), api.attachments_list(), api.contact_log(), api.contacts_list(), api.contacts_list_all(), api.referral_create_booked(), api.referral_get(), api.referral_set_age_group() (+20 more)

### Community 1 - "cn"
Cohesion: 0.05
Nodes (68): Monogram(), Wordmark(), BadgeProps, ROW_TINT, statusRowClass(), TINTED_STATUSES, toneClass, UrgentBadge() (+60 more)

### Community 2 - "0001_schema.sql"
Cohesion: 0.13
Nodes (31): attachments, attachments_referral, attachments_uploaded_by, contact_attempts, contact_attempts_referral, contact_attempts_sms, contact_attempts_staff_at, import_batches (+23 more)

### Community 3 - "queue-model.ts"
Cohesion: 0.05
Nodes (61): graphify, Supabase CLI access, CLOSED_STATUSES, DEFAULT_CADENCE, isOpenStatus(), NextAction, nextAction(), stepDueAt() (+53 more)

### Community 4 - "Button"
Cohesion: 0.06
Nodes (65): Badge(), Button, Checkbox(), Textarea, Dialog(), EmptyState(), Timeline(), LIVE (+57 more)

### Community 5 - "data/hooks.ts"
Cohesion: 0.10
Nodes (23): clockListeners, clockNow, queryKeys, subscribeClock(), useCommitImport(), useCommitMaster(), useCreateBooked(), useCreateReferral() (+15 more)

### Community 7 - "public.sms_messages"
Cohesion: 0.07
Nodes (30): api.sms_link_inbound(), api.sms_resend(), api.sms_resolve_review(), api.sms_send(), public.queue_cadence_sms(), internal.public_referral_create(), internal.sms_delivery(), internal.sms_inbound() (+22 more)

### Community 8 - "display.ts"
Cohesion: 0.14
Nodes (13): AGE_GROUP_LABELS, Meta, SMS_STATUS_META, SOURCE_META, STATUS_META, SUBMISSION_LABELS, AgeGroup, ClosedReason (+5 more)

### Community 9 - "TemplatesTab.tsx"
Cohesion: 0.11
Nodes (23): useCreateTemplate(), useDeleteTemplate(), useSaveTemplate(), ALLOWED, FIELD_GROUPS, FieldGroup, MERGE_FIELDS, renderPreview() (+15 more)

### Community 10 - "referrals.ts"
Cohesion: 0.09
Nodes (18): ContactRepository, ReferralQuery, AttachmentListSchema, BatchResultSchema, ContactListSchema, DeletedSchema, filters(), queueArgs() (+10 more)

### Community 11 - "auth.tsx"
Cohesion: 0.09
Nodes (33): @supabase/supabase-js, @tanstack/react-query, AuthContext, AuthContextValue, AuthProvider(), AuthState, AuthStatus, Bootstrap (+25 more)

### Community 12 - "anon"
Cohesion: 0.06
Nodes (46): audit_log_immutable(), api.user_link_staff(), api.audit_list(), api.sms_template_save(), api.sms_templates_list(), api.staff_list(), api.staff_update(), api.notice_update() (+38 more)

### Community 13 - "supabase/index.ts"
Cohesion: 0.08
Nodes (11): AuditRepository, PAGE_SIZE, SettingsRepository, StaffRepository, AuditListSchema, CoaxLocationPageSchema, CoaxLocationRowSchema, lookups (+3 more)

### Community 16 - "import/types.ts"
Cohesion: 0.16
Nodes (17): Clinic, ClinicAlias, NewReferral, OrthoAlias, Orthodontist, Staff, ContactChannel, ContactOutcome (+9 more)

### Community 17 - "0007_referrers_practices_notices.sql"
Cohesion: 0.07
Nodes (16): api.notice_create(), api.notices_list(), api.practice_create(), api.practice_get(), api.practice_update(), api.practices_list(), api.practices_search(), api.referrer_create() (+8 more)

### Community 18 - "DashboardPage.tsx"
Cohesion: 0.09
Nodes (30): count, DashboardOverview, DashboardOverviewSchema, split, arcPath(), BarItem, BarList(), ChartPanel() (+22 more)

### Community 19 - "TodayPage.tsx"
Cohesion: 0.06
Nodes (59): 10.4 Bulk actions (selection and the batch bar), Editing: `ui/inline-edit.tsx`, `ui/batch-selection.tsx`, BatchBar(), BatchBarProps, PageSelectCheckbox(), RowSelectCheckbox(), SelectionApi, SelectionContext (+51 more)

### Community 20 - "api.referrals_link_referrers"
Cohesion: 0.16
Nodes (4): api.master_load_finish(), api.referrals_link_referrers(), api.referrals_link_referrers(), api.referrals_link_referrers()

### Community 21 - "referrer-master.ts"
Cohesion: 0.24
Nodes (14): codeKey(), hashString(), col(), edgeKey(), get(), intOf(), nameKey(), parseReferrerMaster() (+6 more)

### Community 22 - "Lint Tooling"
Cohesion: 0.09
Nodes (25): devDependencies, eslint@^9.39.5, @eslint/js@^9.39.5, eslint-plugin-react-hooks@^5.2.0, eslint-plugin-react-refresh@^0.5.8, globals@^17.14.0, tailwindcss@^4.3.5, tsx@^4.23.15 (+17 more)

### Community 23 - "button.tsx"
Cohesion: 0.08
Nodes (38): cmdk, AccountMenu(), AppShell(), BottomLink(), initialsOf(), isActive(), MoreGroup(), SideLink() (+30 more)

### Community 24 - "RolesTab.tsx"
Cohesion: 0.13
Nodes (14): catalogue, off, on, unchanged, useRolesMatrix(), useSetRolePermissions(), PermissionInfo, sameSet() (+6 more)

### Community 25 - "coax.ts"
Cohesion: 0.06
Nodes (51): Enquiry, Target, CoaxEvent, isoDate, MAGIC, Payload, publicReferralSchema, constantTimeEquals() (+43 more)

### Community 26 - "package.json"
Cohesion: 0.12
Nodes (16): clsx@^2.1.1, @fontsource/montserrat@^5.3.0, lucide-react@^1.80.0, @radix-ui/react-checkbox@^1.4.1, @radix-ui/react-dialog@^1.3.1, react-hook-form@^7.92.0, name, private (+8 more)

### Community 27 - "ReferrerPanel.tsx"
Cohesion: 0.11
Nodes (25): KeyValue(), usePractice(), useUpdateReferralDetails(), formatAuMobile(), AGENT, canDo(), canDoAny(), Capability (+17 more)

### Community 28 - "_helpers.sql"
Cohesion: 0.32
Nodes (5): pg_temp.as_owner(), pg_temp.check_true(), pg_temp.expect_error(), t_log, t_vars

### Community 29 - "public.app_settings"
Cohesion: 0.05
Nodes (47): authorize(), handle_new_user(), on_auth_user_created, write_audit(), api.app_bootstrap(), api.roles_list(), api.user_set_role(), api.user_set_status() (+39 more)

### Community 30 - "Supabase: Ethos Referrals"
Cohesion: 0.18
Nodes (14): Copy rules, Supabase deployment step, Constraints (cadence, duplicates, copy), NoticeRow, ReferrerRow, SmsRow, Apply order, Dedupe (+6 more)

### Community 31 - "SmsComposerDialog.tsx"
Cohesion: 0.18
Nodes (11): Select, useSendNow(), CoaxRenderContext, coaxVariants(), defaultCoaxKey(), renderCoaxBody(), SendResultPanel(), SmsComposer() (+3 more)

### Community 32 - "TypeScript Config"
Cohesion: 0.09
Nodes (21): compilerOptions, allowImportingTsExtensions, baseUrl, isolatedModules, jsx, lib, module, moduleResolution (+13 more)

### Community 33 - "Design system: Ethos Referrals"
Cohesion: 0.10
Nodes (20): 10.2 Patterns: summary cards, pill filters and tabs, 10.5 Inline editing (record fields), 11. Interaction rules, 12. Public referral form (`refer.html`), 13. Copy rules, 14. How to build a screen, 15. Files, 1. Direction (+12 more)

### Community 34 - "notifyError"
Cohesion: 0.09
Nodes (41): 10.1 State copy, 10. Components and states, notifyError(), notifySuccess(), showUndoToast(), useAddRegistrationDomain(), useBatchReferrals(), useRegistrationDomains() (+33 more)

### Community 35 - "LookupsTab.tsx"
Cohesion: 0.11
Nodes (22): useCoaxLocations(), useConfirmCoaxLocation(), CoaxLocation, Lookups, useUpdateLookups(), ClinicDialog(), CoaxCell(), CoaxCellProps (+14 more)

### Community 36 - "Product Brand and Safety"
Cohesion: 0.13
Nodes (18): Icons (Lucide), Identity and safety, Ethos Referrals product, Accessibility and Inclusion, Capabilities in the prototype, Capabilities and Constraints, Evidence on hand, Evidence on Hand (+10 more)

### Community 37 - "ImportPage.tsx"
Cohesion: 0.07
Nodes (33): RadioGroup(), useImportRows(), useLinkReferrers(), useStageImport(), ImportRowSortField, ListImportRowsQuery, MasterLoadProgress, MasterLoadResult (+25 more)

### Community 38 - "public.app_settings"
Cohesion: 0.11
Nodes (19): api.settings_get(), api.settings_update(), api.staff_create(), audit_log_entity_id, cadence_steps_recalc, public.step_due_at(), public.queue_items(), public.cadence_template_key() (+11 more)

### Community 40 - "InboxPage.tsx"
Cohesion: 0.06
Nodes (50): columnLabel(), DataTable(), DataTableProps, Density, hasAccessor(), headerWidth(), isServerSorted(), Pager() (+42 more)

### Community 41 - "pg_temp.ref_input"
Cohesion: 0.06
Nodes (19): api.queue_page(), api.referral_set_language(), internal.public_referral_create(), public.insert_referral(), public.referral_clean_input(), api.contact_log(), public.apply_contact_log(), public.queue_items() (+11 more)

### Community 43 - "ReferrerPicker.tsx"
Cohesion: 0.36
Nodes (9): Combobox(), choose(), onKeyDown(), usePracticeMap(), useReferrer(), useReferrerSearch(), clinicName(), ReferrerPicker() (+1 more)

### Community 44 - "ReferrerDetailPage.tsx"
Cohesion: 0.11
Nodes (22): PatientIdentityProps, useReferrerHistoryPage(), useReferrerHistoryStats(), useReferrers(), ReferrerSortField, ReferrerDetailPage(), PracticeName(), ReferrerCard() (+14 more)

### Community 45 - "ReferrerForm.tsx"
Cohesion: 0.09
Nodes (19): useCreatePractice(), useCreateReferrer(), usePracticeSearch(), useReferrerTypes(), useUpdatePractice(), useUpdateReferrer(), PracticeInput, ReferrerInput (+11 more)

### Community 46 - "dependencies"
Cohesion: 0.08
Nodes (26): dependencies, cmdk@^1.1.1, date-fns@^4.4.0, @fontsource/figtree@^5.3.0, @fontsource/quicksand@^5.3.0, @radix-ui/react-popover@^1.3.1, @radix-ui/react-radio-group@^1.5.1, @radix-ui/react-select@^2.4.1 (+18 more)

### Community 47 - "CadenceTab.tsx"
Cohesion: 0.15
Nodes (23): SaveBar(), SaveBarProps, Skeleton(), useSettings(), useSmsTemplates(), useUpdateSettings(), noticeTemplatesOf(), Permission (+15 more)

### Community 48 - "form.ts"
Cohesion: 0.18
Nodes (16): isoDate, publicReferralSchema, Errors, Submitter, UploadedFile, digitsOf(), EMAIL_PATTERN, NAME_PATTERN (+8 more)

### Community 49 - "Ethos Referrals design system"
Cohesion: 0.12
Nodes (18): Ethos Referrals design system, How to build a screen checklist, Dark colour tokens, Light colour tokens, Colour tokens (palette v2), Drawer slide-over panel, Design system files, Interaction rules (+10 more)

### Community 50 - "referrer_history"
Cohesion: 0.20
Nodes (10): ortho_aliases, ortho_aliases_lower_alias, ortho_aliases_orthodontist, orthodontists, orthodontists_updated_at, referrer_history, referrer_history_clinic, referrer_history_orthodontist (+2 more)

### Community 51 - "ReferralsWorkspace.tsx"
Cohesion: 0.05
Nodes (50): 10.3 Lists: server paging, sorting and filtering (default for every list screen), 8. Status palette, @tanstack/react-table, Data display: `ui/data-table.tsx`, `ui/timeline.tsx`, `ui/surfaces.tsx`, MetaBadge(), OutcomeBadge(), SmsStatusBadge(), StatusBadge() (+42 more)

### Community 52 - "supabase/index.ts"
Cohesion: 0.11
Nodes (15): DashboardRepository, RegistrationDomain, UserQuery, dashboard, createSupabaseRepository(), listUsers(), setUserStatus(), smsList() (+7 more)

### Community 54 - "src/import/index.ts"
Cohesion: 0.19
Nodes (14): matchNames(), normaliseName(), possibleDuplicates(), nameKey(), firstScore(), IndexedReferrer, lastScore(), levenshtein() (+6 more)

### Community 55 - "phase3k_clinics_orthodontists_master.test.sql"
Cohesion: 0.40
Nodes (3): pg_temp.prac(), t_dated, t_short

### Community 56 - "Supabase: Ethos Referrals"
Cohesion: 0.18
Nodes (13): Public referral form (refer.html), 1. Staff app (`referrals.`), 2. Public referral form (`refer.`), 3. Supabase (once the adapter is live), 4. Checks before go live, Checks before go live, Deploying Ethos Referrals, Public referral form deployment (refer hostname) (+5 more)

### Community 57 - "check-permissions.mjs"
Cohesion: 0.09
Nodes (18): app, block(), db, grants(), grantsIn(), helpers, problems, quoted() (+10 more)

### Community 59 - "enums.ts"
Cohesion: 0.03
Nodes (71): AppSettings, AppSettingsSchema, AppUser, AppUserSchema, AppUserStatus, AppUserStatusSchema, Attachment, AttachmentSchema (+63 more)

### Community 60 - "CalendarDateField.tsx"
Cohesion: 0.16
Nodes (15): date-fns, DatePicker(), validate(), DatePickerProps, formatAuDate(), parseAuDate(), CalendarDateField(), CalendarDateFieldProps (+7 more)

### Community 61 - "ReferralDrawer.tsx"
Cohesion: 0.38
Nodes (6): useReferral(), NoticeDialogHost(), TodayItem, ReferralDetailViewProps, ReferralDrawer(), ReferralDrawerProps

### Community 66 - "Batch Actions and Permissions"
Cohesion: 0.22
Nodes (10): Bulk actions, Inline editing, Batch actions (rules), Capability matrix (before and after), Capability matrix: before and after, Data maintenance and permissions, Patient detail edits, Editing and bulk actions (InlineEdit, batch selection) (+2 more)

### Community 67 - "repository.ts"
Cohesion: 0.06
Nodes (20): BatchOutcome, BatchSample, CoaxLocationPage, DashboardQuery, DueRow, ImportContactDraft, NoticeQuery, Page (+12 more)

### Community 68 - "NPM Scripts"
Cohesion: 0.29
Nodes (7): scripts, build, check:permissions, dev, lint, preview, typecheck

### Community 69 - "NewReferralPage.tsx"
Cohesion: 0.06
Nodes (34): useAddAttachment(), useCreateNotification(), useStaff(), ACCEPTED_TYPES_LABEL_STAFF, ALLOWED_MIME, MAX_FILE_BYTES, MAX_STAGED_FILES, BookingState (+26 more)

### Community 70 - "sections.tsx"
Cohesion: 0.10
Nodes (22): Choice, Choices, EMPTY, useChoices(), PublicReferralPayload, PublicButton(), EMPTY_FORM, FormState (+14 more)

### Community 72 - "react"
Cohesion: 0.20
Nodes (25): react, react-router-dom, useAuth(), AuthCallbackPage(), AuthLayout(), AuthLoading(), ForgotPasswordPage(), RequireAuth() (+17 more)

### Community 73 - "vite.config.ts"
Cohesion: 0.20
Nodes (8): @tailwindcss/vite@^4.3.5, vite@^6.4.6, vite-plugin-pwa@^2.0.0, @vitejs/plugin-react@^4.7.0, @tailwindcss/vite, vite, vite-plugin-pwa, @vitejs/plugin-react

### Community 74 - "main.tsx"
Cohesion: 0.25
Nodes (3): registerAppServiceWorker(), router, queryClient

### Community 76 - "SendMessagesDialog.tsx"
Cohesion: 0.10
Nodes (21): useDuePlan(), DuePlan, SendNowRequest, SendNowResult, SmsQuery, DuePlanSchema, RawPage, sendNow() (+13 more)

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

### Community 85 - "helpers.ts"
Cohesion: 0.18
Nodes (16): PatientIdentity(), useReferralMatches(), ageInYears(), clinicDayOf(), dedupeKey(), deriveAgeGroup(), digitsOnly(), formatDue() (+8 more)

### Community 90 - "audit_log"
Cohesion: 0.40
Nodes (5): audit_log, audit_log_at, audit_log_entity, audit_log_no_change, audit_log_no_truncate

### Community 92 - "referrers"
Cohesion: 0.25
Nodes (8): practices, practices_updated_at, referrers, referrers_name, referrers_practice, referrers_primary_clinic, referrers_primary_orthodontist, practices_name_postcode_norm

### Community 96 - "parse-client.ts"
Cohesion: 0.18
Nodes (18): MasterLoad, Practice, Referrer, ReferrerHistory, ReferrerNotification, scope, MasterSummary, ParseOutput (+10 more)

### Community 97 - "public.clinics"
Cohesion: 0.08
Nodes (48): api.lookups_get(), api.lookups_update(), api.notices_page(), api.referrer_history_page(), api.referrer_history_stats(), api.referrers_list(), public.referrer_validate(), api.referral_possible_duplicates() (+40 more)

### Community 99 - "Shared components"
Cohesion: 0.11
Nodes (18): 9.1 Breakpoints, 9.2 Drawer (slide-over panel), 9.3 Page structure, 9.4 Identity and safety, 9. Layout and navigation, Actions: `ui/button.tsx`, Brand: `brand/wordmark.tsx`, Drawer: `features/queue/ReferralDrawer.tsx` (+10 more)

### Community 100 - "domain/index.ts"
Cohesion: 0.25
Nodes (7): NoticeTemplate, ReferrerNotificationKind, DEFAULT_NOTICE_TEMPLATES, MISSING_INFO_OPTIONS, NOTICE_KIND_LABELS, NOTICE_TOKENS, NoticeToken

### Community 104 - "sections.tsx"
Cohesion: 0.10
Nodes (28): CheckField(), CheckFieldProps, ChoiceGroup(), ChoiceOption, describedBy(), FieldShell(), FieldShellProps, SelectField() (+20 more)

### Community 105 - "Shared components inventory"
Cohesion: 0.14
Nodes (15): Components and states, List filter standard (view cards), Summary cards, pill filters and tabs, Shared components inventory, Actions (Button, IconButton), Brand (Wordmark, Monogram), Conventions, Data display (DataTable, ViewCards, Pager) (+7 more)

### Community 106 - "normalise.ts"
Cohesion: 0.10
Nodes (39): cellText(), channelFor(), CLINIC_UTC_OFFSET, dayNoonIso(), dayStartIso(), EXCEL_EPOCH_UTC, headerKey(), isAffirmativeOnly() (+31 more)

### Community 107 - "imports.ts"
Cohesion: 0.07
Nodes (23): zod@^3.25.76, zod, MasterLoadCounts, StageImportRow, ChunkSchema, imports, loadMasterPart(), MasterChunkSchema (+15 more)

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
Cohesion: 0.12
Nodes (7): public.referral_filter_args(), public.referral_filter_args(), public.referral_filter_args(), api.referrals_summary(), public.referral_filter_args(), public.referral_where(), api.referrals_summary()

### Community 116 - "phase3e_import.test.sql"
Cohesion: 0.38
Nodes (4): pg_temp.icall(), pg_temp.iid(), t_chunk, t_ids

### Community 120 - "UsersTab.tsx"
Cohesion: 0.17
Nodes (13): ROLE_LABELS, useCreateUser(), useDeleteUser(), useRefreshPeople(), useRoles(), useSetUserRole(), useSetUserStatus(), useUpdateUser() (+5 more)

### Community 125 - "pg_temp.dcand"
Cohesion: 0.83
Nodes (3): pg_temp.dcand(), t_dash, t_ids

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
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 859 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **41 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `react` connect `react` to `cn`, `queue-model.ts`, `Button`, `data/hooks.ts`, `TemplatesTab.tsx`, `auth.tsx`, `DashboardPage.tsx`, `TodayPage.tsx`, `button.tsx`, `RolesTab.tsx`, `package.json`, `ReferrerPanel.tsx`, `SmsComposerDialog.tsx`, `notifyError`, `LookupsTab.tsx`, `ImportPage.tsx`, `InboxPage.tsx`, `ReferrerPicker.tsx`, `ReferrerDetailPage.tsx`, `ReferrerForm.tsx`, `dependencies`, `CadenceTab.tsx`, `ReferralsWorkspace.tsx`, `CalendarDateField.tsx`, `ReferralDrawer.tsx`, `NewReferralPage.tsx`, `sections.tsx`, `main.tsx`, `SendMessagesDialog.tsx`, `sections.tsx`, `UsersTab.tsx`?**
  _High betweenness centrality (0.045) - this node is a cross-community bridge._
- **What connects `Motion`, `Page structure`, `Shape, borders and elevation` to the rest of the system?**
  _19 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `public.referrals` be split into smaller, more focused modules?**
  _Cohesion score 0.05021173623714459 - nodes in this community are weakly interconnected._
- **Why does `cn()` connect `cn` to `Shared components`, `Button`, `ImportPage.tsx`, `queue-model.ts`, `InboxPage.tsx`, `react`, `ReferrerPicker.tsx`, `ReferrerDetailPage.tsx`, `SendMessagesDialog.tsx`, `CadenceTab.tsx`, `DashboardPage.tsx`, `TodayPage.tsx`, `ReferralsWorkspace.tsx`, `helpers.ts`, `button.tsx`, `ReferrerPanel.tsx`, `SmsComposerDialog.tsx`?**
  _High betweenness centrality (0.033) - this node is a cross-community bridge._
- **Should `cn` be split into smaller, more focused modules?**
  _Cohesion score 0.046153846153846156 - nodes in this community are weakly interconnected._

### Low-confidence Hints
_AMBIGUOUS edges — the extractor was unsure. Verify before acting on these._

- **What is the exact relationship between `Drawer slide-over panel` and `ReferralDrawer`?**
  _Edge tagged AMBIGUOUS (relation: conceptually_related_to) - confidence is low._
- **What is the exact relationship between `Brand commitments` and `Light colour tokens`?**
  _Edge tagged AMBIGUOUS (relation: conceptually_related_to) - confidence is low._