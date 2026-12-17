# Graph Report - referral  (2026-12-15)

## Corpus Check
- 269 files · ~281,513 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 9 file(s) not represented in the graph (top: (none) 6, .example 1, .jsonc 1)

## Summary
- 2657 nodes · 7479 edges · 123 communities (93 shown, 30 thin omitted)
- Extraction: 99% EXTRACTED · 1% INFERRED · 0% AMBIGUOUS · INFERRED: 86 edges (avg confidence: 0.91)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `eda3e873`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- public.referrals
- public.referrers
- 0001_schema.sql
- queue-model.ts
- PatientDetailsPanel.tsx
- enums.ts
- public.profiles
- public.sms_messages
- ReferrerForm.tsx
- domain/index.ts
- referrals.ts
- referrer-master.ts
- 0015_import.sql
- supabase/index.ts
- ReferrerRepository
- UserRepository
- tracker.ts
- cn
- DashboardPage.tsx
- auth.tsx
- parts.tsx
- icons.tsx
- Lint Tooling
- AppShell.tsx
- DoNotContactPage.tsx
- coax.ts
- package.json
- templates.ts
- _helpers.sql
- vite.config.ts
- data/hooks.ts
- normalise.ts
- TypeScript Config
- Design system: Ethos Referrals
- notifyError
- LookupRepository
- Product Brand and Safety
- react
- messages.ts
- ReferralRepository
- 0021_referral_closed_filter.sql
- api.queue_page
- entities.ts
- UiIconName
- ReferralFormPage.tsx
- contract.ts
- dependencies
- domain/index.ts
- form.ts
- Ethos Referrals design system
- referrer_history
- TodayPage.tsx
- badges.tsx
- ReferralsWorkspace
- src/import/index.ts
- phase3k_clinics_orthodontists_master.test.sql
- Supabase: Ethos Referrals
- check-permissions.mjs
- phase4b_timeline.test.sql
- SmsComposerDialog.tsx
- RolesTab.tsx
- forms.tsx
- phase4c_queue_filters.test.sql
- SmsRepository
- cadence.ts
- phase4d_inbox_read.test.sql
- Batch Actions and Permissions
- repository.ts
- NPM Scripts
- NewReferralPage.tsx
- ReferForm
- import/types.ts
- Field
- notices.ts
- ReferrerDetailPage.tsx
- anon
- main.tsx
- Vite Env Types
- public.clinics
- sms_messages
- 0033_coax_trail.sql
- set_updated_at
- 0002_auth_and_permissions.sql
- CalendarDateField.tsx
- public.registration_domains
- ImportRepository
- audit_log
- next_reference_number
- referrers
- Referral
- phase2d_checks.test.sql
- Shared components
- pg_temp.dcand
- Button
- sections.tsx
- Shared components inventory
- ReferralsWorkspace.tsx
- imports.ts
- ReferralDrawer.tsx
- phase3f_master.test.sql
- Turnstile.tsx
- phase2b_referrers.test.sql
- supabase/dashboard.ts
- import_rows
- 0051_multi_select_filters.sql
- phase3e_import.test.sql
- phase4e_multi_select.test.sql
- phase3o_coax.test.sql
- phase4_preload_users.test.sql
- parse-client.ts
- phase3c_batch.test.sql
- clinics

## God Nodes (most connected - your core abstractions)
1. `Button` - 105 edges
2. `cn()` - 88 edges
3. `react` - 82 edges
4. `notifyError()` - 66 edges
5. `ReferralDetailView()` - 65 edges
6. `Field()` - 62 edges
7. `notifySuccess()` - 61 edges
8. `TodayPage()` - 59 edges
9. `ReferralsWorkspace()` - 58 edges
10. `Input` - 52 edges

## Surprising Connections (you probably didn't know these)
- `9.4 Identity and safety` --references--> `maskPhone()`  [INFERRED]
  DESIGN.md → src/domain/helpers.ts
