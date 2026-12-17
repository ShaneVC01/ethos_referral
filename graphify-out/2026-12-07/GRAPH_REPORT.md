# Graph Report - referral  (2026-12-07)

## Corpus Check
- 237 files · ~261,567 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 9 file(s) not represented in the graph (top: (none) 6, .example 1, .jsonc 1)

## Summary
- 2643 nodes · 7553 edges · 125 communities (109 shown, 16 thin omitted)
- Extraction: 99% EXTRACTED · 1% INFERRED · 0% AMBIGUOUS · INFERRED: 89 edges (avg confidence: 0.91)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `eda3e873`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- 0008_referrals_contacts.sql
- TodayPage.tsx
- 0001_schema.sql
- coax.ts
- InboxPage.tsx
- entities.ts
- ReferralsWorkspace.tsx
- Seed Anonymiser Script
- Package Dependencies
- 0011_texts.sql
- forms.tsx
- notifyError
- api.role_permissions_set
- useDemoNow
- Referrer Repository and Mock State
- icons.tsx
- form.ts
- Queue Model
- DashboardPage.tsx
- ReferrerForm.tsx
- domain/index.ts
- data/index.ts
- Lint Tooling
- api.app_bootstrap
- repository.ts
- Edge Functions (Cadence, Coax)
- check-role-grid.ts
- Settings Hooks and SMS Preview
- api.batch_run
- AppShell.tsx
- Build Seed Script
- tracker.ts
- TypeScript Config
- Design system: Ethos Referrals
- Deployment Checklist
- normalise.ts
- Product Brand and Safety
- ImportPage.tsx
- api.referrals_link_referrers
- Referral Repository
- 0006_lookups_staff_settings.sql
- overlays.tsx
- Colour tokens (palette v2)
- NewReferralPage.tsx
- mock/dashboard.ts
- Field
- auth.tsx
- api.sms_list
- public.referrers
- ReferForm.tsx
- referrers
- steps.tsx
- Vite and Build Plugins
- main
- domain/index.ts
- pg_temp.timed
- 0015_import.sql
- check-permissions.mjs
- ReferForm
- Seed Anonymisation Rules
- LookupsTab.tsx
- createMockRepository
- ReferrerDetailPage.tsx
- SMS Repository
- referrals.ts
- SmsComposerDialog.tsx
- Batch Actions and Permissions
- public/main.tsx
- NPM Scripts
- Seed Date and Hash Rules
- normaliseName
- Ethos Referrals design system
- ContactStepper.tsx
- isOpenStatus
- ImportReview.tsx
- api.queue_page
- Graphify Config
- Vite Env Types
- api.dashboard_metrics
- parse-client.ts
- sms_messages
- referrer-master.ts
- set_updated_at
- 0002_auth_and_permissions.sql
- supabase/index.ts
- UserRepository
- _helpers.sql
- db-test.mjs
- import/types.ts
- audit_log
- next_reference_number
- clinics
- phase1_access.test.sql
- data-table.tsx
- bridge.ts
- phase2d_checks.test.sql
- Shared components
- api.import_rollback_chunk
- 0007_referrers_practices_notices.sql
- steps.tsx
- helpers.ts
- public.referrals
- data/hooks.ts
- domain/dashboard.ts
- DashboardPage
- phase3f_master.test.sql
- api.notices_page
- seed.ts
- phase2b_referrers.test.sql
- ImportBatch
- import_rows
- public.apply_contact_log
- phase3e_import.test.sql
- pg_temp.ref_input
- pill-filter.tsx
- public.role_permissions
- PatientStep
- pg_temp.dcand
- sonner
- api.attachment_add
- LineChart

## God Nodes (most connected - your core abstractions)
1. `Button` - 104 edges
2. `cn()` - 78 edges
3. `react` - 78 edges
4. `createMockRepository()` - 67 edges
5. `ReferralDetailView()` - 67 edges
6. `notifyError()` - 62 edges
7. `ReferralsWorkspace()` - 57 edges
8. `TodayPage()` - 57 edges
9. `notifySuccess()` - 56 edges
10. `Field()` - 53 edges

## Surprising Connections (you probably didn't know these)
- `9.4 Identity and safety` --references--> `maskPhone()`  [INFERRED]
  DESIGN.md → src/domain/helpers.ts
- `10.2 Patterns: summary cards, pill filters and tabs` --references--> `ViewCards()`  [INFERRED]
  DESIGN.md → src/components/ui/view-cards.tsx
- `Queries, paging and the 1,000 row limit` --references--> `ReferralRow`  [INFERRED]
  supabase/README.md → src/data/repository.ts
