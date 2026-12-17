/**
 * Supabase adapter: referrals, the contact log and attachments.
 * Each method is one call to a function in the `api` schema (supabase/migrations/0008). The database checks the
 * permission, filters, sorts, pages and counts, and returns finished rows. Results are parsed with zod schemas, so a
 * shape that drifts fails loudly here.
 *
 *  actorId arguments stay in the repository interface. Supabase ignores them: the actor is
 * always the signed in user's own token.
 *
 * Texts are in messages.ts. Imports, the dashboard and the scheduler come later in Phase 3 and 4.
 */
import { z } from 'zod';
import type {
  ContactRepository,
  Page,
  ReferralFilterQuery,
  ReferralQuery,
  BatchResult,
  BatchSelection,
  QueuePage,
  QueueQuery,
  ReferralRepository,
  ReferralRow,
} from '@/data/repository';
import { AttachmentSchema, ContactAttemptSchema, ReferralSchema, SmsMessageSchema } from '@/domain';
import { getSupabase, rpc } from '@/lib/supabase';

const ReferralRowSchema = ReferralSchema.extend({
  referrerName: z.string().nullable(),
  practiceName: z.string().nullable(),
  clinicName: z.string().nullable(),
  orthodontistName: z.string().nullable(),
  ownerInitials: z.string().nullable(),
  // Not returned by every list function, so a missing value reads as no owner.
  ownerId: z.string().nullable().default(null),
});

const ReferralDetailSchema = ReferralSchema.extend({
  ownerId: z.string().nullable().default(null),
  ownerInitials: z.string().nullable().default(null),
});

const QueueRowSchema = z.object({
  key: z.string(),
  bucket: z.enum([
    'urgent', 'to_call', 'sms_book', 'ready', 'sms_failed', 'sms_reply', 'verify', 'coax_due',
    'call_day1', 'call_day14', 'call_final', 'backlog',
  ]),
  reason: z.string(),
  action: z.string(),
  dueAt: z.string().nullable(),
  overdue: z.boolean(),
  step: z.number().nullable(),
  referral: ReferralRowSchema.nullable(),
  latestText: SmsMessageSchema.nullable(),
  ownerId: z.string().nullable(),
  ownerInitials: z.string().nullable(),
});

const QueueCountsSchema = z.object({
  all: z.number(), urgent: z.number(), overdue: z.number(), today: z.number(), replies: z.number(),
  sms_failed: z.number(), to_call: z.number(), upcoming: z.number(), backlog: z.number(), open: z.number(),
});

const QueuePageSchema = z.object({
  items: z.array(QueueRowSchema),
  total: z.number(),
  offset: z.number(),
  limit: z.number(),
  counts: QueueCountsSchema,
  stageCounts: z.record(z.number()),
  ownerCounts: z.record(z.number()).default({}),
  nextDue: z.object({ day: z.string(), count: z.number() }).nullable(),
});

const BatchResultSchema = z.object({
  done: z.number(),
  matched: z.number(),
  skipped: z.array(z.object({ id: z.string(), reason: z.string(), label: z.string() })),
  samples: z.array(z.object({ id: z.string(), label: z.string(), body: z.string(), templateKey: z.string().nullable() })),
  csv: z.string().optional(),
});

const SummarySchema = z.object({
  total: z.number(),
  active: z.number(),
  booked: z.number(),
  toCall: z.number(),
  overdue: z.number(),
  dnc: z.number(),
  statuses: z.record(z.number()).default({}),
  owners: z.record(z.number()).default({}),
});

const ReferralRowListSchema = z.array(ReferralRowSchema);
const ContactListSchema = z.array(ContactAttemptSchema);
const AttachmentListSchema = z.array(AttachmentSchema);
const DeletedSchema = z.object({ storagePaths: z.array(z.string()) });
const RemovedSchema = z.object({ storagePath: z.string() }).nullable();

type RawPage = { items: unknown[]; total: number; offset?: number; limit?: number };

