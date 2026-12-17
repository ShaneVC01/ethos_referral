/**
 * Repository contract. The UI talks only to this interface (through data/hooks.ts).
 * The adapter is data/supabase: every method is one call to the Supabase project.
 *
 * Rules every adapter must follow:
 *  - All methods are async.
 *  - Writes take `actorId` (staff id) so the adapter can write the audit log.
 *  - Adapters own server-side fields: id, referenceNumber, ageGroup derivation, dedupeKey,
 *    nextActionAt, currentStep, status transitions, audit entries and timestamps.
 *  - Lists are paged on the server (PAGE_SIZE 100, max SERVER_MAX_ROWS 1000 per call) and return { items, total }.
 *    Filters, search and sort are query inputs, applied by the server before paging. Never filter a page on the client.
 *  - Return null (not throw) for a missing single record. Throw Error with a plain-language message for rule violations.
 */
import type {
  AppSettings,
  AppUser,
  AppUserStatus,
  Attachment,
  AuditEntry,
  CadenceStep,
  ClosedReason,
  ContactAttempt,
  ContactChannel,
  ContactOutcome,
  Clinic,
  ClinicAlias,
  DashboardOverview,
  ImportBatch,
  LinkReferrersResult,
  ImportResult,
  ImportRow,
  NewContactAttempt,
  NewReferral,
  Orthodontist,
  OrthoAlias,
  Practice,
  Referral,
  ReferralFlags,
  ReferralSource,
  ReferralStatus,
  Referrer,
  ReferrerHistory,
  ReferrerNotification,
  RoleInfo,
  RolesMatrix,
  RosterEntry,
  StaffRole,
  SmsMessage,
  SmsTemplate,
  Staff,
  SmsDirection,
  SmsStatus,
} from '@/domain';
import type { MasterSource, MasterSourceHistory } from '@/import/types';
import type { TodayItem } from '@/features/queue/queue-model';

/* ---------- Paging, sorting and search: always on the server ----------
 * Every list is paged by the server. The client never downloads a whole table and never filters,
 * sorts or searches the rows it happens to hold: each change of filter, search, sort or page is a
 * new server query. In Supabase this maps to an RPC / Edge Function using ORDER BY + LIMIT/OFFSET
 * (or keyset) with `count: 'exact'`. PostgREST caps a response at 1000 rows (db-max-rows), so
 * SERVER_MAX_ROWS mirrors that cap. The database enforces it.
 */

/** Default and standard page size for every list in the app. */
export const PAGE_SIZE = 100;
/** Hard cap on rows returned by one server call (Supabase default max rows). */
export const SERVER_MAX_ROWS = 1000;

/** Server sort: a named sort field and direction. Field names are listed per entity below. */
export interface SortSpec<F extends string = string> {
  field: F;
  desc: boolean;
}

/** Common paging inputs. offset defaults to 0, limit to PAGE_SIZE, capped at SERVER_MAX_ROWS. */
export interface PageQuery<F extends string = string> {
  offset?: number;
  limit?: number;
  orderBy?: SortSpec<F>;
}

export interface Page<T> {
  items: T[];
  /** Total rows matching the query across all pages (exact count). */
  total: number;
  /** Echo of the offset and limit the server applied (limit after capping). */
  offset?: number;
  limit?: number;
}

/** Sortable fields the server supports per list. Column `meta.sortField` must be one of these. */
export type ReferralSortField =
  | 'receivedAt'
  | 'patient'
  | 'ageGroup'
  | 'clinic'
  | 'orthodontist'
  | 'referrer'
  | 'source'
  | 'status'
  | 'currentStep'
  | 'nextActionAt'
  | 'assignedTo'
  | 'reference'
  | 'closedAt';
export type ReferrerSortField = 'name' | 'type' | 'practice' | 'suburb' | 'segment' | 'conversion' | 'totalReferrals' | 'lastReferral';
export type SmsSortField = 'createdAt' | 'patient' | 'status' | 'direction' | 'reference' | 'body';
export type NoticeSortField = 'createdAt' | 'referrer' | 'patient' | 'type' | 'status' | 'createdBy';
export type HistorySortField = 'receivedOn' | 'clinic' | 'orthodontist' | 'booked';
export type ImportRowSortField = 'sheet' | 'rowNumber' | 'result' | 'reason' | 'patient';

/*
 * List rows carry the display labels the server joins in (patient, referrer, practice, clinic names),
 * so a page never has to download other tables to show names. Each extends its entity, so code that
 * takes the entity still accepts a row.
 */
