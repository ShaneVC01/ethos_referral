/**
 * React Query hooks over the repository. Components use these, never the adapter directly.
 * Writes take actorId explicitly so the audit trail is always attributed.
 * Query keys are exported so feature code can invalidate precisely.
 */
import { keepPreviousData, useMutation, useQuery, useQueries, useQueryClient } from '@tanstack/react-query';
import { useSyncExternalStore } from 'react';
import type { AppSettings, AppUserStatus, Attachment, NewContactAttempt, NewReferral, Practice, ReferrerNotification, StaffRole } from '@/domain';
import { data, type UserQuery, type BatchRequest, type PracticeInput, type ReferralDetailsPatch, type ReferrerInput, type ReferrerPatch, type BookedAtReceipt, type NewAttachment, type NewReferrerNotice, type ChangeStatusInput, type ListImportRowsQuery, type MasterLoad, type MasterLoadProgress, type HistorySortField, type NoticeQuery, type PageQuery, type ReferralQuery, type ReferrerQuery, type SendNowRequest, type SmsQuery, type StageImportRow, type BatchSelection } from './index';

export const queryKeys = {
  referrals: ['referrals'] as const,
  referralList: (q: ReferralQuery) => ['referrals', 'list', q] as const,
  referral: (id: string) => ['referrals', 'detail', id] as const,
  attachments: (id: string) => ['referrals', 'attachments', id] as const,
  contacts: (referralId: string) => ['contacts', referralId] as const,
  sms: ['sms'] as const,
  smsList: (q: SmsQuery) => ['sms', 'list', q] as const,
  smsTemplates: ['sms', 'templates'] as const,
  referrers: ['referrers'] as const,
  referrerSearch: (q: string) => ['referrers', 'search', q] as const,
  referrerList: (q: ReferrerQuery) => ['referrers', 'list', q] as const,
  referrer: (id: string) => ['referrers', 'detail', id] as const,
  referrerHistory: (id: string) => ['referrers', 'history', id] as const,
  referrerReferrals: (id: string) => ['referrers', 'referrals', id] as const,
  notifications: (referrerId?: string) => ['referrers', 'notifications', referrerId ?? 'all'] as const,
  lookups: ['lookups'] as const,
  coaxLocations: ['coax-locations'] as const,
  staff: ['staff'] as const,
  users: ['users'] as const,
  userList: (q: UserQuery) => ['users', 'list', q] as const,
  roles: ['users', 'roles'] as const,
  rolesMatrix: ['users', 'roles', 'matrix'] as const,
  registrationDomains: ['users', 'registration-domains'] as const,
  imports: ['imports'] as const,
  importRows: (q: ListImportRowsQuery) => ['imports', 'rows', q] as const,
  settings: ['settings'] as const,
  audit: (entityId?: string) => ['audit', entityId ?? 'all'] as const,
  referralNotices: (referralId: string) => ['referrers', 'notifications', 'referral', referralId] as const,
};

/*
 * The clock the pages use for "today" and overdue labels. It ticks once a minute and keeps the same Date object between
 * ticks, so a page that puts it in a query key or a memo does not refetch on every render.
 */
let clockNow = new Date();
const clockListeners = new Set<() => void>();
let clockTimer: ReturnType<typeof setInterval> | undefined;

function subscribeClock(cb: () => void): () => void {
  clockListeners.add(cb);
  if (clockTimer === undefined) {
    clockTimer = setInterval(() => {
      clockNow = new Date();
      clockListeners.forEach((l) => l());
    }, 60_000);
  }
  return () => {
    clockListeners.delete(cb);
    if (clockListeners.size === 0 && clockTimer !== undefined) {
      clearInterval(clockTimer);
      clockTimer = undefined;
    }
  };
}

/** The current time, refreshed every minute. Use for queue "today" and overdue labels. */
export function useNow(): Date {
  return useSyncExternalStore(subscribeClock, () => clockNow, () => clockNow);
}

