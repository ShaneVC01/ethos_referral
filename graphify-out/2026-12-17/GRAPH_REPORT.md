# Graph Report - referral  (2026-12-17)

## Corpus Check
- 294 files · ~307,964 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 8 file(s) not represented in the graph (top: (none) 6, .example 1, .jsonc 1)

## Summary
- 2604 nodes · 7916 edges · 130 communities (93 shown, 37 thin omitted)
- Extraction: 99% EXTRACTED · 1% INFERRED · 0% AMBIGUOUS · INFERRED: 86 edges (avg confidence: 0.91)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `569e7b70`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- public.referrals
- cadence.ts
- 0001_schema.sql
- queue-model.ts
- r
- cn
- public.sms_messages
- display.ts
- TemplatesTab.tsx
- referrals.ts
- CadenceTab.tsx
- anon
- reference.ts
- ReferrerRepository
- UserRepository
- referrer-master.ts
- 0007_referrers_practices_notices.sql
- DashboardPage.tsx
- supabase/index.ts
- api.referrals_link_referrers
- Button
- Lint Tooling
- AppShell.tsx
- RolesTab.tsx
- coax.ts
- tracker.ts
- digitsOnly
- _helpers.sql
- public.app_settings
- package.json
- permissions.ts
- TypeScript Config
- Design system: Ethos Referrals
- notifyError
- Field
- Product Brand and Safety
- ImportPage.tsx
- api.dashboard_metrics
- Referral
- ReferralDetailView.tsx
- phase3c_batch.test.sql
- ImportRepository
- getSupabase
- ReferrerDetailPage.tsx
- import/types.ts
- dependencies
- inline-edit.tsx
- form.ts
- Ethos Referrals design system
- referrer_history
- ReferralsWorkspace.tsx
- auth.tsx
- pg_temp.ccand
- src/import/index.ts
- phase3k_clinics_orthodontists_master.test.sql
- Supabase: Ethos Referrals
- check-permissions.mjs
- phase4b_timeline.test.sql
- enums.ts
- ReferralRow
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
- buildTodayQueue
- phase4j_work_queue_rules.test.sql
- SmsComposerDialog.tsx
- Vite Env Types
- @hookform/resolvers
- sms_messages
- 0033_coax_trail.sql
- set_updated_at
- 0002_auth_and_permissions.sql
- supabase/dashboard.ts
- CadenceSettings
- CLAUDE.md
- audit_log
- next_reference_number
- referrers
- xlsx
- public.clinics
- phase2d_checks.test.sql
- Shared components
- NoticeEmailDialog.tsx
- @radix-ui/react-tabs
- sections.tsx
- Shared components inventory
- normalise.ts
- supabase/index.ts
- @radix-ui/react-tooltip
- phase3f_master.test.sql
- recharts@^3.11.1
- phase2b_referrers.test.sql
- sonner
- import_rows
- v_statuses
- phase3e_import.test.sql
- phase4e_multi_select.test.sql
- phase3o_coax.test.sql
- data/hooks.ts
- @supabase/supabase-js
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
7. `ReferralsWorkspace()` - 63 edges
8. `Field()` - 62 edges
9. `TodayPage()` - 61 edges
10. `Input` - 54 edges

## Surprising Connections (you probably didn't know these)
- `Supabase CLI access` --references--> `Referral`  [INFERRED]
  CLAUDE.md → src/domain/entities.ts
- `9.4 Identity and safety` --references--> `maskPhone()`  [INFERRED]
  DESIGN.md → src/domain/helpers.ts
- `Queries, paging and the 1,000 row limit` --references--> `NoticeRow`  [INFERRED]
  supabase/README.md → src/data/repository.ts
- `Queries, paging and the 1,000 row limit` --references--> `SmsRow`  [INFERRED]
  supabase/README.md → src/data/repository.ts
- `10.2 Patterns: summary cards, pill filters and tabs` --references--> `ViewCards()`  [INFERRED]
  DESIGN.md → src/components/ui/view-cards.tsx

## Import Cycles
- None detected.