- `10.3 Lists: server paging, sorting and filtering (default for every list screen)` --references--> `useServerList()`  [INFERRED]
  DESIGN.md → src/data/use-server-list.ts
- `10.3 Lists: server paging, sorting and filtering (default for every list screen)` --references--> `useDebouncedValue()`  [INFERRED]
  DESIGN.md → src/data/use-server-list.ts
- `Supabase CLI access` --references--> `Referral`  [INFERRED]
  CLAUDE.md → src/domain/entities.ts
- `11. Interaction rules` --references--> `formatAuMobile()`  [INFERRED]
  DESIGN.md → src/domain/helpers.ts

## Import Cycles
- None detected.

## Hyperedges (group relationships)
- **Public form isolation from the staff app and data** — docs_deploy_public_form, design_public_form, supabase_readme_security_model, product_platform_web [INFERRED 0.85]
- **Capability map enforced in UI, mock repository and database** — product_data_maintenance_and_permissions, product_capability_matrix, supabase_readme_permissions, supabase_readme_security_model [INFERRED 0.95]
- **Server paging pattern across design, data layer and components** — design_server_paging, supabase_readme_queries_paging_and_the_1_000_row_limit, src_components_readme_data_display, design_build_screen_checklist [INFERRED 0.95]

## Communities (123 total, 30 thin omitted)

### Community 0 - "public.referrals"
Cohesion: 0.05
Nodes (34): api.notice_create(), api.attachment_add(), api.attachment_remove(), api.attachments_list(), api.contact_log(), api.contacts_list(), api.referral_get(), api.referral_set_age_group() (+26 more)

### Community 1 - "public.referrers"
Cohesion: 0.05
Nodes (32): api.notices_list(), api.notices_page(), api.practice_create(), api.practice_get(), api.practice_update(), api.practices_list(), api.practices_search(), api.referrer_create() (+24 more)

### Community 2 - "0001_schema.sql"
Cohesion: 0.13
Nodes (31): attachments, attachments_referral, attachments_uploaded_by, contact_attempts, contact_attempts_referral, contact_attempts_sms, contact_attempts_staff_at, import_batches (+23 more)

### Community 3 - "queue-model.ts"
Cohesion: 0.06
Nodes (36): Tooltip(), CALL_WORD, ContactStepper(), ContactStepperProps, NoPhoneTip(), STEP_TIMING, STEP_TITLES, textStep() (+28 more)

### Community 4 - "PatientDetailsPanel.tsx"
Cohesion: 0.15
Nodes (16): validate(), InlineEdit(), commit(), finish(), InlineEditOption, InlineEditProps, beginInlineEdit(), endInlineEdit() (+8 more)

### Community 5 - "enums.ts"
Cohesion: 0.08
Nodes (25): AGE_GROUPS, AUDIT_ACTIONS, AuditAction, CADENCE_STEPS, CadenceStep, CLOSED_REASONS, ClosedReason, CONTACT_CHANNELS (+17 more)

### Community 6 - "public.profiles"
Cohesion: 0.06
Nodes (45): handle_new_user(), on_auth_user_created, write_audit(), api.app_bootstrap(), api.roles_list(), api.user_link_staff(), api.user_set_role(), api.user_set_status() (+37 more)

### Community 7 - "public.sms_messages"
Cohesion: 0.08
Nodes (30): audit_log_entity_id, api.sms_resend(), api.sms_resolve_review(), api.sms_send(), public.batch_skip_reason(), internal.public_referral_create(), internal.sms_delivery(), internal.sms_inbound() (+22 more)

### Community 8 - "ReferrerForm.tsx"
Cohesion: 0.09
Nodes (18): useCreatePractice(), useCreateReferrer(), usePracticeSearch(), useUpdatePractice(), useUpdateReferrer(), PracticeInput, ReferrerInput, practiceFieldsSchema (+10 more)

### Community 9 - "domain/index.ts"
Cohesion: 0.07
Nodes (56): useAuth(), Field(), Input, SaveBar(), SaveBarProps, Skeleton(), queryKeys, useRolesMatrix() (+48 more)