/* ---------- reads ---------- */

export function useLookups() {
  return useQuery({ queryKey: queryKeys.lookups, queryFn: () => data.lookups.get(), staleTime: Infinity });
}

/** One server page of synced Coax locations. */
export function useCoaxLocations(query: PageQuery) {
  return useQuery({
    queryKey: [...queryKeys.coaxLocations, query] as const,
    queryFn: () => data.lookups.coaxLocations(query),
    placeholderData: keepPreviousData,
  });
}

/** Confirms or clears the clinic of one Coax location. */
export function useConfirmCoaxLocation() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (vars: { coaxLocationId: string; clinicId: string | null; actorId: string }) =>
      data.lookups.confirmCoaxLocation({ coaxLocationId: vars.coaxLocationId, clinicId: vars.clinicId }, vars.actorId),
    onSuccess: () => qc.invalidateQueries({ queryKey: queryKeys.coaxLocations }),
  });
}

export function useStaff() {
  return useQuery({ queryKey: queryKeys.staff, queryFn: () => data.staff.list(), staleTime: 60_000 });
}

/** Logins for Settings, Users and roles. The server refuses anyone without users.manage. */
export function useUsers(query: UserQuery, enabled = true) {
  return useQuery({
    queryKey: queryKeys.userList(query),
    queryFn: () => data.users.list(query),
    placeholderData: keepPreviousData,
    enabled,
  });
}

export function useRoles(enabled = true) {
  return useQuery({ queryKey: queryKeys.roles, queryFn: () => data.users.roles(), staleTime: 5 * 60_000, enabled });
}

/** The role by permission grid for Settings, Roles and permissions. The server refuses anyone without roles.manage. */
export function useRolesMatrix(enabled = true) {
  return useQuery({ queryKey: queryKeys.rolesMatrix, queryFn: () => data.users.rolesMatrix(), enabled });
}

/**
 * Work that other people change while you watch it: the queue, the inbox, the bell and an open referral. These refetch every
 * 30 seconds (paused while the tab is hidden) and when the tab is focused again. Everything else keeps the app default, so a
 * form someone is filling in is never replaced under them. Writes still refresh what they touch straight away.
 */
export const LIVE = { refetchInterval: 30_000, refetchOnWindowFocus: true } as const;

export function useReferrals(query: ReferralQuery) {
  return useQuery({
    queryKey: queryKeys.referralList(query),
    queryFn: () => data.referrals.list(query),
    placeholderData: keepPreviousData,
    ...LIVE,
  });
}

export function useReferral(id: string | undefined) {
  return useQuery({
    queryKey: queryKeys.referral(id ?? ''),
    queryFn: () => data.referrals.get(id ?? ''),
    enabled: !!id,
    ...LIVE,
  });
}

export function useAttachments(referralId: string | undefined) {
  return useQuery({
    queryKey: queryKeys.attachments(referralId ?? ''),
    queryFn: () => data.referrals.listAttachments(referralId ?? ''),
    enabled: !!referralId,
  });
}

export function useContacts(referralId: string | undefined) {
  return useQuery({
    queryKey: queryKeys.contacts(referralId ?? ''),
    queryFn: () => data.contacts.list(referralId ?? ''),
    enabled: !!referralId,
    ...LIVE,
  });
}

export function useSmsMessages(query: SmsQuery, enabled = true) {
  return useQuery({ queryKey: queryKeys.smsList(query), queryFn: () => data.sms.list(query), placeholderData: keepPreviousData, enabled, ...LIVE });
}

export function useSmsTemplates() {
  return useQuery({ queryKey: queryKeys.smsTemplates, queryFn: () => data.sms.templates(), staleTime: Infinity });
}

export function useReferrerSearch(q: string, enabled = true) {
  return useQuery({
    queryKey: queryKeys.referrerSearch(q),
    queryFn: () => data.referrers.search(q, 20),
    enabled: enabled && q.trim().length >= 2,
    placeholderData: keepPreviousData,
  });
}