export interface ReferralRow extends Referral {
  referrerName: string | null;
  practiceName: string | null;
  clinicName: string | null;
  orthodontistName: string | null;
  ownerInitials: string | null;
  /** The assigned person, or the person who logged the latest contact. */
  ownerId: string | null;
}
/** One referral with its owner, as the detail screens read it. */
export type ReferralDetail = Referral & { ownerId: string | null; ownerInitials: string | null };
export interface ReferrerRow extends Referrer {
  practiceName: string | null;
  suburb: string | null;
  conversionRate: number | null;
}
export interface SmsRow extends SmsMessage {
  patientName: string | null;
  referenceNumber: string | null;
  /** Inbound reply that asks to book (worked out on the server, so the Inbox tabs page correctly). */
  bookingRequest: boolean;
  /** When the first person read this reply. Null while it is unread. Read for everyone once one person reads it. */
  readAt: string | null;
}
export interface NoticeRow extends ReferrerNotification {
  referrerName: string | null;
  referrerEmail: string | null;
  practiceName: string | null;
  patientName: string | null;
  referenceNumber: string | null;
  createdByName: string | null;
}

/* ---------- Referrals ---------- */

export type ReferralSort = 'received_desc' | 'received_asc' | 'next_action_asc';

export interface ReferralQuery {
  /** Matches patient name, reference number, phone digits, referrer name. Case and accent insensitive. */
  search?: string;
  statuses?: ReferralStatus[];
  /** Exact currentStep (0 to 4). */
  currentStep?: number;
  clinicId?: string;
  orthodontistId?: string;
  source?: ReferralSource;
  /** Several values at once: a referral matches any of them. Empty or missing means no filter. They win over the single keys above. */
  currentSteps?: number[];
  clinicIds?: string[];
  orthodontistIds?: string[];
  sources?: ReferralSource[];
  referrerId?: string;
  receivedFrom?: string; // YYYY-MM-DD, clinic calendar
  receivedTo?: string; // YYYY-MM-DD, inclusive
  /** Day the referral was closed, clinic calendar. Referrals with no closed date never match. */
  closedFrom?: string; // YYYY-MM-DD
  closedTo?: string; // YYYY-MM-DD, inclusive
  /** Only referrals whose nextActionAt is before this ISO datetime (overdue filter uses now). */
  dueBefore?: string;
  assignedTo?: string;
  /** Ages: Adult, Youth, Child, or 'none' for not set. A referral matches any of them. */
  ageGroups?: Array<'A' | 'Y' | 'C' | 'none'>;
  /** The owner: the assigned person, or when nobody is assigned the person who logged the latest contact. */
  ownerId?: string;
  flag?: keyof ReferralFlags;
  /** True = only referrals with no status set beyond New. Used by the "no status" KPI. */
  onlyOpen?: boolean;
  /** Legacy fixed sorts. Prefer orderBy, which wins when both are given. */
  sort?: ReferralSort;
  orderBy?: SortSpec<ReferralSortField>;
  offset?: number;
  limit?: number;
}

export interface ChangeStatusInput {
  status: ReferralStatus;
  /** Required for do_not_contact, declined and returned-to-referrer. Stored on the audit entry. */
  reason?: string;
  /** Required when status becomes booked. Edge stays the system of record. */
  edgePatientId?: string;
  bookedAt?: string; // ISO datetime, defaults to now when status becomes booked
  /** Set true with status unsuccessful or declined when the referral goes back to the referrer. */
  returnToReferrer?: boolean;
  /** Set true to create a referrer notice for declined, do not contact or unsuccessful closes. The dialog default is on. */
  notifyReferrer?: boolean;
}

/** Patient and referral detail fields that can be edited inline. Owned fields (ids, status, cadence) are not here. */
export interface ReferralDetailsPatch {
  patientFirstName?: string;
  patientLastName?: string;
  /** YYYY-MM-DD. Changing the DOB recalculates ageGroup unless it is overridden. */
  dob?: string | null;
  /** Changing the phone also updates the dedupe key, and future texts go to the new number. */
  phone?: string | null;
  contactPerson?: string | null;
  email?: string | null;
  address?: string | null;
  preferredClinicId?: string | null;
  preferredOrthodontistId?: string | null;
  /** Referrer Master ID, or null for no referrer. */
  referrerId?: string | null;
  comments?: string | null;
  /** Urgent and language support are not set here: they need a reason or a language, so they go through setUrgent and setLanguage. */
  flags?: Partial<Omit<ReferralFlags, 'urgent' | 'languageSupport'>>;
}