- `10.4 Bulk actions (selection and the batch bar)` --references--> `BatchSelection`  [INFERRED]
  DESIGN.md → src/data/repository.ts
- `14. How to build a screen` --references--> `useAuth()`  [INFERRED]
  DESIGN.md → src/app/auth.tsx

## Import Cycles
- None detected.

## Hyperedges (group relationships)
- **Public form isolation from the staff app and data** — docs_deploy_public_form, design_public_form, supabase_readme_security_model, product_platform_web [INFERRED 0.85]
- **Capability map enforced in UI, mock repository and database** — product_data_maintenance_and_permissions, product_capability_matrix, supabase_readme_permissions, supabase_readme_security_model [INFERRED 0.95]
- **Server paging pattern across design, data layer and components** — design_server_paging, supabase_readme_queries_paging_and_the_1_000_row_limit, src_components_readme_data_display, design_build_screen_checklist [INFERRED 0.95]

## Communities (125 total, 16 thin omitted)

### Community 1 - "TodayPage.tsx"
Cohesion: 0.07
Nodes (40): Tooltip(), QueueCounts, QueueGroup, QueueSortField, useQueuePage(), shortDate(), ReasonKind, CLOSE_REASONS (+32 more)

### Community 2 - "0001_schema.sql"
Cohesion: 0.15
Nodes (27): attachments, attachments_referral, attachments_uploaded_by, import_batches, import_batches_created, import_batches_created_by, reference_counters, referrals (+19 more)

### Community 3 - "coax.ts"
Cohesion: 0.20
Nodes (7): COAX_DELIVERY_MS, COAX_LATENCY_MS, CoaxClient, CoaxFailureMode, CoaxSendInput, CoaxSendResult, mockCoax

### Community 4 - "InboxPage.tsx"
Cohesion: 0.08
Nodes (41): Monogram(), Wordmark(), Combobox(), choose(), onKeyDown(), ComboboxOption, ComboboxProps, controlClass (+33 more)

### Community 5 - "entities.ts"
Cohesion: 0.04
Nodes (62): audit, AuditListSchema, lookups, LookupsSchema, settings, SmsTemplateListSchema, smsTemplates, staff (+54 more)

### Community 6 - "ReferralsWorkspace.tsx"
Cohesion: 0.07
Nodes (42): 10.4 Bulk actions (selection and the batch bar), Editing: `ui/inline-edit.tsx`, `ui/batch-selection.tsx`, BatchBar(), BatchBarProps, PageSelectCheckbox(), RowSelectCheckbox(), SelectionApi, SelectionContext (+34 more)

### Community 7 - "Seed Anonymiser Script"
Cohesion: 0.05
Nodes (44): BIZ_ALL, bizKeys, BUSINESS_SUFFIXES, BUSINESS_WORDS, CLINIC_NAME_POOL, collisionStats, dobMap, dobSeen (+36 more)

### Community 8 - "Package Dependencies"
Cohesion: 0.05
Nodes (50): dependencies, clsx@^2.1.1, cmdk@^1.1.1, date-fns@^4.4.0, @fontsource/figtree@^5.3.0, @hookform/resolvers@^3.10.0, lucide-react@^1.80.0, @radix-ui/react-checkbox@^1.4.1 (+42 more)

### Community 9 - "0011_texts.sql"
Cohesion: 0.14
Nodes (9): api.sms_link_inbound(), api.sms_resend(), api.sms_resolve_review(), api.sms_send(), public.cadence_template_key(), public.messaging_enabled(), public.queue_cadence_sms(), public.render_sms_body() (+1 more)

### Community 10 - "forms.tsx"
Cohesion: 0.08
Nodes (36): DatePicker(), DatePickerProps, CheckboxProps, FieldContext, FieldContextValue, FieldProps, Input, InputProps (+28 more)

### Community 11 - "notifyError"
Cohesion: 0.09
Nodes (38): 10.1 State copy, 10. Components and states, 11. Interaction rules, 14. How to build a screen, notifyError(), notifySuccess(), showUndoToast(), isAuPostcode() (+30 more)

### Community 12 - "api.role_permissions_set"
Cohesion: 0.20
Nodes (5): api.role_permissions_set(), api.roles_matrix(), permissions_grant_admin, public.grant_permission_to_admin(), pg_temp.as_owner()

### Community 13 - "useDemoNow"
Cohesion: 0.30
Nodes (10): useDemoNow(), DashboardQuery, useDashboardMetrics(), dayFormatter, dayKey(), lastDayOfMonth(), pad(), presetRange() (+2 more)