export function useReferrers(query: ReferrerQuery) {
  return useQuery({
    queryKey: queryKeys.referrerList(query),
    queryFn: () => data.referrers.list(query),
    placeholderData: keepPreviousData,
  });
}

export function useReferrer(id: string | undefined) {
  return useQuery({
    queryKey: queryKeys.referrer(id ?? ''),
    queryFn: () => data.referrers.get(id ?? ''),
    enabled: !!id,
  });
}

/** One server page of a referrer's Edge history. Sorted and paged on the server. */
export function useReferrerHistoryPage(id: string | undefined, query: PageQuery<HistorySortField>) {
  return useQuery({
    queryKey: [...queryKeys.referrerHistory(id ?? ''), 'page', query] as const,
    queryFn: () => data.referrers.historyPage(id ?? '', query),
    enabled: !!id,
    placeholderData: keepPreviousData,
  });
}

/** One server page of referrer notices. Filters, search and sort run on the server. */
/** FY25 and FY26 Edge counts for a referrer profile (server aggregate). */
export function useReferrerHistoryStats(id: string | undefined) {
  return useQuery({
    queryKey: ['referrers', 'historyStats', id ?? ''] as const,
    queryFn: () => data.referrers.historyStats(id ?? ''),
    enabled: !!id,
  });
}

export function useNoticesPage(query: NoticeQuery) {
  return useQuery({
    queryKey: ['referrers', 'notifications', 'page', query] as const,
    queryFn: () => data.referrers.noticesPage(query),
    placeholderData: keepPreviousData,
  });
}

/** Distinct professional types for the referrer filter, from the server (not from a page of rows). */
export function useReferrerTypes() {
  return useQuery({ queryKey: ['referrers', 'types'] as const, queryFn: () => data.referrers.types(), staleTime: 5 * 60_000 });
}

export function useReferrerNotifications(referrerId?: string, status?: ReferrerNotification['status'], enabled = true) {
  return useQuery({
    queryKey: [...queryKeys.notifications(referrerId), status ?? 'any'] as const,
    queryFn: () => data.referrers.listNotifications({ referrerId, status }),
    enabled,
  });
}

export function useSettings() {
  return useQuery({ queryKey: queryKeys.settings, queryFn: () => data.settings.get(), staleTime: 60_000 });
}

export function useImportBatches() {
  return useQuery({ queryKey: queryKeys.imports, queryFn: () => data.imports.listBatches() });
}

export function useImportRows(query: ListImportRowsQuery | undefined) {
  return useQuery({
    queryKey: queryKeys.importRows(query ?? { batchId: '' }),
    queryFn: () => data.imports.listRows(query ?? { batchId: '' }),
    enabled: !!query?.batchId,
    placeholderData: keepPreviousData,
  });
}

export function useAudit(entityId?: string) {
  return useQuery({
    queryKey: queryKeys.audit(entityId),
    queryFn: () => data.audit.list({ entityId, limit: 100 }),
    // The timeline of an open referral. The all activity list is not polled.
    ...(entityId ? LIVE : {}),
  });
}

/** Referrals whose patient name or phone matches a search, for duplicate checks. Empty search does not run. */
export function useReferralMatches(search: string, enabled = true, limit = 50) {
  const q = search.trim();
  return useQuery({
    queryKey: ['referrals', 'matches', q, limit] as const,
    queryFn: () => data.referrals.list({ search: q, limit }),
    enabled: enabled && q.length > 0,
    placeholderData: keepPreviousData,
  });
}

/** One practice record (name, suburb). Cached, so a virtualised list only fetches the rows it shows. */
export function usePractice(id: string | null | undefined) {
  return useQuery({
    queryKey: ['referrers', 'practice', id ?? ''] as const,
    queryFn: () => data.referrers.practice(id ?? ''),
    enabled: !!id,
    staleTime: Infinity,
  });
}