/** Selection for a batch action: explicit ids, or the same query the list is showing (every match, not only the page). */
export type BatchSelection =
  | { kind: 'ids'; ids: string[] }
  | { kind: 'queue'; query: QueueQuery }
  | { kind: 'referrals'; query: ReferralFilterQuery };

/** Outcomes a batch may log. Booking outcomes need an Edge ID and a person, so they are never batched. */
export type BatchOutcome = 'lm_coax_sent' | 'coax_sent' | 'spoke_pt_parent' | 'emailed';

/** Batch actions on referrals. Each one applies the same rules and audit entries as its single action. */
export type BatchParams =
  | { action: 'log_outcome'; outcome: BatchOutcome; notes?: string | null; sendSms?: boolean }
  | { action: 'assign_owner'; staffId: string | null }
  | { action: 'to_call_us' }
  | {
      action: 'close_unsuccessful';
      notifyReferrer: boolean;
      /** Recorded on each audit entry, for example "Spreadsheet backlog: Not wanted". */
      reason?: string | null;
      /** Backlog only: close without the cadence finishing. Default false: only rows whose cadence is finished close. */
      beforeFinal?: boolean;
    }
  | { action: 'export_csv' };

export interface BatchRequest {
  selection: BatchSelection;
  params: BatchParams;
  /** true returns the eligible count, rendered samples and skipped rows without writing anything. */
  dryRun?: boolean;
}

export interface BatchSkip {
  id: string;
  /** Plain-language reason, for example "Do not contact" or "No mobile number on file". */
  reason: string;
  /** Patient label for the skipped list, no contact details. */
  label: string;
}

export interface BatchSample {
  id: string;
  label: string;
  /** Rendered text for each sample, the Coax step for each sample. */
  body: string;
  templateKey: string | null;
}

export interface BatchResult {
  /** Rows changed (or, for a dry run, rows that would change). */
  done: number;
  /** Rows matched by the selection. */
  matched: number;
  skipped: BatchSkip[];
  samples: BatchSample[];
  /** export_csv only. */
  csv?: string;
}

/** Most rows one batch may touch. Larger selections are refused with a plain-language message. */
export const BATCH_MAX_ROWS = 500;

/** Booking details for a consult already booked when the referral was received. */
export interface BookedAtReceipt {
  edgePatientId: string;
  /** Appointment date, YYYY-MM-DD, clinic calendar. */
  appointmentDate: string;
  /** Who booked it, for example "Call centre" or a staff name. */
  bookedBy: string;
  /** The consult is with a different orthodontist from the one referred. Adds a note and a notice line. */
  differentOrthodontist: boolean;
  /** Create a Thank you notice for the referrer. */
  thankYouNotice: boolean;
}

export interface NewReferrerNotice {
  referralId: string;
  kind: ReferrerNotification['kind'];
  missingItems?: string[];
  note?: string | null;
}

export interface NewAttachment {
  fileName: string;
  sizeBytes: number;
  mimeType: string;
  /** Ignored by the adapter, which picks the Storage path itself. */
  storagePath: string;
  /** The file itself, uploaded to Storage. */
  file?: Blob;
}

/* ---------- Work queue, summaries, export (server functions) ---------- */

/** Work queue tabs. "all" is every open item due today or overdue. */
export type QueueGroup = 'all' | 'urgent' | 'overdue' | 'today' | 'replies' | 'sms_failed' | 'to_call' | 'upcoming' | 'backlog';
export type QueueSortField = 'patient' | 'type' | 'loc' | 'referrer' | 'source' | 'received' | 'sms' | 'progress' | 'next' | 'due' | 'owner';

export interface QueueQuery extends PageQuery<QueueSortField> {
  group: QueueGroup;
  /** Cadence step 0 to 3 (SMS, 1st, 2nd, 3rd call). Omit for all stages. */
  step?: number;
  /** Owner by staff id: assigned staff, or the staff member who logged the latest contact. */
  ownerId?: string;
  /** Patient name, phone number, referrer name or reference. */
  search?: string;
  /** Ages: Adult, Youth, Child, or 'none' for not set. A referral matches any of them. */
  ageGroups?: Array<'A' | 'Y' | 'C' | 'none'>;
  /** Preferred clinics by id. */
  clinicIds?: string[];
  /** The clinic month the referral was received, YYYY-MM. */
  receivedMonth?: string;
  /** Preferred orthodontists by id. */
  orthodontistIds?: string[];
  /** Where the referral was received from. */
  sources?: ReferralSource[];
  /** Only referrals flagged urgent. */
  urgentOnly?: boolean;
  /** The instant the queue is evaluated at (the clinic clock). */
  asOf: string;
}