## Hyperedges (group relationships)
- **Public form isolation from the staff app and data** — docs_deploy_public_form, design_public_form, supabase_readme_security_model, product_platform_web [INFERRED 0.85]
- **Capability map enforced in UI, mock repository and database** — product_data_maintenance_and_permissions, product_capability_matrix, supabase_readme_permissions, supabase_readme_security_model [INFERRED 0.95]
- **Server paging pattern across design, data layer and components** — design_server_paging, supabase_readme_queries_paging_and_the_1_000_row_limit, src_components_readme_data_display, design_build_screen_checklist [INFERRED 0.95]

## Communities (130 total, 37 thin omitted)

### Community 0 - "public.referrals"
Cohesion: 0.05
Nodes (31): api.practice_create(), api.practice_get(), api.practice_update(), api.referrer_create(), api.referrer_get(), api.referrer_update(), api.attachment_add(), api.attachment_remove() (+23 more)

### Community 1 - "cadence.ts"
Cohesion: 0.27
Nodes (9): CLOSED_STATUSES, DEFAULT_CADENCE, isOpenStatus(), nextAction(), stepDueAt(), TRACKER_STAGE_LABELS, trackerStageIndex(), OPEN_STATUSES (+1 more)

### Community 2 - "0001_schema.sql"
Cohesion: 0.13
Nodes (31): attachments, attachments_referral, attachments_uploaded_by, contact_attempts, contact_attempts_referral, contact_attempts_sms, contact_attempts_staff_at, import_batches (+23 more)

### Community 3 - "queue-model.ts"
Cohesion: 0.09
Nodes (18): formatAuDate(), BUCKET_GROUP_OF, BUCKET_META, BUCKET_ORDER, BucketGroup, BucketKey, CALL_ACTION, CALL_BUCKET (+10 more)

### Community 4 - "r"
Cohesion: 0.06
Nodes (35): api.settings_get(), api.settings_update(), api.staff_create(), api.contacts_list(), api.contacts_list_all(), cadence_steps_recalc, public.apply_contact_log(), public.step_due_at() (+27 more)

### Community 5 - "cn"
Cohesion: 0.04
Nodes (78): react, EVENTS, Monogram(), Wordmark(), BadgeProps, ButtonProps, ButtonSize, ButtonVariant (+70 more)

### Community 7 - "public.sms_messages"
Cohesion: 0.07
Nodes (33): api.sms_link_inbound(), api.sms_resend(), api.sms_resolve_review(), api.sms_send(), public.queue_cadence_sms(), internal.public_referral_create(), internal.sms_delivery(), internal.sms_inbound() (+25 more)

### Community 8 - "display.ts"
Cohesion: 0.25
Nodes (7): AGE_GROUP_LABELS, CLOSED_REASON_LABELS, Meta, SMS_STATUS_META, SUBMISSION_LABELS, ClosedReason, SubmissionType

### Community 9 - "TemplatesTab.tsx"
Cohesion: 0.11
Nodes (25): queryKeys, useCreateTemplate(), useDeleteTemplate(), useSaveTemplate(), useUpdateLookups(), ALLOWED, countSms(), FIELD_GROUPS (+17 more)

### Community 10 - "referrals.ts"
Cohesion: 0.07
Nodes (31): zod@^3.25.76, zod, DuePlan, ReferralFilterQuery, SendNowRequest, DuePlanSchema, RawPage, sendNow() (+23 more)

### Community 11 - "CadenceTab.tsx"
Cohesion: 0.17
Nodes (22): SaveBar(), SaveBarProps, Skeleton(), useSettings(), useSmsTemplates(), useUpdateSettings(), Permission, CadenceForm() (+14 more)

### Community 12 - "anon"
Cohesion: 0.06
Nodes (46): audit_log_immutable(), api.user_link_staff(), api.user_set_role(), api.user_set_status(), api.users_list(), api.audit_list(), api.sms_template_save(), api.sms_templates_list() (+38 more)

### Community 13 - "reference.ts"
Cohesion: 0.07
Nodes (20): LookupRepository, PAGE_SIZE, SettingsRepository, StaffRepository, AuditListSchema, CoaxLocationPageSchema, CoaxLocationRowSchema, LookupsSchema (+12 more)

### Community 14 - "ReferrerRepository"
Cohesion: 0.10
Nodes (15): MasterLoad, NewReferrerNotice, NoticeRow, ReferrerRepository, Practice, Referrer, ReferrerHistory, ReferrerNotification (+7 more)