/** The filters the list, summary and export share. Sort and paging are added by the list. */
function filters(q: Omit<ReferralQuery, 'offset' | 'limit' | 'sort'> & { asOf?: string }) {
  return {
    search: q.search,
    statuses: q.statuses,
    currentStep: q.currentStep,
    clinicId: q.clinicId,
    orthodontistId: q.orthodontistId,
    source: q.source,
    steps: q.currentSteps,
    clinicIds: q.clinicIds,
    orthodontistIds: q.orthodontistIds,
    sources: q.sources,
    referrerId: q.referrerId,
    receivedFrom: q.receivedFrom,
    receivedTo: q.receivedTo,
    closedFrom: q.closedFrom,
    closedTo: q.closedTo,
    dueBefore: q.dueBefore,
    assignedTo: q.assignedTo,
    ageGroups: q.ageGroups,
    ownerId: q.ownerId,
    flag: q.flag,
    onlyOpen: q.onlyOpen,
    asOf: q.asOf,
    sort: q.orderBy?.field,
    desc: q.orderBy?.desc,
  };
}

/** The queue query as the server reads it. Shared by the queue page and a batch selected from the queue. */
/** A batch selection as the server reads it. Shared by batch_run and the Coax send plan. */
export function selectionArgs(selection: BatchSelection) {
  return selection.kind === 'ids'
    ? { kind: 'ids', ids: selection.ids }
    : selection.kind === 'queue'
      ? { kind: 'queue', query: queueArgs(selection.query) }
      : { kind: 'referrals', query: filters(selection.query) };
}

function queueArgs(q: QueueQuery) {
  return {
    group: q.group, step: q.step, ownerId: q.ownerId, search: q.search, ageGroups: q.ageGroups, clinicIds: q.clinicIds, receivedMonth: q.receivedMonth, orthodontistIds: q.orthodontistIds, sources: q.sources, urgentOnly: q.urgentOnly, asOf: q.asOf,
    sort: q.orderBy?.field, desc: q.orderBy?.desc, offset: q.offset, limit: q.limit,
  };
}

/** The legacy fixed sorts, for callers that still pass `sort`. `orderBy` wins when both are given. */
function legacySort(sort: ReferralQuery['sort']): { sort?: string; desc?: boolean } {
  if (sort === 'received_asc') return { sort: 'receivedAt', desc: false };
  if (sort === 'next_action_asc') return { sort: 'nextActionAt', desc: false };
  return {};
}

/** Where staff files live. The database only accepts a record for a file that is really here. */
const BUCKET = 'referral-attachments';