/** Practices for a short list of ids (typeahead options). Returns a map keyed by practice id. */
export function usePracticeMap(ids: Array<string | null | undefined>): Map<string, Practice> {
  const unique = [...new Set(ids.filter((x): x is string => !!x))];
  const results = useQueries({
    queries: unique.map((id) => ({
      queryKey: ['referrers', 'practice', id] as const,
      queryFn: () => data.referrers.practice(id),
      staleTime: Infinity,
    })),
  });
  const map = new Map<string, Practice>();
  results.forEach((r, i) => {
    const id = unique[i];
    if (r.data && id) map.set(id, r.data);
  });
  return map;
}

/* ---------- writes ---------- */

/** Invalidate everything a referral change can touch: lists, detail, contacts, audit and referrer stats. */
function useInvalidateReferralWorld() {
  const qc = useQueryClient();
  return () =>
    Promise.all([
      qc.invalidateQueries({ queryKey: queryKeys.referrals }),
      qc.invalidateQueries({ queryKey: ['contacts'] }),
      qc.invalidateQueries({ queryKey: ['audit'] }),
      qc.invalidateQueries({ queryKey: queryKeys.referrers }),
    ]);
}

export function useCreateReferral() {
  const invalidate = useInvalidateReferralWorld();
  return useMutation({
    mutationFn: (vars: { input: NewReferral; actorId: string }) => data.referrals.create(vars.input, vars.actorId),
    onSuccess: invalidate,
  });
}

export function useUpdateReferral() {
  const invalidate = useInvalidateReferralWorld();
  return useMutation({
    mutationFn: (vars: { id: string; patch: Partial<NewReferral>; actorId: string }) =>
      data.referrals.update(vars.id, vars.patch, vars.actorId),
    onSuccess: invalidate,
  });
}

export function useChangeStatus() {
  const invalidate = useInvalidateReferralWorld();
  return useMutation({
    mutationFn: (vars: { id: string; input: ChangeStatusInput; actorId: string }) =>
      data.referrals.changeStatus(vars.id, vars.input, vars.actorId),
    onSuccess: invalidate,
  });
}

export function useDeleteReferral() {
  const invalidate = useInvalidateReferralWorld();
  return useMutation({
    mutationFn: (vars: { id: string; actorId: string }) => data.referrals.deleteReferral(vars.id, vars.actorId),
    onSuccess: invalidate,
  });
}

export function useSetAgeGroupOverride() {
  const invalidate = useInvalidateReferralWorld();
  return useMutation({
    mutationFn: (vars: { id: string; ageGroup: 'A' | 'Y' | 'C' | null; actorId: string }) =>
      data.referrals.setAgeGroupOverride(vars.id, vars.ageGroup, vars.actorId),
    onSuccess: invalidate,
  });
}

export function useAddAttachment() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (vars: { referralId: string; file: NewAttachment; actorId: string }) =>
      data.referrals.addAttachment(vars.referralId, vars.file, vars.actorId),
    onSuccess: (_result, vars) => qc.invalidateQueries({ queryKey: queryKeys.attachments(vars.referralId) }),
  });
}

/** Gets a short lived link for an attachment. Resolves to null when there is no file to open. */
export function useAttachmentLink() {
  return useMutation({ mutationFn: (attachment: Attachment) => data.referrals.attachmentUrl(attachment) });
}

export function useRemoveAttachment() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (vars: { attachmentId: string; referralId: string; actorId: string }) =>
      data.referrals.removeAttachment(vars.attachmentId, vars.actorId),
    onSuccess: (_result, vars) => qc.invalidateQueries({ queryKey: queryKeys.attachments(vars.referralId) }),
  });
}

export function useLogContact() {
  const invalidate = useInvalidateReferralWorld();
  return useMutation({
    mutationFn: (vars: { input: NewContactAttempt; actorId: string }) => data.contacts.log(vars.input, vars.actorId),
    onSuccess: invalidate,
  });
}

