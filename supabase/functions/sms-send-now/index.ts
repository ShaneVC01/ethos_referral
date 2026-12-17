/**
 * sms-send-now (staff app)
 *
 * Sends one Coax text now and waits for Coax to answer. Called by the staff app ("Send message", and each row of a bulk send).
 *
 * Body: { "action": "compose", "referralId", "step" (0 to 3), "toPhone", "body", "templateKey" }   a text the person wrote or checked
 *       { "action": "due", "referralId" }                                                          the referral's due text (batch rules)
 *       { "action": "retry", "referralId", "step" (0 to 3), "messageId" }                         a failed text, sent again
 *
 * Returns 200 { status: "sent" | "failed" | "unknown", error, smsMessageId, enquiryId, warning }.
 *   sent     Coax accepted the text. The contact is logged as this step's Coax text, linked to the text.
 *   failed   nothing was sent. The reason is in error (no location, invalid mobile, Coax refused or busy, texting paused).
 *   unknown  the text may or may not have gone. It is never sent again automatically: staff check Coax first.
 * A refusal before anything is queued is 200 failed, or 401 and 403 when the caller is not signed in or not allowed.
 *
 * Order matters:
 *  1. As the CALLER (userClient), queue the text: api.sms_send, api.sms_queue_due or api.sms_resend. The database checks the
 *     permission, the emergency stop and the rules, and writes the row. Nothing reaches Coax while the stop is on.
 *  2. With the service role, claim that one row and send it through _shared/coax_send.ts (the one path to Coax).
 *  3. Only after a confirmed send, log the contact as the caller (api.contact_log) with sendSms false, so the cadence does not
 *     queue a second text.
 * The caller is never trusted from the body. Their identity is their own token.
 */
import { corsHeaders, json, serviceClient, userClient } from '../_shared/client.ts';
import { type Claim, classifyTakeSkip, sendClaim, type SendResult } from '../_shared/coax_send.ts';

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const NOT_ON_QUEUE = 'The text was queued but could not be started. Check the timeline before sending again.';

type Step = 0 | 1 | 2 | 3;
type Request =
  | { action: 'compose'; referralId: string; step: Step; toPhone: string; body: string; templateKey: string | null }
  | { action: 'due'; referralId: string }
  | { action: 'retry'; referralId: string; step: Step; messageId: string };

function parse(raw: unknown): Request | null {
  if (!raw || typeof raw !== 'object') return null;
  const b = raw as Record<string, unknown>;
  if (typeof b.referralId !== 'string' || !UUID.test(b.referralId)) return null;
  const step = b.step;
  const validStep = typeof step === 'number' && Number.isInteger(step) && step >= 0 && step <= 3;
  if (b.action === 'due') return { action: 'due', referralId: b.referralId };
  if (b.action === 'compose' && validStep && typeof b.toPhone === 'string' && typeof b.body === 'string') {
    const templateKey = typeof b.templateKey === 'string' && b.templateKey !== '' ? b.templateKey : null;
    return { action: 'compose', referralId: b.referralId, step: step as Step, toPhone: b.toPhone, body: b.body, templateKey };
  }
  if (b.action === 'retry' && validStep && typeof b.messageId === 'string' && UUID.test(b.messageId)) {
    return { action: 'retry', referralId: b.referralId, step: step as Step, messageId: b.messageId };
  }
  return null;
}

type Refusal = { status: number; error: string };
type Queued = { smsMessageId: string; step: number };

/** Maps a database error to a refusal. Permission errors are 401 or 403. Plain refusals are a 200 failed. Anything else is null. */
function refusalFrom(error: { code?: string; message?: string }): Refusal | null {
  if (error.code === '28000' || error.code === 'PGRST301') return { status: 401, error: 'You are not signed in.' };
  if (error.code === '42501') return { status: 403, error: error.message ?? 'You are not allowed to send texts.' };
  if (error.code === '22023' || error.code === 'P0002' || error.code === '55000') return { status: 200, error: error.message ?? 'The text was not sent.' };
  return null;
}