### Community 14 - "Referrer Repository and Mock State"
Cohesion: 0.08
Nodes (13): DashboardSource, MockState, NewReferrerNotice, ReferrerRepository, SettingsRepository, AppSettings, ImportRow, Practice (+5 more)

### Community 15 - "icons.tsx"
Cohesion: 0.15
Nodes (20): 8. Status palette, BadgeProps, MetaBadge(), OutcomeBadge(), SmsStatusBadge(), StatusBadge(), toneClass, ButtonProps (+12 more)

### Community 16 - "form.ts"
Cohesion: 0.26
Nodes (12): validate(), isAuMobile(), parseAuDate(), ageFromTypedDob(), buildPayload(), Errors, isFutureIso(), Submitter (+4 more)

### Community 17 - "Queue Model"
Cohesion: 0.09
Nodes (38): buildQueue(), rowsFor(), latestOutboundTexts(), summaryFor(), nextAction(), CLINIC_TZ, actionFor(), BUCKET_GROUP_OF (+30 more)

### Community 18 - "DashboardPage.tsx"
Cohesion: 0.16
Nodes (24): BarList(), Heatmap(), bookedSub(), DashboardBody(), splitItems(), splitTable(), dateLong, deltaCount() (+16 more)

### Community 19 - "ReferrerForm.tsx"
Cohesion: 0.12
Nodes (19): useCreatePractice(), useCreateReferrer(), usePractice(), usePracticeSearch(), useReferrerTypes(), useUpdatePractice(), useUpdateReferrer(), PracticeInput (+11 more)

### Community 20 - "domain/index.ts"
Cohesion: 0.11
Nodes (31): useAuth(), ButtonSize, ButtonVariant, sizes, variants, Skeleton(), useCreateStaff(), useRolesMatrix() (+23 more)

### Community 21 - "data/index.ts"
Cohesion: 0.15
Nodes (8): dataAdapter, demoClock, Listener, MockClock, Listener, listeners, mockEvents, DataRepository

### Community 22 - "Lint Tooling"
Cohesion: 0.09
Nodes (25): devDependencies, eslint@^9.39.5, @eslint/js@^9.39.5, eslint-plugin-react-hooks@^5.2.0, eslint-plugin-react-refresh@^0.5.8, globals@^17.14.0, tailwindcss@^4.3.5, tsx@^4.23.15 (+17 more)

### Community 23 - "api.app_bootstrap"
Cohesion: 0.13
Nodes (7): api.app_bootstrap(), api.roles_list(), api.user_link_staff(), api.user_set_role(), api.user_set_status(), api.users_list(), api.notice_update()

### Community 24 - "repository.ts"
Cohesion: 0.05
Nodes (59): AuditChange, BATCH_LABELS, BATCH_OUTCOMES, DETAIL_LABELS, FLAG_NAMES, initialState(), io(), MOCK_LATENCY_MS (+51 more)

### Community 25 - "Edge Functions (Cadence, Coax)"
Cohesion: 0.12
Nodes (13): CoaxEvent, isoDate, MAGIC, Payload, publicReferralSchema, audit(), corsHeaders(), dedupeKey() (+5 more)

### Community 26 - "check-role-grid.ts"
Cohesion: 0.14
Nodes (10): catalogue, off, on, unchanged, PermissionInfo, sameSet(), togglePermission(), drop() (+2 more)

### Community 27 - "Settings Hooks and SMS Preview"
Cohesion: 0.17
Nodes (16): useSaveTemplate(), ALLOWED, countSms(), MERGE_FIELDS, renderPreview(), SmsCount, unknownFields(), Draft (+8 more)

### Community 28 - "api.batch_run"
Cohesion: 0.09
Nodes (7): api.batch_run(), api.referrals_export_csv(), public.batch_selection_ids(), public.batch_skip_reason(), public.referrals_csv(), public.write_audit_many(), api.batch_run()

### Community 29 - "AppShell.tsx"
Cohesion: 0.08
Nodes (37): AccountMenu(), AppShell(), BottomLink(), initialsOf(), isActive(), MoreGroup(), SideLink(), CommandPalette() (+29 more)

### Community 30 - "Build Seed Script"
Cohesion: 0.16
Nodes (16): Args, classify(), contactRecord(), DEFAULT_DIR, main(), pad(), parseArgs(), printReport() (+8 more)

### Community 31 - "tracker.ts"
Cohesion: 0.13
Nodes (23): ChangeStatusInput, StageImportRow, NewReferral, ReferralStatus, Filters, SplitName, StatusParse, assignKeys() (+15 more)