/** Sends one text now and waits for Coax. Refreshes the queue, contacts and texts whatever the outcome, so a failed or unknown text shows. */
export function useSendNow() {
  const qc = useQueryClient();
  const invalidate = useInvalidateReferralWorld();
  return useMutation({
    mutationFn: (request: SendNowRequest) => data.sms.sendNow(request),
    onSettled: () => Promise.all([invalidate(), qc.invalidateQueries({ queryKey: queryKeys.sms })]),
  });
}

/** The due Coax texts in a selection, and the rows skipped with a reason. Sends nothing. */
export function useDuePlan() {
  return useMutation({ mutationFn: (selection: BatchSelection) => data.sms.duePlan(selection) });
}

export function useResendSms() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (vars: { messageId: string; correctedPhone: string | null; actorId: string }) =>
      data.sms.resend(vars.messageId, vars.correctedPhone, vars.actorId),
    onSuccess: () => qc.invalidateQueries({ queryKey: queryKeys.sms }),
  });
}

export function useResolveSmsReview() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (vars: { messageId: string; actorId: string }) => data.sms.resolveReview(vars.messageId, vars.actorId),
    onSuccess: () => qc.invalidateQueries({ queryKey: queryKeys.sms }),
  });
}

/** Flags replies read for everyone. Quiet: a failure only means the reply still shows as unread. */
export function useMarkSmsRead() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (ids: string[]) => data.sms.markRead(ids),
    onSuccess: (changed) => {
      if (changed > 0) void qc.invalidateQueries({ queryKey: queryKeys.sms });
    },
  });
}

export function useLinkInbound() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (vars: { messageId: string; referralId: string; actorId: string }) =>
      data.sms.linkInbound(vars.messageId, vars.referralId, vars.actorId),
    onSuccess: () => qc.invalidateQueries({ queryKey: queryKeys.sms }),
  });
}

export function useStageImport() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (vars: { fileName: string; rows: StageImportRow[]; actorId: string }) =>
      data.imports.stage(vars.fileName, vars.rows, vars.actorId),
    onSuccess: () => qc.invalidateQueries({ queryKey: queryKeys.imports }),
  });
}

export function useCommitImport() {
  const qc = useQueryClient();
  const invalidate = useInvalidateReferralWorld();
  return useMutation({
    mutationFn: (vars: { batchId: string; actorId: string }) => data.imports.commit(vars.batchId, vars.actorId),
    onSuccess: async () => {
      await qc.invalidateQueries({ queryKey: queryKeys.imports });
      await invalidate();
    },
  });
}

export function useCommitMaster() {
  const qc = useQueryClient();
  const invalidate = useInvalidateReferralWorld();
  return useMutation({
    mutationFn: (vars: { load: MasterLoad; onProgress?: (p: MasterLoadProgress) => void }) => data.imports.commitMaster(vars.load, vars.onProgress),
    onSuccess: async () => {
      await qc.invalidateQueries({ queryKey: queryKeys.imports });
      await invalidate();
    },
  });
}

export function useLinkReferrers() {
  const qc = useQueryClient();
  const invalidate = useInvalidateReferralWorld();
  return useMutation({
    mutationFn: () => data.imports.linkReferrers(),
    onSuccess: async () => {
      await qc.invalidateQueries({ queryKey: ['audit'] });
      await invalidate();
    },
  });
}

export function useRollbackImport() {
  const qc = useQueryClient();
  const invalidate = useInvalidateReferralWorld();
  return useMutation({
    mutationFn: (vars: { batchId: string; actorId: string }) => data.imports.rollback(vars.batchId, vars.actorId),
    onSuccess: async () => {
      await qc.invalidateQueries({ queryKey: queryKeys.imports });
      await invalidate();
    },
  });
}

export function useUpdateSettings() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (vars: { patch: Partial<Omit<AppSettings, 'id'>>; actorId: string }) => data.settings.update(vars.patch, vars.actorId),
    onSuccess: () => qc.invalidateQueries({ queryKey: queryKeys.settings }),
  });
}