/** One work item on the queue, with the referral joined in. Extends TodayItem so the cadence logic is shared. */
export interface QueueRow extends Omit<TodayItem, 'referral' | 'message'> {
  referral: ReferralRow | null;
  /** Latest outbound text for the referral, for the SMS column. */
  latestText: SmsMessage | null;
  ownerId: string | null;
  ownerInitials: string | null;
}

export interface QueueCounts {
  all: number;
  urgent: number;
  overdue: number;
  today: number;
  replies: number;
  sms_failed: number;
  to_call: number;
  upcoming: number;
  backlog: number;
  /** Open referrals in total (the Open referrals card). */
  open: number;
}

export interface QueuePage extends Page<QueueRow> {
  /** Exact counts for every tab and card. They follow the stage, owner and search filters, but never the group itself. */
  counts: QueueCounts;
  /** Stage pill counts for the chosen group and owner. Keys: all, 0, 1, 2, 3. */
  stageCounts: Record<string, number>;
  /** Rows per owner (staff id, or 'none') under the group and other filters. The owner filter is ignored. */
  ownerCounts: Record<string, number>;
  /** Next clinic day with work, for the empty state. */
  nextDue: { day: string; count: number } | null;
}

/** The referral list filters, without paging. Used for summaries and exports. */
export type ReferralFilterQuery = Omit<ReferralQuery, 'offset' | 'limit' | 'sort'> & { asOf: string };

export interface ReferralSummary {
  total: number;
  active: number;
  booked: number;
  toCall: number;
  overdue: number;
  /** Do not contact (closed). */
  dnc: number;
  /** Referrals per status under the other filters. The status filter is ignored. */
  statuses: Record<string, number>;
  /** Referrals per owner (staff id, or 'none') under the other filters. The owner filter is ignored. */
  owners: Record<string, number>;
}

export interface ReferralRepository {
  list(query: ReferralQuery): Promise<Page<ReferralRow>>;
  /** Work queue for the signed-in user. Filters, sort and paging all run on the server. */
  queue(query: QueueQuery): Promise<QueuePage>;
  /** Exact counts over the same filters as list, with no paging. */
  summary(query: ReferralFilterQuery): Promise<ReferralSummary>;
  /** CSV text for every row matching the filters, in the orderBy order. Not paged. */
  exportCsv(query: ReferralFilterQuery): Promise<string>;
  /** Other referrals for the same patient, for the duplicate warning. */
  possibleDuplicates(id: string): Promise<ReferralRow[]>;
  get(id: string): Promise<ReferralDetail | null>;
  /** Creates a referral, computes ageGroup, dedupeKey, nextActionAt and referenceNumber. Coax #1 is queued for a staff send, not sent. */
  create(input: NewReferral, actorId: string): Promise<Referral>;
  /** Patches editable fields. Server-owned fields are ignored. */
  update(id: string, patch: Partial<NewReferral>, actorId: string): Promise<Referral>;
  /** Inline edit of patient and referral details. Validates each field, writes one audit entry with old and new values. Both roles. */
  updateDetails(id: string, patch: ReferralDetailsPatch, actorId: string): Promise<Referral>;
  /** Batch action over a selection (see BatchParams). Caps at BATCH_MAX_ROWS. dryRun previews without writing. */
  batch(request: BatchRequest, actorId: string): Promise<BatchResult>;
  changeStatus(id: string, input: ChangeStatusInput, actorId: string): Promise<Referral>;
  /** Deletes the whole record, its attachments included. Refused once the referral is booked. */
  deleteReferral(id: string, actorId: string): Promise<void>;
  /**
   * Sets or clears the urgent flag. A reason is required both ways and is stored on the referral and the audit trail.
   */
  setUrgent(id: string, urgent: boolean, reason: string, actorId: string): Promise<Referral>;
  /** Sets language support with the language, or clears it when the language is blank. */
  setLanguage(id: string, language: string, actorId: string): Promise<Referral>;
  /**
   * Creates a referral that is already booked (Edge ID captured). It closes as booked, never enters the queue and
   * sends no Coax. Clinic and orthodontist come from the input and are required.
   */
  createBooked(input: NewReferral, booking: BookedAtReceipt, actorId: string): Promise<Referral>;
  /** Overrides the derived age group. Pass null to go back to the derived value. */
  setAgeGroupOverride(id: string, ageGroup: 'A' | 'Y' | 'C' | null, actorId: string): Promise<Referral>;
  listAttachments(referralId: string): Promise<Attachment[]>;
  addAttachment(referralId: string, file: NewAttachment, actorId: string): Promise<Attachment>;
  removeAttachment(attachmentId: string, actorId: string): Promise<void>;
  /** A short lived link to open the file, or null when there is no file to open. */
  attachmentUrl(attachment: Attachment): Promise<string | null>;
}