### Community 10 - "referrals.ts"
Cohesion: 0.08
Nodes (21): CoaxLocationPage, ContactRepository, Page, QueuePage, ReferralFilterQuery, ReferralQuery, AttachmentListSchema, BatchResultSchema (+13 more)

### Community 11 - "referrer-master.ts"
Cohesion: 0.21
Nodes (19): cellText(), codeKey(), hashString(), headerKey(), isBlankRow(), parsePhoneCell(), rowHash(), col() (+11 more)

### Community 12 - "0015_import.sql"
Cohesion: 0.11
Nodes (12): public.batch_selection_ids(), api.import_batches_list(), api.import_commit_chunk(), api.import_rollback_chunk(), api.import_stage_begin(), api.import_stage_finish(), api.import_stage_rows(), public.import_batch_json() (+4 more)

### Community 13 - "supabase/index.ts"
Cohesion: 0.05
Nodes (26): AuditRepository, DataRepository, Lookups, PAGE_SIZE, RegistrationDomain, SettingsRepository, StaffRepository, UserQuery (+18 more)

### Community 16 - "tracker.ts"
Cohesion: 0.15
Nodes (21): NewReferral, ContactChannel, ReferralStatus, SplitName, StatusParse, assignKeys(), buildPlan(), CLOSED_BY_STATUS (+13 more)

### Community 17 - "cn"
Cohesion: 0.09
Nodes (30): Monogram(), Wordmark(), IconButton, controlClass, useFieldContext(), hasInlineEdit(), defaultMin(), MONTH_NAMES (+22 more)

### Community 18 - "DashboardPage.tsx"
Cohesion: 0.07
Nodes (44): DashboardQuery, CLINIC_TZ, BarItem, BarList(), ChartTable, Heatmap(), LineChart(), pathFor() (+36 more)

### Community 19 - "auth.tsx"
Cohesion: 0.11
Nodes (30): AuthContext, AuthContextValue, AuthProvider(), AuthState, AuthStatus, Bootstrap, KNOWN_PERMISSIONS, NoAccessReason (+22 more)

### Community 20 - "parts.tsx"
Cohesion: 0.15
Nodes (18): UrgentBadge(), PatientIdentity(), PatientIdentityProps, useReferralMatches(), STATUS_META, AgeGroup, ageInYears(), deriveAgeGroup() (+10 more)

### Community 21 - "icons.tsx"
Cohesion: 0.19
Nodes (11): EVENTS, BadgeProps, ComboboxProps, DOMAIN_ICON, ICONS, StepTracker(), StepTrackerProps, TimelineItem (+3 more)

### Community 22 - "Lint Tooling"
Cohesion: 0.09
Nodes (25): devDependencies, eslint@^9.39.5, @eslint/js@^9.39.5, eslint-plugin-react-hooks@^5.2.0, eslint-plugin-react-refresh@^0.5.8, globals@^17.14.0, tailwindcss@^4.3.5, tsx@^4.23.15 (+17 more)

### Community 23 - "AppShell.tsx"
Cohesion: 0.10
Nodes (31): AccountMenu(), AppShell(), BottomLink(), initialsOf(), isActive(), MoreGroup(), SideLink(), CommandPalette() (+23 more)

### Community 24 - "DoNotContactPage.tsx"
Cohesion: 0.07
Nodes (39): @tanstack/react-table, ComboboxOption, columnLabel(), DataTable(), DataTableProps, hasAccessor(), headerWidth(), isServerSorted() (+31 more)

### Community 25 - "coax.ts"
Cohesion: 0.06
Nodes (51): Enquiry, Target, CoaxEvent, isoDate, MAGIC, Payload, publicReferralSchema, constantTimeEquals() (+43 more)