### Community 15 - "UserRepository"
Cohesion: 0.11
Nodes (8): Bootstrap, UserQuery, UserRepository, AppUser, AppUserStatus, RoleInfo, RolesMatrix, StaffRole

### Community 16 - "referrer-master.ts"
Cohesion: 0.21
Nodes (19): cellText(), codeKey(), hashString(), headerKey(), isBlankRow(), parsePhoneCell(), rowHash(), col() (+11 more)

### Community 17 - "0007_referrers_practices_notices.sql"
Cohesion: 0.09
Nodes (8): api.notice_create(), api.notice_update(), api.notices_list(), api.practices_list(), api.practices_search(), api.referrer_existing_ids(), api.referrer_types(), public.create_notice()

### Community 18 - "DashboardPage.tsx"
Cohesion: 0.11
Nodes (26): arcPath(), BarItem, BarList(), ChartPanel(), ChartTable, fmtCount, fmtShare(), MonthBars() (+18 more)

### Community 19 - "supabase/index.ts"
Cohesion: 0.13
Nodes (18): data, DataRepository, RegistrationDomain, matchNames(), createSupabaseRepository(), listUsers(), setUserStatus(), smsList() (+10 more)

### Community 20 - "api.referrals_link_referrers"
Cohesion: 0.26
Nodes (3): api.referrals_link_referrers(), api.referrals_link_referrers(), api.referrals_link_referrers()

### Community 21 - "Button"
Cohesion: 0.07
Nodes (70): Button, Combobox(), choose(), onKeyDown(), ComboboxOption, Checkbox(), Field(), Input (+62 more)

### Community 22 - "Lint Tooling"
Cohesion: 0.09
Nodes (25): devDependencies, eslint@^9.39.5, @eslint/js@^9.39.5, eslint-plugin-react-hooks@^5.2.0, eslint-plugin-react-refresh@^0.5.8, globals@^17.14.0, tailwindcss@^4.3.5, tsx@^4.23.15 (+17 more)

### Community 23 - "AppShell.tsx"
Cohesion: 0.16
Nodes (18): AccountMenu(), AppShell(), BottomLink(), initialsOf(), isActive(), MoreGroup(), SideLink(), HeaderSearch() (+10 more)

### Community 24 - "RolesTab.tsx"
Cohesion: 0.12
Nodes (15): catalogue, off, on, unchanged, useRolesMatrix(), useSetRolePermissions(), PermissionInfo, RoleGrant (+7 more)

### Community 25 - "coax.ts"
Cohesion: 0.06
Nodes (51): Enquiry, Target, CoaxEvent, isoDate, MAGIC, Payload, publicReferralSchema, constantTimeEquals() (+43 more)

### Community 26 - "tracker.ts"
Cohesion: 0.16
Nodes (20): NewReferral, ReferralStatus, SplitName, assignKeys(), BOOKING_OUTCOMES, buildPlan(), CLOSED_BY_STATUS, ColPlan (+12 more)

### Community 27 - "digitsOnly"
Cohesion: 0.15
Nodes (23): UrgentBadge(), PatientIdentity(), PatientIdentityProps, useReferralMatches(), AgeGroup, ageInYears(), clinicDayOf(), dedupeKey() (+15 more)

### Community 28 - "_helpers.sql"
Cohesion: 0.32
Nodes (5): pg_temp.as_owner(), pg_temp.check_true(), pg_temp.expect_error(), t_log, t_vars

### Community 29 - "public.app_settings"
Cohesion: 0.07
Nodes (39): authorize(), handle_new_user(), on_auth_user_created, write_audit(), api.app_bootstrap(), api.roles_list(), api.referrals_export_csv(), public.write_audit_many() (+31 more)

### Community 30 - "package.json"
Cohesion: 0.12
Nodes (16): @fontsource/figtree@^5.3.0, @fontsource/quicksand@^5.3.0, @radix-ui/react-dialog@^1.3.1, @radix-ui/react-popover@^1.3.1, react-hook-form@^7.92.0, tailwind-merge@^3.7.1, name, private (+8 more)

### Community 31 - "permissions.ts"
Cohesion: 0.15
Nodes (14): NAV_GROUPS, NAV_ITEMS, NavGroup, NavItem, AGENT, Capability, denialReason(), MANAGER (+6 more)