/* ---------- Contacts (cadence log) ---------- */

export interface ContactRepository {
  list(referralId: string): Promise<ContactAttempt[]>;
  /**
   * Logs an attempt. If input.step equals the referral's currentStep, the step completes and currentStep advances.
   * Completing step 3 closes the referral as unsuccessful and creates a referrer notification (when enabled in settings).
   */
  log(input: NewContactAttempt, actorId: string): Promise<ContactAttempt>;
}

/* ---------- SMS (Coax) ---------- */

export interface SmsQuery {
  referralId?: string;
  direction?: SmsDirection;
  statuses?: SmsStatus[];
  /** true = failed sends and replies that need a person to act (the Inbox). */
  needsReview?: boolean;
  /** Inbound replies only: true = asks to book, false = every other reply. */
  bookingRequest?: boolean;
  /** Inbound replies nobody has read yet. */
  unreadOnly?: boolean;
  /** Patient name, reference or message text. */
  search?: string;
  orderBy?: SortSpec<SmsSortField>;
  limit?: number;
  offset?: number;
}

/** A text staff send now. The server queues it, sends it through Coax and waits for the answer (sms-send-now). */
export type SendNowRequest =
  | { action: 'compose'; referralId: string; step: 0 | 1 | 2 | 3; toPhone: string; body: string; templateKey: string | null }
  | { action: 'due'; referralId: string }
  | { action: 'retry'; referralId: string; step: 0 | 1 | 2 | 3; messageId: string };

export type SendNowStatus = 'sent' | 'failed' | 'unknown';

export interface SendNowResult {
  status: SendNowStatus;
  /** Plain reason for failed and unknown. Nothing sensitive. */
  error: string | null;
  smsMessageId: string | null;
  /** The Coax enquiry the text opened, kept on the text for the daily reply check. */
  enquiryId: string | null;
  /** Set when the text was sent but the contact could not be logged. */
  warning: string | null;
}

/** One due Coax text in a selection, with the cadence step it belongs to. */
export interface DueRow {
  id: string;
  /** Reference number, the same label the queue shows. */
  label: string;
  step: number;
}

export interface DuePlan {
  matched: number;
  eligible: DueRow[];
  /** Rows that cannot be sent, with the batch reason (for example "No mobile number on file"). */
  skipped: BatchSkip[];
}

export interface SmsRepository {
  templates(): Promise<SmsTemplate[]>;
  /** Saves an edited template body or name. Keys are fixed. Manager only. */
  saveTemplate(template: SmsTemplate, actorId: string): Promise<SmsTemplate>;
  /** Adds a template of the person's own. Manager only. */
  createTemplate(input: { name: string; body: string }, actorId: string): Promise<SmsTemplate>;
  /** Deletes a template. Refused while a cadence step sends it. Manager only. */
  deleteTemplate(key: string, actorId: string): Promise<void>;
  list(query: SmsQuery): Promise<Page<SmsRow>>;
  /** Sends one text now and waits for Coax. Never resends an unknown text. Needs sms.send. */
  sendNow(request: SendNowRequest): Promise<SendNowResult>;
  /** The due Coax texts in a selection, and the rows skipped with a reason. Sends nothing. */
  duePlan(selection: BatchSelection): Promise<DuePlan>;
  /** Retry a failed send, optionally with a corrected number. */
  resend(messageId: string, correctedPhone: string | null, actorId: string): Promise<SmsMessage>;
  /** Mark a review item as dealt with (for example a reply that has been actioned). */
  resolveReview(messageId: string, actorId: string): Promise<SmsMessage>;
  /** Flags inbound replies as read. The first reader wins and nothing is ever un-read. Returns how many changed. */
  markRead(ids: string[]): Promise<number>;
  /** Link an unmatched inbound text to a referral. */
  linkInbound(messageId: string, referralId: string, actorId: string): Promise<SmsMessage>;
}

/* ---------- Referrers ---------- */