### Community 26 - "package.json"
Cohesion: 0.11
Nodes (18): clsx@^2.1.1, @radix-ui/react-checkbox@^1.4.1, @radix-ui/react-dialog@^1.3.1, @radix-ui/react-popover@^1.3.1, @radix-ui/react-select@^2.4.1, @radix-ui/react-tooltip@^1.4.1, react-hook-form@^7.92.0, name (+10 more)

### Community 27 - "templates.ts"
Cohesion: 0.22
Nodes (10): SmsTemplate, DEFAULT_SMS_TEMPLATES, LEGACY_TOKENS, MergeValues, normaliseValues(), renderSmsBody(), renderTemplate(), resolveToken() (+2 more)

### Community 28 - "_helpers.sql"
Cohesion: 0.32
Nodes (5): pg_temp.as_owner(), pg_temp.check_true(), pg_temp.expect_error(), t_log, t_vars

### Community 29 - "vite.config.ts"
Cohesion: 0.20
Nodes (8): @tailwindcss/vite@^4.3.5, vite@^6.4.6, vite-plugin-pwa@^2.0.0, @vitejs/plugin-react@^4.7.0, @tailwindcss/vite, vite, vite-plugin-pwa, @vitejs/plugin-react

### Community 30 - "data/hooks.ts"
Cohesion: 0.07
Nodes (57): @tanstack/react-query, DatePicker(), DatePickerProps, Checkbox(), Textarea, clockListeners, clockNow, LIVE (+49 more)

### Community 31 - "normalise.ts"
Cohesion: 0.16
Nodes (19): channelFor(), CLINIC_UTC_OFFSET, dayNoonIso(), dayStartIso(), EXCEL_EPOCH_UTC, isAffirmativeOnly(), looksLikeDate(), OUTCOME_RULES (+11 more)

### Community 32 - "TypeScript Config"
Cohesion: 0.09
Nodes (21): compilerOptions, allowImportingTsExtensions, baseUrl, isolatedModules, jsx, lib, module, moduleResolution (+13 more)

### Community 33 - "Design system: Ethos Referrals"
Cohesion: 0.08
Nodes (24): 10.5 Inline editing (record fields), 11. Interaction rules, 12. Public referral form (`refer.html`), 13. Copy rules, 14. How to build a screen, 15. Files, 1. Direction, 2.1 Light (default) (+16 more)

### Community 34 - "notifyError"
Cohesion: 0.07
Nodes (46): 10.1 State copy, 10. Components and states, notifyError(), notifySuccess(), showUndoToast(), useAddRegistrationDomain(), useCoaxLocations(), useConfirmCoaxLocation() (+38 more)

### Community 36 - "Product Brand and Safety"
Cohesion: 0.13
Nodes (19): Icons (Lucide), Identity and safety, Public referral form (refer.html), Ethos Referrals product, Accessibility and Inclusion, Brand commitments, Capabilities in the prototype, Capabilities and Constraints (+11 more)

### Community 37 - "react"
Cohesion: 0.09
Nodes (26): EmptyState(), useImportBatches(), useLinkReferrers(), useRollbackImport(), useStageImport(), MasterLoadProgress, MasterLoadResult, StageImportRow (+18 more)

### Community 38 - "messages.ts"
Cohesion: 0.17
Nodes (10): DuePlan, SendNowRequest, SendNowResult, SmsQuery, DuePlanSchema, RawPage, sendNow(), SendNowResultSchema (+2 more)

### Community 41 - "api.queue_page"
Cohesion: 0.12
Nodes (4): api.queue_page(), api.queue_page(), pg_temp.qref(), t_ids

### Community 42 - "entities.ts"
Cohesion: 0.04
Nodes (52): AppSettings, AppSettingsSchema, AppUser, AppUserSchema, AppUserStatus, AppUserStatusSchema, Attachment, AttachmentSchema (+44 more)

### Community 43 - "UiIconName"
Cohesion: 0.18
Nodes (13): 10.2 Patterns: summary cards, pill filters and tabs, ButtonProps, IconButtonProps, UiIconName, KPI_NUMBER_TONE, KpiCard(), KpiCardProps, SoftTone (+5 more)