### Community 32 - "TypeScript Config"
Cohesion: 0.09
Nodes (21): compilerOptions, allowImportingTsExtensions, baseUrl, isolatedModules, jsx, lib, module, moduleResolution (+13 more)

### Community 33 - "Design system: Ethos Referrals"
Cohesion: 0.09
Nodes (22): 10.2 Patterns: summary cards, pill filters and tabs, 10.5 Inline editing (record fields), 12. Public referral form (`refer.html`), 13. Copy rules, 15. Files, 1. Direction, 2.1 Light (default), 2.2 Dark (+14 more)

### Community 34 - "Deployment Checklist"
Cohesion: 0.13
Nodes (21): 1. Staff app (`referrals.`), 2. Public referral form (`refer.`), 3. Supabase (once the adapter is live), 4. Checks before go live, Checks before go live, Deploying Ethos Referrals, Public referral form deployment (refer hostname), Rollback (+13 more)

### Community 35 - "normalise.ts"
Cohesion: 0.16
Nodes (22): cellText(), channelFor(), CLINIC_UTC_OFFSET, dayNoonIso(), dayStartIso(), EXCEL_EPOCH_UTC, headerKey(), isAffirmativeOnly() (+14 more)

### Community 36 - "Product Brand and Safety"
Cohesion: 0.13
Nodes (19): Icons (Lucide), Identity and safety, Public referral form (refer.html), Ethos Referrals product, Accessibility and Inclusion, Brand commitments, Capabilities in the prototype, Capabilities and Constraints (+11 more)

### Community 37 - "ImportPage.tsx"
Cohesion: 0.12
Nodes (29): RadioGroup(), useCommitImport(), useCommitMaster(), useImportBatches(), useInvalidateReferralWorld(), useLinkReferrers(), useRollbackImport(), useSetAgeGroupOverride() (+21 more)

### Community 38 - "api.referrals_link_referrers"
Cohesion: 0.07
Nodes (14): api.master_load_finish(), api.master_load_history(), api.master_load_practices(), api.master_load_referrers(), api.referrals_link_referrers(), practices_name_postcode_norm, public.referrer_text_key(), api.referrals_link_referrers() (+6 more)

### Community 39 - "Referral Repository"
Cohesion: 0.12
Nodes (6): ReferralRepository, Attachment, Referral, PatientDetailsPanelProps, SmsComposerDialogProps, SmsComposerProps

### Community 40 - "0006_lookups_staff_settings.sql"
Cohesion: 0.18
Nodes (12): api.audit_list(), api.lookups_get(), api.lookups_update(), api.settings_get(), api.settings_update(), api.sms_template_save(), api.sms_templates_list(), api.staff_create() (+4 more)

### Community 41 - "overlays.tsx"
Cohesion: 0.22
Nodes (12): hasInlineEdit(), DialogProps, escapeUnlessEditing(), PopoverProps, SheetProps, useUpdateNotification(), missingItemsText(), noticeTemplatesOf() (+4 more)

### Community 42 - "Colour tokens (palette v2)"
Cohesion: 0.29
Nodes (7): Dark colour tokens, Light colour tokens, Colour tokens (palette v2), Interaction rules, Status palette, Accessibility and inclusion, Status and identity (badges, PatientIdentity, StepTracker)

### Community 43 - "NewReferralPage.tsx"
Cohesion: 0.08
Nodes (39): useCreateBooked(), useCreateNotification(), AGE_GROUP_LABELS, ReferralSource, ACCEPTED_TYPES_LABEL_STAFF, ALLOWED_MIME, MAX_FILE_BYTES, MAX_STAGED_FILES (+31 more)

### Community 44 - "mock/dashboard.ts"
Cohesion: 0.14
Nodes (14): buckets(), computeDashboardMetrics(), bookedDay(), day(), inRange(), kpis(), dayNum(), keyOf() (+6 more)

### Community 45 - "Field"
Cohesion: 0.08
Nodes (43): react, react-router-dom, AuthCallbackPage(), AuthLayout(), AuthLoading(), ForgotPasswordPage(), submit(), RequireAuth() (+35 more)

### Community 46 - "auth.tsx"
Cohesion: 0.08
Nodes (34): @tanstack/react-query, AuthContext, AuthContextValue, AuthProvider(), AuthState, AuthStatus, Bootstrap, DemoAuthProvider() (+26 more)

### Community 47 - "api.sms_list"
Cohesion: 0.20
Nodes (3): api.attachment_remove(), public.referral_filter_args(), api.sms_list()

