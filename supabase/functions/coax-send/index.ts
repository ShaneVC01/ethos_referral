/**
 * coax-send (internal)
 *
 * Sends queued texts through Coax, from the location the database resolved (a confirmed clinic location, else UMG).
 * Called by pg_cron every minute in drain mode, and by the operator in single mode. Never called by the browser.
 *
 * Body: { "drain": true }            send up to 10 queued texts (the cron job)
 *       { "messageId": "<uuid>" }    send one text (queued or failed)
 *
 * The send itself is in _shared/coax_send.ts, the same path the staff app's sms-send-now uses. Safety rules (see
 * supabase/README.md "Coax sends"): the database marks a text `sending` before the call, and an unclear answer is `unknown`,
 * which is never sent again automatically.
 *
 * Only this function, sms-send-now and _shared/coax.ts talk to Coax for sending.
 */
import { isServiceCaller, json, serviceClient } from '../_shared/client.ts';
import { type Claim, sendClaim } from '../_shared/coax_send.ts';

Deno.serve(async (req) => {
  if (req.method !== 'POST') return json({ error: 'Method not allowed.' }, 405);
  if (!isServiceCaller(req)) return json({ error: 'Not allowed.' }, 401);

  const input = (await req.json().catch(() => ({}))) as { messageId?: string; drain?: boolean };
  const client = serviceClient();

  if (input.drain === true) {
    // The database decides what may go (texting on, location resolved, mobile valid) and claims rows with skip locked.
    const { data, error } = await client.rpc('sms_claim_queued', { p_limit: 10 });
    if (error) {
      console.error('sms_claim_queued failed', error.message);
      return json({ error: 'The queue could not be read.' }, 500);
    }
    const counts = { claimed: 0, sent: 0, failed: 0, unknown: 0 };
    for (const claim of (data ?? []) as Claim[]) {
      counts.claimed += 1;
      counts[(await sendClaim(client, claim)).status] += 1;
    }
    return json(counts);
  }

  if (!input.messageId) return json({ error: 'messageId is required.' }, 400);

  // The database decides whether this text may go: texting must be on, the text queued or failed, the mobile valid.
  const { data: claim, error } = await client.rpc('sms_take_for_send', { p_message: input.messageId });
  if (error || !claim) {
    console.error('sms_take_for_send failed', error?.message);
    return json({ error: 'The text could not be read.' }, 500);
  }
  const c = claim as { send?: boolean; reason?: string } & Partial<Claim>;
  if (!c.send || !c.id || !c.to || !c.body || !c.coaxLocationId) {
    return json({ skipped: true, reason: c.reason ?? 'not_sent' });
  }
  const { status } = await sendClaim(client, c as Claim);
  return json({ status });
});