### Community 44 - "ReferralFormPage.tsx"
Cohesion: 0.25
Nodes (6): @fontsource/montserrat@^5.3.0, @fontsource/quicksand@^5.3.0, @fontsource/montserrat, @fontsource/quicksand, router, ReferralFormPage()

### Community 45 - "contract.ts"
Cohesion: 0.23
Nodes (11): isoDate, publicReferralSchema, UploadedFile, ACCEPTED_FILE_TYPES, ATTACHMENT_KINDS, AttachmentKind, MAX_FILE_BYTES, MAX_FILES (+3 more)

### Community 46 - "dependencies"
Cohesion: 0.07
Nodes (28): dependencies, cmdk@^1.1.1, date-fns@^4.4.0, @hookform/resolvers@^3.10.0, lucide-react@^1.80.0, @radix-ui/react-radio-group@^1.5.1, @radix-ui/react-slot@^1.5.0, @radix-ui/react-tabs@^1.2.1 (+20 more)

### Community 47 - "domain/index.ts"
Cohesion: 0.17
Nodes (11): zod, count, countRow, DashboardMetrics, DashboardMetricsSchema, DashboardSplit, dayRange, labelCount (+3 more)

### Community 48 - "form.ts"
Cohesion: 0.21
Nodes (16): date-fns, digitsOnly(), isAuMobile(), isAuPhone(), monthOfRange(), monthRange(), parseAuDate(), ageFromTypedDob() (+8 more)

### Community 49 - "Ethos Referrals design system"
Cohesion: 0.12
Nodes (18): Ethos Referrals design system, How to build a screen checklist, Dark colour tokens, Light colour tokens, Colour tokens (palette v2), Copy rules, Drawer slide-over panel, Design system files (+10 more)

### Community 50 - "referrer_history"
Cohesion: 0.20
Nodes (10): ortho_aliases, ortho_aliases_lower_alias, ortho_aliases_orthodontist, orthodontists, orthodontists_updated_at, referrer_history, referrer_history_clinic, referrer_history_orthodontist (+2 more)

### Community 51 - "TodayPage.tsx"
Cohesion: 0.08
Nodes (33): useQueuePage(), ageGroupLabel(), canText(), defaultCutoverDay(), shortDate(), STAGE_NAMES, CLOSE_REASONS, Dialogs (+25 more)

### Community 52 - "badges.tsx"
Cohesion: 0.14
Nodes (19): 8. Status palette, MetaBadge(), OutcomeBadge(), ROW_TINT, SmsStatusBadge(), StatusBadge(), statusRowClass(), TINTED_STATUSES (+11 more)

### Community 53 - "ReferralsWorkspace"
Cohesion: 0.16
Nodes (13): cmdk, useReferrals(), BatchDialog(), groupSkips(), SkippedDialog(), SkippedList(), PaletteReferralResults(), PaletteReferralResultsProps (+5 more)

### Community 54 - "src/import/index.ts"
Cohesion: 0.23
Nodes (10): dedupeKey(), normaliseName(), nameKey(), firstScore(), IndexedReferrer, lastScore(), levenshtein(), MatchConfidence (+2 more)

### Community 55 - "phase3k_clinics_orthodontists_master.test.sql"
Cohesion: 0.40
Nodes (3): pg_temp.prac(), t_dated, t_short

### Community 56 - "Supabase: Ethos Referrals"
Cohesion: 0.13
Nodes (21): 1. Staff app (`referrals.`), 2. Public referral form (`refer.`), 3. Supabase (once the adapter is live), 4. Checks before go live, Checks before go live, Deploying Ethos Referrals, Public referral form deployment (refer hostname), Rollback (+13 more)

### Community 57 - "check-permissions.mjs"
Cohesion: 0.09
Nodes (18): app, block(), db, grants(), grantsIn(), helpers, problems, quoted() (+10 more)