### Community 48 - "public.referrers"
Cohesion: 0.20
Nodes (7): api.referral_create_booked(), api.referral_possible_duplicates(), api.referral_update_details(), api.referrals_export_csv(), api.referrals_list(), api.referrals_summary(), public.referral_clean_input()

### Community 49 - "ReferForm.tsx"
Cohesion: 0.20
Nodes (12): loadDraft(), saveDraft(), EMPTY_FORM, FormState, STEP_LABELS, StepId, ACCEPTED_MIME, FIELD_IDS (+4 more)

### Community 50 - "referrers"
Cohesion: 0.14
Nodes (15): ortho_aliases, ortho_aliases_lower_alias, ortho_aliases_orthodontist, orthodontists, orthodontists_updated_at, referrer_history, referrer_history_clinic, referrer_history_orthodontist (+7 more)

### Community 51 - "steps.tsx"
Cohesion: 0.18
Nodes (16): CheckField(), CheckFieldProps, ChoiceOption, controlClass, describedBy(), FieldShell(), FieldShellProps, SelectField() (+8 more)

### Community 52 - "Vite and Build Plugins"
Cohesion: 0.18
Nodes (9): @tailwindcss/vite@^4.3.5, vite@^6.4.6, vite-plugin-pwa@^2.0.0, @vitejs/plugin-react@^4.7.0, @tailwindcss/vite, vite, vite-plugin-pwa, @vitejs/plugin-react (+1 more)

### Community 53 - "main"
Cohesion: 0.18
Nodes (14): assignBusiness(), assignNames(), buildLookups(), CLINIC_WORDS_OK(), codeFromName(), escapeRegExp(), loadLookupsSource(), main() (+6 more)

### Community 54 - "domain/index.ts"
Cohesion: 0.29
Nodes (7): firstScore(), IndexedReferrer, lastScore(), levenshtein(), MatchConfidence, parseReferrerText(), ReferrerIndexEntry

### Community 55 - "pg_temp.timed"
Cohesion: 0.13
Nodes (9): authorize(), registration_refusal(), public.batch_skip_reason(), pg_temp.tref(), t_ids, pg_temp.mk(), pg_temp.tid(), pg_temp.timed() (+1 more)

### Community 56 - "0015_import.sql"
Cohesion: 0.23
Nodes (10): api.import_batches_list(), api.import_rows_page(), api.import_stage_begin(), api.import_stage_finish(), api.import_stage_rows(), public.import_batch_json(), public.import_candidate_error(), public.import_match_referral() (+2 more)

### Community 57 - "check-permissions.mjs"
Cohesion: 0.15
Nodes (14): app, block(), db, grants(), grantsIn(), helpers, problems, quoted() (+6 more)

### Community 58 - "ReferForm"
Cohesion: 0.16
Nodes (11): clearDraft(), PublicButton(), firstInvalidStep(), stepsFor(), Confirmation(), focusField(), ReferForm(), continueForward() (+3 more)

### Community 59 - "Seed Anonymisation Rules"
Cohesion: 0.18
Nodes (19): addressRule(), applyRule(), contactRule(), dedupeRule(), edgeRule(), emailRule(), fakeBusiness(), fakeFirst() (+11 more)

### Community 60 - "LookupsTab.tsx"
Cohesion: 0.16
Nodes (11): queryKeys, data, useUpdateLookups(), aliasesToText(), buildDraft(), LookupsEditor(), save(), LookupsTab() (+3 more)

### Community 61 - "createMockRepository"
Cohesion: 0.10
Nodes (34): brisbaneDay(), createMockRepository(), applyBatchRow(), applyReferralQuery(), batchIds(), batchSkipReason(), toRow(), cleanPractice() (+26 more)

### Community 62 - "ReferrerDetailPage.tsx"
Cohesion: 0.11
Nodes (37): 10.3 Lists: server paging, sorting and filtering (default for every list screen), @tanstack/react-table, Data display: `ui/data-table.tsx`, `ui/timeline.tsx`, `ui/surfaces.tsx`, Badge(), PageHeader(), PageHeaderProps, PillFilter(), useNoticesPage() (+29 more)

### Community 63 - "SMS Repository"
Cohesion: 0.18
Nodes (7): QueueRow, SmsRepository, SmsMessage, SmsTemplate, TodayItem, ReferralDetailViewProps, ReferralDrawerProps

### Community 64 - "referrals.ts"
Cohesion: 0.09
Nodes (18): ReferralFilterQuery, AttachmentListSchema, BatchResultSchema, ContactListSchema, contacts, QueueCountsSchema, QueuePageSchema, QueueRowSchema (+10 more)