### Community 32 - "TypeScript Config"
Cohesion: 0.09
Nodes (21): compilerOptions, allowImportingTsExtensions, baseUrl, isolatedModules, jsx, lib, module, moduleResolution (+13 more)

### Community 33 - "Design system: Ethos Referrals"
Cohesion: 0.08
Nodes (26): 10.5 Inline editing (record fields), 11. Interaction rules, 12. Public referral form (`refer.html`), 13. Copy rules, 14. How to build a screen, 15. Files, 1. Direction, 2.1 Light (default) (+18 more)

### Community 34 - "notifyError"
Cohesion: 0.11
Nodes (33): 10.1 State copy, 10. Components and states, notifyError(), notifySuccess(), confirmRollback(), onCommit(), onCommitMaster(), confirm() (+25 more)

### Community 35 - "Field"
Cohesion: 0.12
Nodes (17): useCoaxLocations(), useConfirmCoaxLocation(), CoaxLocation, RosterEntry, CoaxCell(), CoaxCellProps, DialogProps, Editing (+9 more)

### Community 36 - "Product Brand and Safety"
Cohesion: 0.13
Nodes (19): Icons (Lucide), Identity and safety, Public referral form (refer.html), Ethos Referrals product, Accessibility and Inclusion, Brand commitments, Capabilities in the prototype, Capabilities and Constraints (+11 more)

### Community 37 - "ImportPage.tsx"
Cohesion: 0.14
Nodes (23): RadioGroup(), useCommitImport(), useCommitMaster(), useLinkReferrers(), useStageImport(), MasterLoadProgress, MasterLoadResult, LinkReferrersResult (+15 more)

### Community 38 - "api.dashboard_metrics"
Cohesion: 0.18
Nodes (6): api.referrer_history_list(), api.dashboard_metrics(), api.dashboard_metrics(), api.dashboard_metrics(), api.dashboard_overview(), api.dashboard_overview()

### Community 39 - "Referral"
Cohesion: 0.10
Nodes (6): ReferralRepository, Attachment, Referral, PatientDetailsPanelProps, SmsComposerDialogProps, SmsComposerProps

### Community 40 - "ReferralDetailView.tsx"
Cohesion: 0.08
Nodes (37): KeyValue(), BROWSER_TAB_PANEL, BROWSER_TAB_STRIP, BROWSER_TAB_TRIGGER, Tabs, TabsContent(), TabsList(), TabsTrigger() (+29 more)

### Community 41 - "phase3c_batch.test.sql"
Cohesion: 0.47
Nodes (3): pg_temp.mk(), pg_temp.tid(), t_ids

### Community 42 - "ImportRepository"
Cohesion: 0.27
Nodes (3): ImportRepository, ImportBatch, ImportRow

### Community 43 - "getSupabase"
Cohesion: 0.20
Nodes (16): submit(), submit(), submit(), submit(), authError(), AuthLikeError, MESSAGES, passwordProblem() (+8 more)

### Community 44 - "ReferrerDetailPage.tsx"
Cohesion: 0.06
Nodes (79): @tanstack/react-table, Badge(), columnLabel(), DataTable(), DataTableProps, Density, describeSort(), hasAccessor() (+71 more)

### Community 45 - "import/types.ts"
Cohesion: 0.25
Nodes (14): ImportContactDraft, Lookups, Clinic, ClinicAlias, OrthoAlias, Orthodontist, Staff, ContactChannel (+6 more)

### Community 46 - "dependencies"
Cohesion: 0.08
Nodes (25): dependencies, clsx@^2.1.1, date-fns@^4.4.0, @fontsource/montserrat@^5.3.0, lucide-react@^1.80.0, @radix-ui/react-checkbox@^1.4.1, @radix-ui/react-radio-group@^1.5.1, @radix-ui/react-select@^2.4.1 (+17 more)

### Community 47 - "inline-edit.tsx"
Cohesion: 0.31
Nodes (7): InlineEdit(), commit(), finish(), InlineEditOption, InlineEditProps, beginInlineEdit(), endInlineEdit()

### Community 48 - "form.ts"
Cohesion: 0.13
Nodes (24): validate(), isAuPhone(), parseAuDate(), referrerSchema, isoDate, publicReferralSchema, ageFromTypedDob(), buildPayload() (+16 more)