export const referrals: ReferralRepository = {
  list: async (query) => {
    const base = filters(query);
    const res = await rpc<RawPage>('referrals_list', {
      p_query: { ...base, ...(query.orderBy ? {} : legacySort(query.sort)), offset: query.offset, limit: query.limit },
    });
    return {
      items: res.items.map((i) => ReferralRowSchema.parse(i) as ReferralRow),
      total: res.total,
      offset: res.offset,
      limit: res.limit,
    } satisfies Page<ReferralRow>;
  },

  // One call returns the rows, the total, every tab count, the stage pill counts and the next day with work.
  queue: async (q: QueueQuery) => QueuePageSchema.parse(await rpc('queue_page', { p_query: queueArgs(q) })) as QueuePage,

  // One call: the server resolves the selection (up to 500), checks the rules for every row and applies them in one
  // transaction. A preview (dryRun) reports the same counts, skipped rows and samples and writes nothing.
  batch: async (request) =>
    BatchResultSchema.parse(
      await rpc('batch_run', {
        p_request: {
          selection: selectionArgs(request.selection),
          params: request.params,
          dryRun: request.dryRun === true,
        },
      }),
    ) as BatchResult,

  summary: async (query: ReferralFilterQuery) => SummarySchema.parse(await rpc('referrals_summary', { p_query: filters(query) })),

  exportCsv: async (query: ReferralFilterQuery) => z.string().parse(await rpc('referrals_export_csv', { p_query: filters(query) })),

  possibleDuplicates: async (id) => ReferralRowListSchema.parse(await rpc('referral_possible_duplicates', { p_id: id })) as ReferralRow[],

  get: async (id) => {
    const res = await rpc<unknown>('referral_get', { p_id: id });
    return res ? ReferralDetailSchema.parse(res) : null;
  },

  create: async (input) => ReferralSchema.parse(await rpc('referral_create', { p_input: input })),

  /**
   * Only the patient and referral detail fields can be patched this way (the screens use it for the flag
   * toggles). Everything else on a referral is owned by the server. The urgent flag needs a reason, so it goes
   * through setUrgent and is never changed here.
   */
  update: async (id, patch) => {
    const { urgent: _urgent, languageSupport: _language, ...flags } = (patch.flags ?? {}) as NonNullable<typeof patch.flags>;
    void _urgent;
    void _language;
    return ReferralSchema.parse(
      await rpc('referral_update_details', {
        p_id: id,
        p_patch: {
          patientFirstName: patch.patientFirstName,
          patientLastName: patch.patientLastName,
          dob: patch.dob,
          phone: patch.phone,
          contactPerson: patch.contactPerson,
          email: patch.email,
          address: patch.address,
          preferredClinicId: patch.preferredClinicId,
          preferredOrthodontistId: patch.preferredOrthodontistId,
          referrerId: patch.referrerId,
          comments: patch.comments,
          flags: patch.flags ? flags : undefined,
        },
      }),
    );
  },

  updateDetails: async (id, patch) => ReferralSchema.parse(await rpc('referral_update_details', { p_id: id, p_patch: patch })),

  changeStatus: async (id, input) => ReferralSchema.parse(await rpc('referral_change_status', { p_id: id, p_input: input })),

  /** The database deletes the record first (and refuses a booked one), then the files it pointed at are removed. */
  deleteReferral: async (id) => {
    const { storagePaths } = DeletedSchema.parse(await rpc('referral_delete', { p_id: id }));
    if (storagePaths.length) await getSupabase().storage.from(BUCKET).remove(storagePaths);
  },

  setLanguage: async (id, language) => ReferralSchema.parse(await rpc('referral_set_language', { p_id: id, p_language: language })),

  setUrgent: async (id, urgent, reason) =>
    ReferralSchema.parse(await rpc('referral_set_urgent', { p_id: id, p_urgent: urgent, p_reason: reason })),

  createBooked: async (input, booking) =>
    ReferralSchema.parse(await rpc('referral_create_booked', { p_input: input, p_booking: booking })),

  setAgeGroupOverride: async (id, ageGroup) =>
    ReferralSchema.parse(await rpc('referral_set_age_group', { p_id: id, p_age: ageGroup })),

  listAttachments: async (referralId) => AttachmentListSchema.parse(await rpc('attachments_list', { p_referral: referralId })),

  /**
   * Uploads the file to Storage first, then records it. If the record is refused the upload is removed again,
   * so a refused file never leaves an orphan behind.
   */
  addAttachment: async (referralId, file) => {
    if (!file.file) throw new Error('Choose a file to attach.');
    const storagePath = `${referralId}/${crypto.randomUUID()}`;
    const storage = getSupabase().storage.from(BUCKET);
    const { error } = await storage.upload(storagePath, file.file, { contentType: file.mimeType, upsert: false });
    if (error) throw new Error('The file could not be uploaded. Check it is a PDF, JPEG or PNG under 50 MB and try again.');
    try {
      return AttachmentSchema.parse(
        await rpc('attachment_add', {
          p_referral: referralId,
          p_file: { fileName: file.fileName, sizeBytes: file.sizeBytes, mimeType: file.mimeType, storagePath },
        }),
      );
    } catch (e) {
      await storage.remove([storagePath]);
      throw e;
    }
  },

  /** Removes the record first (the database checks the right), then the file it pointed at. */
  removeAttachment: async (attachmentId) => {
    const removed = RemovedSchema.parse(await rpc('attachment_remove', { p_id: attachmentId }));
    if (removed) await getSupabase().storage.from(BUCKET).remove([removed.storagePath]);
  },

  /** A link that works for one minute. Storage checks the signed in person's right before it signs. */
  attachmentUrl: async (attachment) => {
    const { data, error } = await getSupabase().storage.from(BUCKET).createSignedUrl(attachment.storagePath, 60);
    if (error || !data) throw new Error('The file could not be opened. Please try again.');
    return data.signedUrl;
  },
};

export const contacts: ContactRepository = {
  list: async (referralId) => ContactListSchema.parse(await rpc('contacts_list', { p_referral: referralId })),
  log: async (input) => ContactAttemptSchema.parse(await rpc('contact_log', { p_input: input })),
};