### Community 65 - "SmsComposerDialog.tsx"
Cohesion: 0.13
Nodes (22): useCreateReferral(), useSendSms(), coaxFor(), cadenceMergeValues(), DEFAULT_SMS_TEMPLATES, LEGACY_TOKENS, MergeValues, normaliseValues() (+14 more)

### Community 66 - "Batch Actions and Permissions"
Cohesion: 0.22
Nodes (10): Bulk actions, Inline editing, Batch actions (rules), Capability matrix (before and after), Capability matrix: before and after, Data maintenance and permissions, Patient detail edits, Editing and bulk actions (InlineEdit, batch selection) (+2 more)

### Community 67 - "public/main.tsx"
Cohesion: 0.22
Nodes (6): @fontsource/montserrat@^5.3.0, @fontsource/quicksand@^5.3.0, react-dom@^18.3.1, @fontsource/montserrat, @fontsource/quicksand, react-dom

### Community 68 - "NPM Scripts"
Cohesion: 0.20
Nodes (10): scripts, build, build:public, check:permissions, dev, lint, preview, seed (+2 more)

### Community 69 - "Seed Date and Hash Rules"
Cohesion: 0.22
Nodes (9): ageInYears(), assignEdges(), assignTails(), dobRule(), fileNameRule(), fnv1a(), generated(), rngFor() (+1 more)

### Community 70 - "normaliseName"
Cohesion: 0.29
Nodes (8): addBusiness(), addName(), addTail(), collect(), filterPools(), nameRule(), normaliseName(), ruleFor()

### Community 71 - "Ethos Referrals design system"
Cohesion: 0.09
Nodes (27): Ethos Referrals design system, How to build a screen checklist, Components and states, Copy rules, Drawer slide-over panel, Design system files, Layout and navigation, List filter standard (view cards) (+19 more)

### Community 72 - "ContactStepper.tsx"
Cohesion: 0.10
Nodes (19): ReportInput, ContactRepository, CLOSED_REASON_LABELS, Meta, OUTCOME_META, SMS_STATUS_META, SOURCE_META, SUBMISSION_LABELS (+11 more)

### Community 73 - "isOpenStatus"
Cohesion: 0.28
Nodes (17): addImportedContacts(), applyContactLog(), audit(), buildReferral(), cadence(), cadenceSms(), closeReferral(), enqueueSms() (+9 more)

### Community 74 - "ImportReview.tsx"
Cohesion: 0.15
Nodes (19): describeSort(), SortOption, ActiveFilterChip, FilterGroup, MobileListControls(), MobileListControlsProps, SortSheet(), SortSheetProps (+11 more)

### Community 75 - "api.queue_page"
Cohesion: 0.11
Nodes (4): api.queue_page(), public.queue_items(), pg_temp.qref(), t_ids

### Community 80 - "parse-client.ts"
Cohesion: 0.17
Nodes (17): MasterLoad, ReferrerHistory, scope, MasterSummary, ParseKind, ParseOutput, ParseProgress, WorkerOut (+9 more)

### Community 81 - "sms_messages"
Cohesion: 0.20
Nodes (10): contact_attempts, contact_attempts_referral, contact_attempts_sms, contact_attempts_staff_at, sms_messages, sms_messages_referral, sms_messages_reply, sms_messages_review (+2 more)

### Community 82 - "referrer-master.ts"
Cohesion: 0.23
Nodes (15): codeKey(), isBlankRow(), parsePhoneCell(), col(), edgeKey(), get(), intOf(), nameKey() (+7 more)

### Community 83 - "set_updated_at"
Cohesion: 0.15
Nodes (14): app_settings, app_settings_updated_at, cadence_steps, cadence_steps_template, cadence_steps_updated_at, notice_templates, notice_templates_updated_at, practices (+6 more)

### Community 84 - "0002_auth_and_permissions.sql"
Cohesion: 0.12
Nodes (18): current_staff_id(), guard_profile_change(), handle_new_user(), make_unique_initials(), on_auth_user_created, on_auth_user_email_changed, permissions, profiles (+10 more)

### Community 85 - "supabase/index.ts"
Cohesion: 0.06
Nodes (45): MasterLoadCounts, dashboard, ChunkSchema, imports, loadMasterPart(), MasterChunkSchema, MasterFinishSchema, matchNames() (+37 more)

### Community 86 - "UserRepository"
Cohesion: 0.18
Nodes (4): UserRepository, AppUser, RoleInfo, RolesMatrix

### Community 87 - "_helpers.sql"
Cohesion: 0.38
Nodes (4): pg_temp.check_true(), pg_temp.expect_error(), t_log, t_vars