### Community 59 - "SmsComposerDialog.tsx"
Cohesion: 0.09
Nodes (20): useDuePlan(), useSendNow(), Phase, plural(), Row, RowState, SendMessagesDialog(), patchRow() (+12 more)

### Community 60 - "RolesTab.tsx"
Cohesion: 0.14
Nodes (10): catalogue, off, on, unchanged, PermissionInfo, sameSet(), togglePermission(), drop() (+2 more)

### Community 61 - "forms.tsx"
Cohesion: 0.10
Nodes (27): CheckboxProps, FieldContext, FieldContextValue, FieldProps, InputProps, RadioGroup(), RadioGroupProps, RadioOption (+19 more)

### Community 64 - "cadence.ts"
Cohesion: 0.24
Nodes (10): CLOSED_STATUSES, DEFAULT_CADENCE, isOpenStatus(), NextAction, nextAction(), stepDueAt(), TRACKER_STAGE_LABELS, trackerStageIndex() (+2 more)

### Community 66 - "Batch Actions and Permissions"
Cohesion: 0.22
Nodes (10): Bulk actions, Inline editing, Batch actions (rules), Capability matrix (before and after), Capability matrix: before and after, Data maintenance and permissions, Patient detail edits, Editing and bulk actions (InlineEdit, batch selection) (+2 more)

### Community 67 - "repository.ts"
Cohesion: 0.04
Nodes (34): 10.3 Lists: server paging, sorting and filtering (default for every list screen), Data display: `ui/data-table.tsx`, `ui/timeline.tsx`, `ui/surfaces.tsx`, BatchOutcome, BatchSample, BookedAtReceipt, ChangeStatusInput, DueRow, ImportContactDraft (+26 more)

### Community 68 - "NPM Scripts"
Cohesion: 0.29
Nodes (7): scripts, build, check:permissions, dev, lint, preview, typecheck

### Community 69 - "NewReferralPage.tsx"
Cohesion: 0.06
Nodes (33): useCreateNotification(), useStaff(), ACCEPTED_TYPES_LABEL_STAFF, ALLOWED_MIME, MAX_FILE_BYTES, MAX_STAGED_FILES, BookingState, CLINIC_TZ (+25 more)

### Community 70 - "ReferForm"
Cohesion: 0.11
Nodes (21): Choice, Choices, EMPTY, useChoices(), PublicReferralPayload, PublicButton(), EMPTY_FORM, FormState (+13 more)

### Community 71 - "import/types.ts"
Cohesion: 0.27
Nodes (10): Clinic, ClinicAlias, OrthoAlias, Orthodontist, Staff, LookupContext, RowLevel, SheetReport (+2 more)

### Community 72 - "Field"
Cohesion: 0.16
Nodes (26): react, react-router-dom, AuthCallbackPage(), AuthLayout(), AuthLoading(), ForgotPasswordPage(), RequireAuth(), RequirePermission() (+18 more)

### Community 73 - "notices.ts"
Cohesion: 0.20
Nodes (9): NoticeTemplate, ReferrerNotificationKind, DEFAULT_NOTICE_TEMPLATES, mailtoHref(), MISSING_INFO_OPTIONS, NOTICE_KIND_LABELS, NOTICE_TOKENS, NoticeToken (+1 more)

### Community 74 - "ReferrerDetailPage.tsx"
Cohesion: 0.08
Nodes (45): Badge(), Combobox(), choose(), onKeyDown(), describeSort(), SortSheet(), PageHeaderProps, PillFilter() (+37 more)

### Community 75 - "anon"
Cohesion: 0.07
Nodes (41): audit_log_immutable(), api.users_list(), api.audit_list(), api.settings_get(), api.settings_update(), api.sms_template_save(), api.sms_templates_list(), api.staff_create() (+33 more)

### Community 76 - "main.tsx"
Cohesion: 0.18
Nodes (8): @fontsource/figtree@^5.3.0, react-dom@^18.3.1, sonner@^2.0.8, @fontsource/figtree, react-dom, sonner, registerAppServiceWorker(), queryClient