export interface ReferrerInput {
  title: string | null;
  firstName: string;
  lastName: string;
  type: string;
  segment: string;
  practiceId: string | null;
  phone: string | null;
  email: string | null;
  address: string | null;
  primaryClinicId: string | null;
  primaryOrthodontistId: string | null;
  active: boolean;
}
export type ReferrerPatch = Partial<ReferrerInput>;

export interface PracticeInput {
  name: string;
  address: string | null;
  suburb: string | null;
  state: string | null;
  postcode: string | null;
  phone: string | null;
  email: string | null;
}

export interface ReferrerQuery {
  search?: string;
  segment?: string;
  activeOnly?: boolean;
  professionalType?: string;
  clinicId?: string;
  orderBy?: SortSpec<ReferrerSortField>;
  offset?: number;
  limit?: number;
}

export interface NoticeQuery extends PageQuery<NoticeSortField> {
  referrerId?: string;
  referralId?: string;
  status?: ReferrerNotification['status'];
  kind?: ReferrerNotification['kind'];
  /** Referrer, practice or patient name. */
  search?: string;
}

export interface ReferrerRepository {
  /** Typeahead over name, practice and ID. Returns at most `limit` (default 20). */
  search(q: string, limit?: number): Promise<Referrer[]>;
  list(query: ReferrerQuery): Promise<Page<ReferrerRow>>;
  get(id: string): Promise<Referrer | null>;
  /** Paged, sorted Edge history for one referrer (use for lists). */
  historyPage(referrerId: string, query: PageQuery<HistorySortField>): Promise<Page<ReferrerHistory>>;
  /** Edge history counts for the FY25 and FY26 summary on a referrer profile. Computed server side, so no history is downloaded. FY25 starts 1 July 2024. */
  historyStats(referrerId: string): Promise<{ fy25: { referrals: number; booked: number }; fy26: { referrals: number; booked: number } }>;
  /** Paged, sorted, searchable referrer notices (use for lists). */
  noticesPage(query: NoticeQuery): Promise<Page<NoticeRow>>;
  /** Distinct professional types, for the filter (server-side, not derived from a page). */
  types(): Promise<string[]>;
  /** Of these referrer IDs, the ones already in the Referrer Master (master import: new or updated). Server side. */
  existingIds(ids: string[]): Promise<string[]>;
  /** Matches raw referrer names from a tracker import to Referrer IDs. Returns raw name to ID for each match. Server side. */
  matchNames(names: string[]): Promise<Record<string, string>>;
  listNotifications(query: { referrerId?: string; referralId?: string; status?: ReferrerNotification['status'] }): Promise<ReferrerNotification[]>;
  /** Creates a notice for the referral's referrer. Fails when the referral has no referrer from the master. */
  createNotification(input: NewReferrerNotice, actorId: string): Promise<ReferrerNotification>;
  /**
   * Marks a notice sent (records who and when, and the subject and body as sent) or dismissed.
   * The email itself leaves through the staff member's email app, so the app only records it.
   */
  updateNotification(id: string, status: 'sent' | 'dismissed', actorId: string, email?: { subject: string; body: string } | null): Promise<ReferrerNotification>;
  /** Creates a referrer. The R#### ID is assigned by the server. Both roles. */
  create(input: ReferrerInput, actorId: string): Promise<Referrer>;
  /** Edits a referrer. Changing `active` needs the manager capability (referrer.deactivate). */
  update(id: string, patch: ReferrerPatch, actorId: string): Promise<Referrer>;
  /** Creates a practice. Both roles. */
  createPractice(input: PracticeInput, actorId: string): Promise<Practice>;
  /** Edits a practice. Both roles. */
  updatePractice(id: string, patch: Partial<PracticeInput>, actorId: string): Promise<Practice>;
  /** Practice typeahead by name, suburb or postcode. Returns at most `limit` (default 20). */
  searchPractices(q: string, limit?: number): Promise<Practice[]>;
  /** Practice record, for referrers linked to a practice. */
  practice(practiceId: string): Promise<Practice | null>;
}

/* ---------- Dashboard (aggregates computed on the server) ----------
 * The dashboard never downloads rows. The server counts one year of referrals and returns only aggregates
 * (src/domain/dashboard.ts). Supabase: one rpc, api.dashboard_overview (migration 0056, definitions in its header).
 */

export interface DashboardQuery {
  /** Calendar year in the clinic time zone. Omit for the current year. */
  year?: number;
}