/** Queues the text as the caller. Returns the queued row, or the refusal to show. */
async function queueText(
  caller: NonNullable<ReturnType<typeof userClient>>,
  r: Request,
): Promise<{ queued: Queued } | { refusal: Refusal }> {
  const fail = (error: { code?: string; message?: string }) => ({
    refusal: refusalFrom(error) ?? { status: 200, error: 'The text could not be queued. Try again.' },
  });

  if (r.action === 'compose') {
    const { data, error } = await caller.rpc('sms_send', {
      p_input: { referralId: r.referralId, toPhone: r.toPhone, body: r.body, templateKey: r.templateKey },
    });
    if (error) return fail(error);
    return { queued: { smsMessageId: (data as { id: string }).id, step: r.step } };
  }

  if (r.action === 'due') {
    const { data, error } = await caller.rpc('sms_queue_due', { p_referral: r.referralId });
    if (error) return fail(error);
    const d = data as { smsMessageId: string; step: number };
    return { queued: { smsMessageId: d.smsMessageId, step: d.step } };
  }

  const { data, error } = await caller.rpc('sms_resend', { p_message: r.messageId, p_phone: null });
  if (error) return fail(error);
  const row = data as { id: string; referralId: string | null };
  if (row.referralId !== r.referralId) return { refusal: { status: 200, error: 'That text belongs to another referral.' } };
  return { queued: { smsMessageId: row.id, step: r.step } };
}

Deno.serve(async (req) => {
  const cors = corsHeaders(req);
  const reply = (body: unknown, status = 200) => json(body, status, cors);
  const result = (status: string, error: string | null, smsMessageId: string | null, extra: { enquiryId?: string | null; warning?: string | null } = {}) =>
    reply({ status, error, smsMessageId, enquiryId: extra.enquiryId ?? null, warning: extra.warning ?? null });

  if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: cors });
  if (req.method !== 'POST') return reply({ error: 'Use POST.' }, 405);

  let raw: unknown;
  try {
    raw = await req.json();
  } catch {
    return reply({ error: 'The request was not valid JSON.' }, 400);
  }
  const request = parse(raw);
  if (!request) return reply({ error: 'Check the referral, the step and the message.' }, 400);

  const caller = userClient(req);
  if (!caller) return reply({ error: 'You are not signed in.' }, 401);

  // 1. Queue as the caller. Permission, the emergency stop and the batch rules are checked in the database.
  const queued = await queueText(caller, request);
  if ('refusal' in queued) {
    if (queued.refusal.status >= 400) return reply({ error: queued.refusal.error }, queued.refusal.status);
    return result('failed', queued.refusal.error, null);
  }
  const { smsMessageId, step } = queued.queued;

  // 2. Claim that row and send it. The claim refuses anything that must not go (no location, bad mobile, emergency stop on).
  const admin = serviceClient();
  const { data: claimData, error: takeError } = await admin.rpc('sms_take_for_send', { p_message: smsMessageId });
  if (takeError || !claimData) {
    console.error('sms_take_for_send failed', takeError?.message);
    return result('unknown', NOT_ON_QUEUE, smsMessageId);
  }
  const claim = claimData as { send?: boolean; reason?: string } & Partial<Claim>;
  if (!claim.send || !claim.id || !claim.to || !claim.body || !claim.coaxLocationId) {
    const refused = classifyTakeSkip(claim.reason);
    return result(refused.status, refused.error, smsMessageId);
  }

  const sent: SendResult = await sendClaim(admin, claim as Claim);
  if (!sent.recorded) {
    // Coax may have sent it, but the result is not saved. The row stays `sending` until staff check Coax.
    return result('unknown', 'The result could not be saved. Check the timeline before sending again.', smsMessageId);
  }
  if (sent.status !== 'sent') return result(sent.status, sent.error, smsMessageId);

  // 3. Log the contact as the caller. A failure here does not undo the send, so it is a warning, never a failed send.
  const { error: logError } = await caller.rpc('contact_log', {
    p_input: { referralId: request.referralId, step, channel: 'sms', outcome: 'coax_sent', sendSms: false, smsMessageId },
  });
  let warning: string | null = null;
  if (logError) {
    console.error('contact_log failed', logError.code, logError.message);
    warning = 'The text was sent, but the contact could not be logged. Log it from the referral.';
  }
  return result('sent', null, smsMessageId, { enquiryId: sent.enquiryId, warning });
});