### Community 49 - "Ethos Referrals design system"
Cohesion: 0.12
Nodes (18): Ethos Referrals design system, How to build a screen checklist, Dark colour tokens, Light colour tokens, Colour tokens (palette v2), Copy rules, Drawer slide-over panel, Design system files (+10 more)

### Community 50 - "referrer_history"
Cohesion: 0.20
Nodes (10): ortho_aliases, ortho_aliases_lower_alias, ortho_aliases_orthodontist, orthodontists, orthodontists_updated_at, referrer_history, referrer_history_clinic, referrer_history_orthodontist (+2 more)

### Community 51 - "ReferralsWorkspace.tsx"
Cohesion: 0.04
Nodes (103): 10.2 Patterns: summary cards, pill filters and tabs, 10.4 Bulk actions (selection and the batch bar), 8. Status palette, Editing: `ui/inline-edit.tsx`, `ui/batch-selection.tsx`, MetaBadge(), OutcomeBadge(), ROW_TINT, SmsStatusBadge() (+95 more)

### Community 52 - "auth.tsx"
Cohesion: 0.12
Nodes (16): AuthContext, AuthContextValue, AuthProvider(), AuthState, AuthStatus, KNOWN_PERMISSIONS, NoAccessReason, ROLE_LABELS (+8 more)

### Community 54 - "src/import/index.ts"
Cohesion: 0.24
Nodes (10): firstScore(), IndexedReferrer, lastScore(), levenshtein(), MatchConfidence, parseReferrerText(), ReferrerMatch, ReferrerMatcher (+2 more)

### Community 55 - "phase3k_clinics_orthodontists_master.test.sql"
Cohesion: 0.40
Nodes (3): pg_temp.prac(), t_dated, t_short

### Community 56 - "Supabase: Ethos Referrals"
Cohesion: 0.13
Nodes (21): 1. Staff app (`referrals.`), 2. Public referral form (`refer.`), 3. Supabase (once the adapter is live), 4. Checks before go live, Checks before go live, Deploying Ethos Referrals, Public referral form deployment (refer hostname), Rollback (+13 more)

### Community 57 - "check-permissions.mjs"
Cohesion: 0.09
Nodes (18): app, block(), db, grants(), grantsIn(), helpers, problems, quoted() (+10 more)

### Community 59 - "enums.ts"
Cohesion: 0.07
Nodes (34): AppUserStatusSchema, CadenceSettingsSchema, CadenceStepConfig, CadenceStepConfigSchema, id, isoDate, isoDateTime, NewContactAttemptSchema (+26 more)

### Community 60 - "ReferralRow"
Cohesion: 0.22
Nodes (10): 10.3 Lists: server paging, sorting and filtering (default for every list screen), List filter standard (view cards), Server paging, sorting and filtering, Summary cards, pill filters and tabs, Data display (DataTable, ViewCards, Pager), Summary and filters (KpiCard, PillFilter), ReferralRow, ReferralSortField (+2 more)

### Community 61 - "parse-client.ts"
Cohesion: 0.19
Nodes (11): scope, ParseKind, ParseOutput, ParseProgress, WorkerIn, WorkerOut, REFERRER_MASTER_SHEET_NAMES, TRACKER_SHEET_NAMES (+3 more)

### Community 63 - "SmsRepository"
Cohesion: 0.13
Nodes (8): QueueRow, SmsRepository, SmsRow, SmsMessage, SmsTemplate, TodayItem, ReferralDetailViewProps, ReferralDrawerProps

### Community 64 - "templates.ts"
Cohesion: 0.24
Nodes (11): CLINIC_TZ, DEFAULT_SMS_TEMPLATES, LEGACY_TOKENS, MergeValues, normaliseValues(), renderSmsBody(), renderTemplate(), resolveToken() (+3 more)

### Community 66 - "Batch Actions and Permissions"
Cohesion: 0.22
Nodes (10): Bulk actions, Inline editing, Batch actions (rules), Capability matrix (before and after), Capability matrix: before and after, Data maintenance and permissions, Patient detail edits, Editing and bulk actions (InlineEdit, batch selection) (+2 more)

### Community 67 - "repository.ts"
Cohesion: 0.05
Nodes (47): AuditRepository, BatchOutcome, BatchParams, BatchSample, BatchSkip, BookedAtReceipt, ChangeStatusInput, CoaxLocationPage (+39 more)

