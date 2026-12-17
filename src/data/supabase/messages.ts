/**
 * Supabase adapter: texts. The read side (migration 0009) feeds the Inbox, the header badge and the texts on a
 * referral. Staff send through sms-send-now (sendNow). Resend, resolving a review item and linking a reply are each one
 * call. The database refuses sends only while the emergency stop (app_settings.messaging_enabled) is off.
 */
import { z } from 'zod';
import type { DuePlan, SendNowRequest, SendNowResult, SmsQuery, SmsRepository, SmsRow } from '@/data/repository';
import { SmsMessageSchema } from '@/domain';
import { getSupabase, rpc } from '@/lib/supabase';
import { selectionArgs } from './referrals';

const SmsRowSchema = SmsMessageSchema.extend({
  patientName: z.string().nullable(),
  referenceNumber: z.string().nullable(),
  bookingRequest: z.boolean(),
  readAt: z.string().nullable(),
});

type RawPage = { items: unknown[]; total: number; offset?: number; limit?: number };

export const smsList = async (q: SmsQuery) => {
  const res = await rpc<RawPage>('sms_list', {
    p_query: {
      referralId: q.referralId,
      direction: q.direction,
      statuses: q.statuses,
      needsReview: q.needsReview,
      bookingRequest: q.bookingRequest,
      unreadOnly: q.unreadOnly,
      search: q.search,
      sort: q.orderBy?.field,
      desc: q.orderBy?.desc,
      offset: q.offset,
      limit: q.limit,
    },
  });
  return { items: res.items.map((i) => SmsRowSchema.parse(i) as SmsRow), total: res.total, offset: res.offset, limit: res.limit };
};

const SendNowResultSchema = z.object({
  status: z.enum(['sent', 'failed', 'unknown']),
  error: z.string().nullable(),
  smsMessageId: z.string().nullable(),
  enquiryId: z.string().nullable(),
  warning: z.string().nullable(),
});

const DuePlanSchema = z.object({
  matched: z.number(),
  eligible: z.array(z.object({ id: z.string(), label: z.string(), step: z.number() })),
  skipped: z.array(z.object({ id: z.string(), reason: z.string(), label: z.string() })),
});

const CONNECTION_LOST =
  'The connection dropped before Coax answered. The text may or may not have gone. Check the timeline before sending again.';

/**
 * Sends one text through the sms-send-now Edge Function, with the user's own token. The browser never holds the Coax key.
 * A non 2xx answer carries our plain message: a refusal before queuing throws it, a server error is unknown (it may have
 * been sent). No answer at all is unknown too, because the request may have reached the server.
 */
async function sendNow(request: SendNowRequest): Promise<SendNowResult> {
  const { data, error } = await getSupabase().functions.invoke('sms-send-now', { body: request });
  if (error) {
    const response = (error as { context?: Response }).context;
    if (!response || typeof response.status !== 'number') {
      return { status: 'unknown', error: CONNECTION_LOST, smsMessageId: null, enquiryId: null, warning: null };
    }
    if (response.status >= 500) {
      return {
        status: 'unknown',
        error: 'Something went wrong while sending. The text may or may not have gone. Check the timeline before sending again.',
        smsMessageId: null,
        enquiryId: null,
        warning: null,
      };
    }
    const body = (await response.json().catch(() => null)) as { error?: string } | null;
    throw new Error(body?.error ?? 'The text could not be sent. Try again.');
  }
  return SendNowResultSchema.parse(data);
}

/** The send and review actions. Spread into `sms` next to the templates and `list`. */
export const smsActions: Pick<SmsRepository, 'sendNow' | 'duePlan' | 'resend' | 'resolveReview' | 'markRead' | 'linkInbound'> = {
  sendNow,
  duePlan: async (selection) => DuePlanSchema.parse(await rpc<DuePlan>('sms_due_plan', { p_selection: selectionArgs(selection) })),
  resend: async (messageId, correctedPhone) => SmsMessageSchema.parse(await rpc('sms_resend', { p_message: messageId, p_phone: correctedPhone })),
  resolveReview: async (messageId) => SmsMessageSchema.parse(await rpc('sms_resolve_review', { p_message: messageId })),
  markRead: async (ids) => z.number().parse(await rpc('sms_mark_read', { p_ids: ids })),
  linkInbound: async (messageId, referralId) => SmsMessageSchema.parse(await rpc('sms_link_inbound', { p_message: messageId, p_referral: referralId })),
};