export interface DashboardRepository {
  /** One year of referrals by month and status, with the year before for comparison, and the clinic and orthodontist splits. */
  overview(query: DashboardQuery): Promise<DashboardOverview>;
}

/* ---------- Lookups and staff ---------- */

export interface Lookups {
  clinics: Clinic[];
  clinicAliases: ClinicAlias[];
  orthodontists: Orthodontist[];
  orthoAliases: OrthoAlias[];
  roster: RosterEntry[];
  staff: Staff[];
}

export interface LookupRepository {
  get(): Promise<Lookups>;
  /** Replaces clinic, orthodontist, alias or roster collections. Manager only. */
  update(patch: Partial<Pick<Lookups, 'clinics' | 'clinicAliases' | 'orthodontists' | 'orthoAliases' | 'roster'>>, actorId: string): Promise<Lookups>;
  /** Synced Coax locations, paged on the server (lookups.view). `unmatched` counts active locations with no confirmed clinic. */
  coaxLocations(query: PageQuery): Promise<CoaxLocationPage>;
  /** Confirms which clinic a Coax location belongs to, or clears it when clinicId is null (lookups.edit). */
  confirmCoaxLocation(input: { coaxLocationId: string; clinicId: string | null }, actorId: string): Promise<void>;
}

export interface CoaxLocation {
  coaxLocationId: string;
  name: string;
  address: string | null;
  phone: string | null;
  active: boolean;
  /** A guess from the location name. Only a suggestion until a clinic is confirmed. */
  suggestedClinicId: string | null;
  suggestedClinicName: string | null;
  clinicId: string | null;
  clinicName: string | null;
  confirmedAt: string | null;
  lastSeenAt: string | null;
}

export interface CoaxLocationPage extends Page<CoaxLocation> {
  unmatched: number;
}

/** Everyone with initials, registered or not. The import and the work queues map people by initials. */
export interface StaffRepository {
  list(): Promise<Staff[]>;
}

/* ---------- Users (logins) ---------- */

export type UserSortField = 'name' | 'email' | 'role' | 'status' | 'created' | 'lastSignIn';

export interface UserQuery {
  search?: string;
  role?: StaffRole;
  status?: AppUserStatus;
  orderBy?: SortSpec<UserSortField>;
  offset?: number;
  limit?: number;
}

/**
 * Logins and their roles. Real accounts only. Every method needs
 * users.manage, enforced by the database. The actor is the signed in user, never an argument.
 */
/** An email domain whose addresses may register. Removing one never affects accounts that already exist. */
export interface RegistrationDomain {
  domain: string;
  createdAt: string;
}

export interface UserRepository {
  list(query: UserQuery): Promise<Page<AppUser>>;
  /** Domains that may register. Needs users.manage. Adding accepts "@example.com" or "example.com". */
  registrationDomains(): Promise<RegistrationDomain[]>;
  addRegistrationDomain(domain: string): Promise<void>;
  removeRegistrationDomain(domain: string): Promise<void>;
  roles(): Promise<RoleInfo[]>;
  /** The role by permission grid. Needs roles.manage. */
  rolesMatrix(): Promise<RolesMatrix>;
  /**
   * Replaces what one role may do. The database refuses the Administrator role, the caller's own role, a permission
   * the caller does not hold, and a permission without the ones it needs (named in the error).
   */
  setRolePermissions(role: StaffRole, permissions: string[]): Promise<void>;
  setRole(userId: string, role: StaffRole): Promise<void>;
  /** Deactivates or reactivates. The database stops access at once, then sign in is blocked at the auth service. */
  setStatus(userId: string, status: AppUserStatus): Promise<{ warning?: string }>;
  /** Open referrals assigned to this person. Deleting is refused while there are any. */
  deleteCheck(userId: string): Promise<number>;
  /** Removes the profile and the login for good. The database refuses yourself, the last administrator and anyone with open referrals. */
  delete(userId: string): Promise<void>;
  /**
   * Adds a person before they register. Initials (letters, unique) are the import and queue key: leave blank to
   * generate them from the name. When this email registers it attaches to this profile.
   */
  create(input: { firstName: string; lastName: string; email: string; role: StaffRole; initials?: string }): Promise<void>;
  /** First and last name, initials and (until they register) email. */
  update(id: string, patch: { firstName?: string; lastName?: string; initials?: string; email?: string }): Promise<void>;
}

/* ---------- Imports ---------- */