### Community 88 - "db-test.mjs"
Cohesion: 0.25
Nodes (4): args, only, parts, trial

### Community 89 - "import/types.ts"
Cohesion: 0.11
Nodes (27): CLINIC_ALIASES, CLINICS, DEFAULT_LOOKUPS, ORTHO_ALIAS_LIST, ORTHO_ALIASES, ORTHODONTISTS, ROSTER, ROSTER_ROWS (+19 more)

### Community 90 - "audit_log"
Cohesion: 0.22
Nodes (6): audit_log, audit_log_at, audit_log_entity, audit_log_immutable(), audit_log_no_change, audit_log_no_truncate

### Community 92 - "clinics"
Cohesion: 0.25
Nodes (8): clinic_aliases, clinic_aliases_clinic, clinic_aliases_lower_alias, clinic_roster, clinic_roster_clinic_day, clinic_roster_orthodontist, clinics, clinics_updated_at

### Community 96 - "data-table.tsx"
Cohesion: 0.18
Nodes (15): columnLabel(), DataTable(), DataTableProps, Density, hasAccessor(), headerWidth(), isServerSorted(), Pager() (+7 more)

### Community 97 - "bridge.ts"
Cohesion: 0.22
Nodes (12): zod, appendToOutbox(), INTAKE_CHANNEL, isoDate, PublicReferralPayload, publicReferralSchema, PublicSubmissionEnvelope, MAX_FILE_BYTES (+4 more)

### Community 99 - "Shared components"
Cohesion: 0.17
Nodes (12): Actions: `ui/button.tsx`, Brand: `brand/wordmark.tsx`, Drawer: `features/queue/ReferralDrawer.tsx`, Feedback: `ui/toast.tsx`, Forms: `ui/forms.tsx`, Icons: `ui/icons.tsx`, Navigation and layout: `ui/tabs.tsx`, `ui/page-header.tsx`, `ui/split-view.tsx`, Overlays: `ui/overlays.tsx` (+4 more)

### Community 101 - "0007_referrers_practices_notices.sql"
Cohesion: 0.09
Nodes (16): api.practice_create(), api.practice_get(), api.practice_update(), api.practices_list(), api.practices_search(), api.referrer_create(), api.referrer_existing_ids(), api.referrer_get() (+8 more)

### Community 102 - "steps.tsx"
Cohesion: 0.21
Nodes (15): ChoiceGroup(), UploadedFile, ACCEPTED_FILE_TYPES, ATTACHMENT_KINDS, AttachmentKind, BRANCHES, MAX_FILES, NEAREST_CLINIC (+7 more)

### Community 104 - "helpers.ts"
Cohesion: 0.17
Nodes (22): UrgentBadge(), PatientIdentity(), PatientIdentityProps, useReferralMatches(), duplicatesOf(), referrerMatches(), AgeGroup, ageInYears() (+14 more)

### Community 105 - "public.referrals"
Cohesion: 0.21
Nodes (10): api.referral_get(), api.referral_set_age_group(), api.referral_set_urgent(), api.referrer_referrals(), public.apply_status_change(), public.insert_referral(), public.recalc_next_actions(), referrals_last_name_key (+2 more)

### Community 106 - "data/hooks.ts"
Cohesion: 0.07
Nodes (66): Checkbox(), Textarea, Dialog(), Kbd(), KeyValue(), Timeline(), useAddAttachment(), useAttachmentLink() (+58 more)

### Community 107 - "domain/dashboard.ts"
Cohesion: 0.18
Nodes (10): count, countRow, DashboardMetrics, DashboardMetricsSchema, DashboardSplit, dayRange, labelCount, PeriodKpis (+2 more)

### Community 108 - "DashboardPage"
Cohesion: 0.27
Nodes (8): MonthPicker(), MonthPickerProps, formatMonth(), monthOfRange(), monthRange(), DashboardPage(), pickMonth(), DashboardSkeleton()

### Community 109 - "phase3f_master.test.sql"
Cohesion: 0.47
Nodes (4): pg_temp.mid(), pg_temp.mlast(), t_ids, t_mres

### Community 110 - "api.notices_page"
Cohesion: 0.22
Nodes (4): api.notice_create(), api.notices_list(), api.notices_page(), public.create_notice()

### Community 111 - "seed.ts"
Cohesion: 0.15
Nodes (12): hydrateState(), repairToCallUs(), demoLoaders, loaded, loadReferrerHistory(), loadSeed(), realLoaders, CLOSED_STATUSES (+4 more)