/** User changes take effect on the server at once. The actor is the caller's own token, so no actorId is passed. */
export function useSetUserRole() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (vars: { userId: string; role: StaffRole }) => data.users.setRole(vars.userId, vars.role),
    onSuccess: () => qc.invalidateQueries({ queryKey: queryKeys.users }),
  });
}

/** Domains that may register, for Settings, Users. The server refuses anyone without users.manage. */
export function useRegistrationDomains(enabled = true) {
  return useQuery({ queryKey: queryKeys.registrationDomains, queryFn: () => data.users.registrationDomains(), enabled });
}

export function useAddRegistrationDomain() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (domain: string) => data.users.addRegistrationDomain(domain),
    onSuccess: () => qc.invalidateQueries({ queryKey: queryKeys.registrationDomains }),
  });
}

export function useRemoveRegistrationDomain() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (domain: string) => data.users.removeRegistrationDomain(domain),
    onSuccess: () => qc.invalidateQueries({ queryKey: queryKeys.registrationDomains }),
  });
}

export function useSetRolePermissions() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (vars: { role: StaffRole; permissions: string[] }) => data.users.setRolePermissions(vars.role, vars.permissions),
    // Refetch the grid and the role list (counts). Users are included because the key is shared.
    onSuccess: () => qc.invalidateQueries({ queryKey: queryKeys.users }),
  });
}

/** People and the staff list (pickers, queue owners, import mapping) are one table now, so both caches refresh. */
function useRefreshPeople() {
  const qc = useQueryClient();
  return () => Promise.all([qc.invalidateQueries({ queryKey: queryKeys.users }), qc.invalidateQueries({ queryKey: queryKeys.staff }), qc.invalidateQueries({ queryKey: queryKeys.lookups })]);
}

export function useSetUserStatus() {
  const refresh = useRefreshPeople();
  return useMutation({
    mutationFn: (vars: { userId: string; status: AppUserStatus }) => data.users.setStatus(vars.userId, vars.status),
    onSuccess: refresh,
  });
}

/** Open referrals assigned to a person, asked when the delete dialog opens. Never cached: it must be current. */
export function useUserDeleteCheck(userId: string | null) {
  return useQuery({
    queryKey: [...queryKeys.users, 'deleteCheck', userId] as const,
    queryFn: () => data.users.deleteCheck(userId as string),
    enabled: !!userId,
    gcTime: 0,
  });
}

export function useDeleteUser() {
  const refresh = useRefreshPeople();
  return useMutation({ mutationFn: (userId: string) => data.users.delete(userId), onSuccess: refresh });
}

export function useCreateUser() {
  const refresh = useRefreshPeople();
  return useMutation({
    mutationFn: (vars: Parameters<typeof data.users.create>[0]) => data.users.create(vars),
    onSuccess: refresh,
  });
}

export function useUpdateUser() {
  const refresh = useRefreshPeople();
  return useMutation({
    mutationFn: (vars: { id: string; patch: Parameters<typeof data.users.update>[1] }) => data.users.update(vars.id, vars.patch),
    onSuccess: refresh,
  });
}

export function useUpdateNotification() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (vars: { id: string; status: 'sent' | 'dismissed'; actorId: string; email?: { subject: string; body: string } | null }) =>
      data.referrers.updateNotification(vars.id, vars.status, vars.actorId, vars.email ?? null),
    onSuccess: () => qc.invalidateQueries({ queryKey: queryKeys.referrers }),
  });
}

export function useCreateNotification() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (vars: { input: NewReferrerNotice; actorId: string }) => data.referrers.createNotification(vars.input, vars.actorId),
    onSuccess: () => Promise.all([qc.invalidateQueries({ queryKey: queryKeys.referrers }), qc.invalidateQueries({ queryKey: ['audit'] })]),
  });
}