### Community 79 - "public.clinics"
Cohesion: 0.12
Nodes (25): api.lookups_get(), api.lookups_update(), api.referrer_history_page(), public.referrer_validate(), api.referral_create_booked(), api.referral_possible_duplicates(), public.referral_clean_input(), public.sms_merge_values() (+17 more)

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
Nodes (18): authorize(), current_staff_id(), guard_profile_change(), make_unique_initials(), on_auth_user_email_changed, permissions, profiles, profiles_email_lower (+10 more)

### Community 85 - "CalendarDateField.tsx"
Cohesion: 0.22
Nodes (7): CalendarDateField(), CalendarDateFieldProps, iso(), WEEKDAYS, todayIso(), maskDateInput(), AppointmentSection()

### Community 88 - "public.registration_domains"
Cohesion: 0.43
Nodes (6): api.registration_domain_add(), api.registration_domain_remove(), api.registration_domains_list(), public.registration_domains, public.registration_refusal(), public.registration_refusal()

### Community 90 - "audit_log"
Cohesion: 0.40
Nodes (5): audit_log, audit_log_at, audit_log_entity, audit_log_no_change, audit_log_no_truncate

### Community 92 - "referrers"
Cohesion: 0.25
Nodes (8): practices, practices_updated_at, referrers, referrers_name, referrers_practice, referrers_primary_clinic, referrers_primary_orthodontist, practices_name_postcode_norm

### Community 96 - "Referral"
Cohesion: 0.29
Nodes (6): graphify, Supabase CLI access, Referral, ReferrerNotification, NoticeEmailDialogProps, PatientDetailsPanelProps

### Community 99 - "Shared components"
Cohesion: 0.17
Nodes (12): Actions: `ui/button.tsx`, Brand: `brand/wordmark.tsx`, Drawer: `features/queue/ReferralDrawer.tsx`, Feedback: `ui/toast.tsx`, Forms: `ui/forms.tsx`, Icons: `ui/icons.tsx`, Navigation and layout: `ui/tabs.tsx`, `ui/page-header.tsx`, `ui/split-view.tsx`, Overlays: `ui/overlays.tsx` (+4 more)

### Community 100 - "pg_temp.dcand"
Cohesion: 0.83
Nodes (3): pg_temp.dcand(), t_dash, t_ids

### Community 101 - "Button"
Cohesion: 0.08
Nodes (50): Button, MobileListControls(), Dialog(), PageHeader(), BROWSER_TAB_PANEL, BROWSER_TAB_STRIP, BROWSER_TAB_TRIGGER, Tabs (+42 more)

### Community 104 - "sections.tsx"
Cohesion: 0.14
Nodes (21): CheckField(), CheckFieldProps, ChoiceGroup(), ChoiceOption, controlClass, describedBy(), FieldShell(), FieldShellProps (+13 more)

### Community 105 - "Shared components inventory"
Cohesion: 0.13
Nodes (16): Components and states, List filter standard (view cards), Server paging, sorting and filtering, Summary cards, pill filters and tabs, Shared components inventory, Actions (Button, IconButton), Brand (Wordmark, Monogram), Conventions (+8 more)

### Community 106 - "ReferralsWorkspace.tsx"
Cohesion: 0.06
Nodes (45): 10.4 Bulk actions (selection and the batch bar), Editing: `ui/inline-edit.tsx`, `ui/batch-selection.tsx`, BatchBar(), BatchBarProps, PageSelectCheckbox(), RowSelectCheckbox(), SelectionApi, SelectionContext (+37 more)

### Community 107 - "imports.ts"
Cohesion: 0.07
Nodes (25): MasterLoadCounts, ChunkSchema, imports, loadMasterPart(), MasterChunkSchema, MasterFinishSchema, matchNames(), retry() (+17 more)