### Community 114 - "import_rows"
Cohesion: 0.29
Nodes (7): import_rows, import_rows_batch_sheet_row, import_rows_referral, import_rows_row_hash, import_rows_applied_hash, import_rows_batch_key, import_rows_batch_seq

### Community 115 - "public.apply_contact_log"
Cohesion: 0.29
Nodes (3): api.contacts_list(), api.contacts_list_all(), public.apply_contact_log()

### Community 116 - "phase3e_import.test.sql"
Cohesion: 0.38
Nodes (4): pg_temp.icall(), pg_temp.iid(), t_chunk, t_ids

### Community 117 - "pg_temp.ref_input"
Cohesion: 0.33
Nodes (3): api.contact_log(), pg_temp.ref_input(), t_ids

### Community 118 - "pill-filter.tsx"
Cohesion: 0.29
Nodes (8): KPI_NUMBER_TONE, KpiCard(), KpiCardProps, SoftTone, ICON_TONE, PillFilterProps, ViewCardItem, ViewCards()

### Community 120 - "PatientStep"
Cohesion: 0.33
Nodes (4): maskDateInput(), maskPhoneInput(), PatientStep(), ReferrerStep()

### Community 121 - "pg_temp.dcand"
Cohesion: 0.47
Nodes (3): pg_temp.dcand(), t_dash, t_ids

### Community 122 - "sonner"
Cohesion: 0.40
Nodes (3): sonner@^2.0.8, sonner, registerAppServiceWorker()

### Community 124 - "LineChart"
Cohesion: 0.83
Nodes (4): LineChart(), pathFor(), x(), y()

## Ambiguous Edges - Review These
- `Brand commitments` → `Light colour tokens`  [AMBIGUOUS]
  DESIGN.md · relation: conceptually_related_to
- `Drawer slide-over panel` → `ReferralDrawer`  [AMBIGUOUS]
  src/components/README.md · relation: conceptually_related_to

## Knowledge Gaps
- **19 isolated node(s):** `Checks before go live`, `Rollback`, `Layout (migrations, seed, functions)`, `Capabilities in the prototype`, `Product purpose` (+14 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 757 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **16 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `react` connect `Field` to `TodayPage.tsx`, `InboxPage.tsx`, `ReferralsWorkspace.tsx`, `Package Dependencies`, `forms.tsx`, `icons.tsx`, `DashboardPage.tsx`, `ReferrerForm.tsx`, `domain/index.ts`, `data/index.ts`, `Settings Hooks and SMS Preview`, `AppShell.tsx`, `ImportPage.tsx`, `overlays.tsx`, `NewReferralPage.tsx`, `auth.tsx`, `ReferForm.tsx`, `steps.tsx`, `LookupsTab.tsx`, `ReferrerDetailPage.tsx`, `SmsComposerDialog.tsx`, `public/main.tsx`, `ImportReview.tsx`, `data-table.tsx`, `steps.tsx`, `data/hooks.ts`, `DashboardPage`?**
  _High betweenness centrality (0.048) - this node is a cross-community bridge._
- **What connects `Checks before go live`, `Rollback`, `Layout (migrations, seed, functions)` to the rest of the system?**
  _19 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `0008_referrals_contacts.sql` be split into smaller, more focused modules?**
  _Cohesion score 0.10526315789473684 - nodes in this community are weakly interconnected._
- **Why does `cn()` connect `InboxPage.tsx` to `data-table.tsx`, `TodayPage.tsx`, `Shared components`, `ImportPage.tsx`, `ReferralsWorkspace.tsx`, `helpers.ts`, `overlays.tsx`, `forms.tsx`, `data/hooks.ts`, `ImportReview.tsx`, `Field`, `ContactStepper.tsx`, `icons.tsx`, `domain/index.ts`, `pill-filter.tsx`, `AppShell.tsx`, `ReferrerDetailPage.tsx`?**
  _High betweenness centrality (0.024) - this node is a cross-community bridge._
- **Should `TodayPage.tsx` be split into smaller, more focused modules?**
  _Cohesion score 0.06938020351526364 - nodes in this community are weakly interconnected._

### Low-confidence Hints
_AMBIGUOUS edges — the extractor was unsure. Verify before acting on these._

- **What is the exact relationship between `Brand commitments` and `Light colour tokens`?**
  _Edge tagged AMBIGUOUS (relation: conceptually_related_to) - confidence is low._
- **What is the exact relationship between `Drawer slide-over panel` and `ReferralDrawer`?**
  _Edge tagged AMBIGUOUS (relation: conceptually_related_to) - confidence is low._