/** Notices for one referral, for the referral detail. */
export function useReferralNotices(referralId: string | undefined) {
  return useQuery({
    queryKey: queryKeys.referralNotices(referralId ?? ''),
    queryFn: () => data.referrers.listNotifications({ referralId }),
    enabled: !!referralId,
  });
}

export function useSetUrgent() {
  const invalidate = useInvalidateReferralWorld();
  return useMutation({
    mutationFn: (vars: { id: string; urgent: boolean; reason: string; actorId: string }) => data.referrals.setUrgent(vars.id, vars.urgent, vars.reason, vars.actorId),
    onSuccess: invalidate,
  });
}

export function useSetLanguage() {
  const invalidate = useInvalidateReferralWorld();
  return useMutation({
    mutationFn: (vars: { id: string; language: string; actorId: string }) => data.referrals.setLanguage(vars.id, vars.language, vars.actorId),
    onSuccess: invalidate,
  });
}

export function useCreateBooked() {
  const invalidate = useInvalidateReferralWorld();
  return useMutation({
    mutationFn: (vars: { input: NewReferral; booking: BookedAtReceipt; actorId: string }) => data.referrals.createBooked(vars.input, vars.booking, vars.actorId),
    onSuccess: invalidate,
  });
}

/* ---------- detail edits, referrer and practice maintenance, batch actions ---------- */

export function useUpdateReferralDetails() {
  const invalidate = useInvalidateReferralWorld();
  return useMutation({
    mutationFn: (vars: { id: string; patch: ReferralDetailsPatch; actorId: string }) => data.referrals.updateDetails(vars.id, vars.patch, vars.actorId),
    onSuccess: invalidate,
  });
}

/** Batch action over a selection. Invalidates the queue, lists, counts and contacts when rows change (not on a dry run). */
export function useBatchReferrals() {
  const invalidate = useInvalidateReferralWorld();
  return useMutation({
    mutationFn: (vars: { request: BatchRequest; actorId: string }) => data.referrals.batch(vars.request, vars.actorId),
    onSuccess: (_result, vars) => (vars.request.dryRun ? undefined : invalidate()),
  });
}

export function useCreateReferrer() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (vars: { input: ReferrerInput; actorId: string }) => data.referrers.create(vars.input, vars.actorId),
    onSuccess: () => qc.invalidateQueries({ queryKey: queryKeys.referrers }),
  });
}

export function useUpdateReferrer() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (vars: { id: string; patch: ReferrerPatch; actorId: string }) => data.referrers.update(vars.id, vars.patch, vars.actorId),
    onSuccess: () => qc.invalidateQueries({ queryKey: queryKeys.referrers }),
  });
}

export function useCreatePractice() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (vars: { input: PracticeInput; actorId: string }) => data.referrers.createPractice(vars.input, vars.actorId),
    onSuccess: () => qc.invalidateQueries({ queryKey: queryKeys.referrers }),
  });
}

export function useUpdatePractice() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (vars: { id: string; patch: Partial<PracticeInput>; actorId: string }) => data.referrers.updatePractice(vars.id, vars.patch, vars.actorId),
    onSuccess: () => qc.invalidateQueries({ queryKey: queryKeys.referrers }),
  });
}

/** Practice typeahead. Only runs with two or more characters. */
export function usePracticeSearch(q: string) {
  const term = q.trim();
  return useQuery({
    queryKey: ['referrers', 'practiceSearch', term] as const,
    queryFn: () => data.referrers.searchPractices(term, 20),
    enabled: term.length >= 2,
    placeholderData: keepPreviousData,
  });
}

/** Dry run of a batch: eligible count, rendered samples and skipped rows, with nothing written. */
export function useBatchPreview(request: BatchRequest | null, actorId: string) {
  return useQuery({
    queryKey: ['referrals', 'batchPreview', request, actorId] as const,
    queryFn: () => data.referrals.batch({ ...(request as BatchRequest), dryRun: true }, actorId),
    enabled: !!request,
    placeholderData: keepPreviousData,
  });
}