### Community 68 - "NPM Scripts"
Cohesion: 0.29
Nodes (7): scripts, build, check:permissions, dev, lint, preview, typecheck

### Community 69 - "NewReferralPage.tsx"
Cohesion: 0.07
Nodes (36): useAddAttachment(), useCreateBooked(), useCreateNotification(), useCreateReferral(), useStaff(), ACCEPTED_TYPES_LABEL_STAFF, ALLOWED_MIME, MAX_FILE_BYTES (+28 more)

### Community 70 - "sections.tsx"
Cohesion: 0.10
Nodes (22): Choice, Choices, EMPTY, useChoices(), PublicReferralPayload, PublicButton(), EMPTY_FORM, FormState (+14 more)

### Community 72 - "react"
Cohesion: 0.18
Nodes (23): react-router-dom, useAuth(), AuthCallbackPage(), AuthLayout(), AuthLoading(), ForgotPasswordPage(), RequireAuth(), RequirePermission() (+15 more)

### Community 73 - "vite.config.ts"
Cohesion: 0.20
Nodes (8): @tailwindcss/vite@^4.3.5, vite@^6.4.6, vite-plugin-pwa@^2.0.0, @vitejs/plugin-react@^4.7.0, @tailwindcss/vite, vite, vite-plugin-pwa, @vitejs/plugin-react

### Community 74 - "buildTodayQueue"
Cohesion: 0.27
Nodes (11): actionFor(), buildToCallItems(), buildTodayQueue(), rank(), sorter(), buildUpcoming(), isBacklog(), isBookingRequest() (+3 more)

### Community 75 - "phase4j_work_queue_rules.test.sql"
Cohesion: 0.83
Nodes (3): pg_temp.mk(), pg_temp.st(), t_j

### Community 76 - "SmsComposerDialog.tsx"
Cohesion: 0.11
Nodes (21): useDuePlan(), useSendNow(), SendNowResult, cadenceMergeValues(), STAGE_NAMES, Phase, plural(), Row (+13 more)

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

### Community 85 - "supabase/dashboard.ts"
Cohesion: 0.25
Nodes (6): DashboardRepository, dashboard, count, DashboardOverview, DashboardOverviewSchema, split

### Community 88 - "CadenceSettings"
Cohesion: 0.40
Nodes (6): NextAction, CadenceSettings, ContactAttempt, ContactStepperProps, LogOutcomeSheetProps, TodayInputs

### Community 90 - "audit_log"
Cohesion: 0.40
Nodes (5): audit_log, audit_log_at, audit_log_entity, audit_log_no_change, audit_log_no_truncate

### Community 92 - "referrers"
Cohesion: 0.25
Nodes (8): practices, practices_updated_at, referrers, referrers_name, referrers_practice, referrers_primary_clinic, referrers_primary_orthodontist, practices_name_postcode_norm

### Community 97 - "public.clinics"
Cohesion: 0.08
Nodes (50): api.lookups_get(), api.lookups_update(), api.notices_page(), api.referrer_history_page(), api.referrer_history_stats(), api.referrers_list(), api.referrers_search(), public.referrer_validate() (+42 more)

### Community 99 - "Shared components"
Cohesion: 0.14
Nodes (13): Actions: `ui/button.tsx`, Brand: `brand/wordmark.tsx`, Data display: `ui/data-table.tsx`, `ui/timeline.tsx`, `ui/surfaces.tsx`, Drawer: `features/queue/ReferralDrawer.tsx`, Feedback: `ui/toast.tsx`, Forms: `ui/forms.tsx`, Icons: `ui/icons.tsx`, Navigation and layout: `ui/tabs.tsx`, `ui/page-header.tsx`, `ui/split-view.tsx` (+5 more)

### Community 100 - "NoticeEmailDialog.tsx"
Cohesion: 0.18
Nodes (16): useUpdateNotification(), NoticeTemplate, DEFAULT_NOTICE_TEMPLATES, mailtoHref(), MISSING_INFO_OPTIONS, missingItemsText(), NOTICE_KIND_LABELS, NOTICE_TOKENS (+8 more)

### Community 104 - "sections.tsx"
Cohesion: 0.09
Nodes (34): date-fns, CalendarDateField(), CalendarDateFieldProps, iso(), WEEKDAYS, CheckField(), CheckFieldProps, ChoiceGroup() (+26 more)

