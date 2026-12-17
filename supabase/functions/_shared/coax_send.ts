/**
 * The one send path to Coax. coax-send (no longer invoked, see supabase/README.md) and sms-send-now (the staff app's
 * "Send message") both call sendClaim, so there is one outcome mapping and one place where a sent text is recorded.
 * Runs on Deno. The pure helpers are unit tested in coax.test.ts.
 *
 * Rules:
 *  - Only a clear answer is "sent" or "failed". A timeout, a 5xx, or a 200 without a message id and enquiry id is "unknown".
 *    Unknown texts are never sent again automatically: staff check Coax first.
 *  - PUT is never retried (coax.ts), so a patient never gets a second text from a retry.
 *  - The database marks the text `sending` before the call, so a crash never leaves it silently queued.
 */
import type { SupabaseClient } from 'npm:@supabase/supabase-js@2.45.4';
import { CoaxNotConfigured, coaxCall, toCoaxPhone } from './coax.ts';

/**
 * Off: no enquiry_id is sent, so every text opens its own enquiry. Turn on only after Coax confirms that a follow up text may
 * reuse an open enquiry (open question in supabase/README.md). The database does not yet supply the enquiry to reuse.
 */
export const CONTINUE_ENQUIRY = false;

export type Claim = {
  id: string;
  to: string;
  body: string;
  coaxLocationId: string;
  enquiryId?: string | null;
  /** The person the mobile belongs to. Sent with the text when held. */
  name?: string | null;
  email?: string | null;
};

export type SendStatus = 'sent' | 'failed' | 'unknown';

export type Outcome =
  | { ok: true; coaxId: string; enquiryId: string; httpStatus: number }
  | { ok: false; unknown: boolean; error: string; httpStatus: number | null };

export interface SendResult {
  status: SendStatus;
  error: string | null;
  coaxId: string | null;
  enquiryId: string | null;
  /** False when the result could not be written back. The text then stays `sending` until staff check Coax. */
  recorded: boolean;
}

type SendBody = { success?: boolean; body?: { id?: unknown; enquiry_id?: unknown } | null };

const UNKNOWN_NO_ID = 'Coax gave no message id. Check Coax before sending again.';
const BUSY = 'Coax is busy. Nothing was sent. Try again shortly.';
const PLAUSIBLE_EMAIL = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

/** Maps a Coax answer to an outcome. Pure, so the rules can be tested without a network. */
export function classifyCoaxResponse(status: number, body: unknown): Outcome {
  const env = body as SendBody | null;
  if (status >= 200 && status < 300) {
    if (env?.success === false) return { ok: false, unknown: false, error: `Coax refused the text (${status}). Nothing was sent.`, httpStatus: status };
    const id = env?.body?.id;
    const enquiry = env?.body?.enquiry_id;
    if (typeof id === 'string' && id !== '' && typeof enquiry === 'string' && enquiry !== '') {
      return { ok: true, coaxId: id, enquiryId: enquiry, httpStatus: status };
    }
    // A paused campaign or an unexpected body: Coax may have sent it, so it is never retried.
    return { ok: false, unknown: true, error: UNKNOWN_NO_ID, httpStatus: status };
  }
  if (status >= 500) return { ok: false, unknown: true, error: `Coax error (${status}). Check Coax before sending again.`, httpStatus: status };
  // Coax refused the request for rate, so nothing was sent and a staff retry is safe.
  if (status === 429) return { ok: false, unknown: false, error: BUSY, httpStatus: status };
  return { ok: false, unknown: false, error: `Coax returned ${status}. Nothing was sent.`, httpStatus: status };
}

/** A call that did not complete. Not configured means nothing was sent. Anything else means we cannot know. */
export function classifyCoaxError(err: unknown): Outcome {
  if (err instanceof CoaxNotConfigured) return { ok: false, unknown: false, error: err.message, httpStatus: null };
  return { ok: false, unknown: true, error: 'Coax did not answer in time. Check Coax before sending again.', httpStatus: null };
}

/** Why the database refused to start a send (see internal.sms_take_for_send). Pure. */
export function classifyTakeSkip(reason: string | undefined): { status: SendStatus; error: string } {
  switch (reason) {
    case 'no_location':
      return { status: 'failed', error: 'No confirmed Coax location for this clinic. Confirm it in Settings, then send again.' };
    case 'invalid_mobile':
      return { status: 'failed', error: 'Invalid mobile number. Correct it, then send again.' };
    case 'texting_off':
      return { status: 'failed', error: 'Texting is paused, so nothing was sent.' };
    case 'not_found':
      return { status: 'failed', error: 'That text could not be found.' };
    case 'already_sending':
      return { status: 'unknown', error: 'This text is already being sent. Check the timeline before sending again.' };
    default:
      return { status: 'unknown', error: 'The text status could not be confirmed. Check the timeline before sending again.' };
  }
}

/**
 * The Coax request body. Pure, so the fields can be asserted without a network. The mobile is the only required contact field:
 * name and email are sent only when held, and an email that is not plausible is left out rather than failing the send.
 */
export function buildSendBody(c: Claim, phone: string): Record<string, unknown> {
  const name = (c.name ?? '').trim();
  const email = (c.email ?? '').trim();
  return {
    message: c.body,
    phone,
    ...(name ? { name } : {}),
    ...(PLAUSIBLE_EMAIL.test(email) ? { email } : {}),
    business_location_id: c.coaxLocationId,
    meta: { sms_message_id: c.id },
    ...(CONTINUE_ENQUIRY && c.enquiryId ? { enquiry_id: c.enquiryId } : {}),
  };
}

export async function sendToCoax(c: Claim): Promise<Outcome> {
  const phone = toCoaxPhone(c.to);
  if (!phone) return { ok: false, unknown: false, error: 'Invalid mobile number.', httpStatus: null };

  try {
    const res = await coaxCall('PUT', '/api/v2/message/send/sms', buildSendBody(c, phone));
    return classifyCoaxResponse(res.status, res.body);
  } catch (err) {
    return classifyCoaxError(err);
  }
}

/** Sends one claimed text and records the result with the service role. Returns the status and whether it was recorded. */
export async function sendClaim(client: SupabaseClient, c: Claim): Promise<SendResult> {
  const out = await sendToCoax(c);
  const { error } = await client.rpc('sms_record_result', {
    p_message: c.id,
    p_ok: out.ok,
    p_coax_id: out.ok ? out.coaxId : null,
    p_error: out.ok ? null : out.error,
    p_enquiry_id: out.ok ? out.enquiryId : null,
    p_unknown: !out.ok && out.unknown,
    p_http_status: out.httpStatus,
  });
  if (error) console.error('sms_record_result failed', error.message);
  return {
    status: out.ok ? 'sent' : out.unknown ? 'unknown' : 'failed',
    error: out.ok ? null : out.error,
    coaxId: out.ok ? out.coaxId : null,
    enquiryId: out.ok ? out.enquiryId : null,
    recorded: !error,
  };
}