### Community 108 - "ReferralDrawer.tsx"
Cohesion: 0.47
Nodes (5): useReferral(), TodayItem, ReferralDetailViewProps, ReferralDrawer(), ReferralDrawerProps

### Community 109 - "phase3f_master.test.sql"
Cohesion: 0.47
Nodes (4): pg_temp.mid(), pg_temp.mlast(), t_ids, t_mres

### Community 111 - "Turnstile.tsx"
Cohesion: 0.40
Nodes (5): ConsentSection(), loadScript(), Turnstile(), TURNSTILE_SITE_KEY, Window

### Community 114 - "import_rows"
Cohesion: 0.29
Nodes (7): import_rows, import_rows_batch_sheet_row, import_rows_referral, import_rows_row_hash, import_rows_applied_hash, import_rows_batch_key, import_rows_batch_seq

### Community 116 - "phase3e_import.test.sql"
Cohesion: 0.38
Nodes (4): pg_temp.icall(), pg_temp.iid(), t_chunk, t_ids

### Community 124 - "parse-client.ts"
Cohesion: 0.19
Nodes (18): MasterLoad, Practice, Referrer, ReferrerHistory, scope, MasterSummary, ParseOutput, WorkerIn (+10 more)

### Community 128 - "phase3c_batch.test.sql"
Cohesion: 0.43
Nodes (4): pg_temp.mk(), pg_temp.tid(), pg_temp.timed(), t_ids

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
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 838 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **30 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `react` connect `Field` to `queue-model.ts`, `PatientDetailsPanel.tsx`, `ReferrerForm.tsx`, `domain/index.ts`, `cn`, `DashboardPage.tsx`, `auth.tsx`, `icons.tsx`, `AppShell.tsx`, `DoNotContactPage.tsx`, `package.json`, `data/hooks.ts`, `notifyError`, `react`, `ReferralFormPage.tsx`, `dependencies`, `TodayPage.tsx`, `badges.tsx`, `ReferralsWorkspace`, `SmsComposerDialog.tsx`, `forms.tsx`, `NewReferralPage.tsx`, `ReferForm`, `ReferrerDetailPage.tsx`, `main.tsx`, `CalendarDateField.tsx`, `Button`, `sections.tsx`, `ReferralsWorkspace.tsx`, `ReferralDrawer.tsx`, `Turnstile.tsx`?**
  _High betweenness centrality (0.064) - this node is a cross-community bridge._
- **What connects `Actions (Button, IconButton)`, `Brand (Wordmark, Monogram)`, `Conventions` to the rest of the system?**
  _19 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `public.referrals` be split into smaller, more focused modules?**
  _Cohesion score 0.045548654244306416 - nodes in this community are weakly interconnected._
- **Why does `cn()` connect `cn` to `queue-model.ts`, `PatientDetailsPanel.tsx`, `domain/index.ts`, `DashboardPage.tsx`, `parts.tsx`, `icons.tsx`, `AppShell.tsx`, `DoNotContactPage.tsx`, `data/hooks.ts`, `react`, `UiIconName`, `TodayPage.tsx`, `badges.tsx`, `SmsComposerDialog.tsx`, `forms.tsx`, `Field`, `ReferrerDetailPage.tsx`, `Shared components`, `Button`, `ReferralsWorkspace.tsx`?**
  _High betweenness centrality (0.038) - this node is a cross-community bridge._
- **Should `public.referrers` be split into smaller, more focused modules?**
  _Cohesion score 0.05030181086519115 - nodes in this community are weakly interconnected._

### Low-confidence Hints
_AMBIGUOUS edges — the extractor was unsure. Verify before acting on these._

- **What is the exact relationship between `ReferralDrawer` and `Drawer slide-over panel`?**
  _Edge tagged AMBIGUOUS (relation: conceptually_related_to) - confidence is low._
- **What is the exact relationship between `Light colour tokens` and `Brand commitments`?**
  _Edge tagged AMBIGUOUS (relation: conceptually_related_to) - confidence is low._