### Community 105 - "Shared components inventory"
Cohesion: 0.18
Nodes (11): Components and states, Shared components inventory, Actions (Button, IconButton), Brand (Wordmark, Monogram), Conventions, ReferralDrawer, Feedback (toasts), Forms (Field, Input, Select, Checkbox, RadioGroup) (+3 more)

### Community 106 - "normalise.ts"
Cohesion: 0.15
Nodes (20): channelFor(), CLINIC_UTC_OFFSET, dayNoonIso(), dayStartIso(), EXCEL_EPOCH_UTC, isAffirmativeOnly(), looksLikeDate(), OUTCOME_RULES (+12 more)

### Community 107 - "supabase/index.ts"
Cohesion: 0.08
Nodes (28): MasterLoadCounts, StageImportRow, ChunkSchema, imports, loadMasterPart(), MasterChunkSchema, MasterFinishSchema, retry() (+20 more)

### Community 109 - "phase3f_master.test.sql"
Cohesion: 0.47
Nodes (4): pg_temp.mid(), pg_temp.mlast(), t_ids, t_mres

### Community 114 - "import_rows"
Cohesion: 0.29
Nodes (7): import_rows, import_rows_batch_sheet_row, import_rows_referral, import_rows_row_hash, import_rows_applied_hash, import_rows_batch_key, import_rows_batch_seq

### Community 115 - "v_statuses"
Cohesion: 0.11
Nodes (10): public.referral_filter_args(), api.sms_list(), public.referral_filter_args(), api.referrals_summary(), public.referral_filter_args(), public.referral_where(), api.referrals_summary(), api.referrals_summary() (+2 more)

### Community 116 - "phase3e_import.test.sql"
Cohesion: 0.38
Nodes (4): pg_temp.icall(), pg_temp.iid(), t_chunk, t_ids

### Community 120 - "data/hooks.ts"
Cohesion: 0.12
Nodes (33): Select, clockListeners, clockNow, useAddRegistrationDomain(), useChangeStatus(), useCreateUser(), useDeleteReferral(), useDeleteUser() (+25 more)

### Community 125 - "pg_temp.dcand"
Cohesion: 0.83
Nodes (3): pg_temp.dcand(), t_dash, t_ids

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
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 700 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **37 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `react` connect `cn` to `TemplatesTab.tsx`, `CadenceTab.tsx`, `DashboardPage.tsx`, `Button`, `AppShell.tsx`, `RolesTab.tsx`, `package.json`, `Field`, `ImportPage.tsx`, `ReferralDetailView.tsx`, `ReferrerDetailPage.tsx`, `dependencies`, `inline-edit.tsx`, `ReferralsWorkspace.tsx`, `auth.tsx`, `NewReferralPage.tsx`, `sections.tsx`, `react`, `SmsComposerDialog.tsx`, `NoticeEmailDialog.tsx`, `sections.tsx`, `data/hooks.ts`?**
  _High betweenness centrality (0.069) - this node is a cross-community bridge._
- **What connects `Actions (Button, IconButton)`, `Brand (Wordmark, Monogram)`, `Conventions` to the rest of the system?**
  _19 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `public.referrals` be split into smaller, more focused modules?**
  _Cohesion score 0.048131080389144903 - nodes in this community are weakly interconnected._
- **Why does `Queries, paging and the 1,000 row limit` connect `ReferralRow` to `Supabase: Ethos Referrals`, `ReferrerRepository`, `SmsRepository`?**
  _High betweenness centrality (0.023) - this node is a cross-community bridge._
- **Should `0001_schema.sql` be split into smaller, more focused modules?**
  _Cohesion score 0.12903225806451613 - nodes in this community are weakly interconnected._

### Low-confidence Hints
_AMBIGUOUS edges — the extractor was unsure. Verify before acting on these._

- **What is the exact relationship between `ReferralDrawer` and `Drawer slide-over panel`?**
  _Edge tagged AMBIGUOUS (relation: conceptually_related_to) - confidence is low._
- **What is the exact relationship between `Light colour tokens` and `Brand commitments`?**
  _Edge tagged AMBIGUOUS (relation: conceptually_related_to) - confidence is low._