export interface StageImportRow {
  sheet: string;
  rowNumber: number;
  rowHash: string;
  dedupeKey: string;
  /** Normalised candidate, or null when the row could not be read. */
  candidate: NewReferral | null;
  /** Set when candidate is null, or to explain a conflict. */
  message: string | null;
  /** Cadence step the referral is at after merging the source rows (0 to 4). Optional: defaults to 4 (finished). */
  currentStep?: number;
  /** Contact attempts from the source, merged per patient. Written on commit, skipping any already logged. */
  contacts?: ImportContactDraft[];
  /** When the source says the referral closed. Becomes the closed date so history keeps its real dates. */
  closedAt?: string | null;
}

/** Contact attempt read from a source file, before it gets an id. */
export interface ImportContactDraft {
  step: number;
  channel: ContactChannel;
  outcome: ContactOutcome;
  at: string;
  staffId: string | null;
  notes: string | null;
}

export interface ListImportRowsQuery {
  batchId: string;
  result?: ImportResult;
  search?: string;
  orderBy?: SortSpec<ImportRowSortField>;
  /** Rows that need a person: a message and not an error. Used for the "Needs review" filter and its count. */
  needsReview?: boolean;
  offset?: number;
  limit?: number;
}

/** A parsed Referrer Master workbook, ready to load. Referrers point at practices by the parser's practice id. */
export interface MasterLoad {
  practices: Practice[];
  referrers: Referrer[];
  /** Other Sources and Patient Referrers: more referrers, with their own types, matched on the Edge name. */
  sources: MasterSource[];
  history: ReferrerHistory[];
  sourceHistory: MasterSourceHistory[];
}

export interface MasterLoadProgress {
  part: 'practices' | 'referrers' | 'sources' | 'history';
  done: number;
  total: number;
}

export interface MasterLoadCounts {
  added: number;
  updated: number;
  /** Rows the server left out (history rows for a referrer it does not hold, bad dates, repeats). */
  skipped: number;
}

export interface MasterLoadResult {
  practices: MasterLoadCounts;
  referrers: MasterLoadCounts;
  sources: MasterLoadCounts;
  history: MasterLoadCounts;
  /** What the Referrer Master holds after the load. */
  held: { referrers: number; practices: number; history: number };
}

export interface ImportRepository {
  /**
   * Stores a preview. The adapter classifies every row against existing data:
   * unchanged (row hash seen before), new, updated (dedupe key exists), conflict or error.
   * Nothing is written to referrals until commit.
   */
  stage(fileName: string, rows: StageImportRow[], actorId: string): Promise<ImportBatch>;
  listBatches(): Promise<ImportBatch[]>;
  listRows(query: ListImportRowsQuery): Promise<Page<ImportRow>>;
  /** Writes new and updated rows as referrals. Re-committing a batch is a no-op. */
  commit(batchId: string, actorId: string): Promise<ImportBatch>;
  /**
   * Removes the referrals a committed (or part committed) batch created. The server keeps any that were worked on
   * since and does not undo merged changes. ImportBatch.kept says how many were kept.
   */
  rollback(batchId: string, actorId: string): Promise<ImportBatch>;
  /**
   * Loads the Referrer Master: practices, referrers, then Edge history, in small safe to repeat calls. A second load
   * of a newer file updates what is there. Needs the import permission. Does not touch referrals: use linkReferrers.
   */
  commitMaster(load: MasterLoad, onProgress?: (p: MasterLoadProgress) => void): Promise<MasterLoadResult>;
  /**
   * Turns typed referrer names on referrals into links to the Referrer Master (exact last and first name only).
   * Names that fit two referrers, or none, stay typed. Safe to run again at any time.
   */
  linkReferrers(): Promise<LinkReferrersResult>;
}

/* ---------- Settings and audit ---------- */

export interface SettingsRepository {
  get(): Promise<AppSettings>;
  update(patch: Partial<Omit<AppSettings, 'id'>>, actorId: string): Promise<AppSettings>;
}

export interface AuditRepository {
  list(query: { entityId?: string; entityType?: string; limit?: number }): Promise<AuditEntry[]>;
}

/** Everything the UI can reach. Adapters implement this whole object. */
export interface DataRepository {
  referrals: ReferralRepository;
  contacts: ContactRepository;
  sms: SmsRepository;
  referrers: ReferrerRepository;
  lookups: LookupRepository;
  staff: StaffRepository;
  users: UserRepository;
  imports: ImportRepository;
  settings: SettingsRepository;
  audit: AuditRepository;
  dashboard: DashboardRepository;
}

export type { ClosedReason, ContactOutcome, CadenceStep };
