/**
 * coax-webhook
 *
 * Receives Coax events: delivery status changes and inbound replies. This is the only public endpoint
 * that changes existing messages, so every request must carry a valid signature.
 *
 * Signature: HMAC-SHA256 of the raw request body with COAX_WEBHOOK_SECRET, hex encoded, sent in the
 * `x-coax-signature` header. ASSUMPTION: Coax signs this way. Confirm the header name, encoding and
 * whether a timestamp is included before go live. The check fails closed if the secret is missing.
 *
 * Events (JSON):
 *  { "type": "delivery_status", "coaxId": "...", "status": "delivered" | "failed", "error"?: "..." }
 *  { "type": "inbound", "from": "04xxxxxxxx", "body": "...", "receivedAt"?: "ISO" }
 *
 * Failures and replies that ask to book are flagged needs_review, so they appear in the Inbox.
 */
import { constantTimeEquals, json, serviceClient } from '../_shared/client.ts';

async function hmacHex(secret: string, body: string): Promise<string> {
  const key = await crypto.subtle.importKey('raw', new TextEncoder().encode(secret), { name: 'HMAC', hash: 'SHA-256' }, false, ['sign']);
  const sig = await crypto.subtle.sign('HMAC', key, new TextEncoder().encode(body));
  return [...new Uint8Array(sig)].map((b) => b.toString(16).padStart(2, '0')).join('');
}

type CoaxEvent =
  | { type: 'delivery_status'; coaxId: string; status: 'delivered' | 'failed'; error?: string }
  | { type: 'inbound'; from: string; body: string; receivedAt?: string };

Deno.serve(async (req) => {
  if (req.method !== 'POST') return json({ error: 'Method not allowed.' }, 405);
  const secret = Deno.env.get('COAX_WEBHOOK_SECRET');
  if (!secret) return json({ error: 'Webhook is not configured.' }, 503);

  const raw = await req.text();
  const given = req.headers.get('x-coax-signature') ?? '';
  const expected = await hmacHex(secret, raw);
  if (!constantTimeEquals(given.toLowerCase(), expected)) return json({ error: 'Signature check failed.' }, 401);

  let event: CoaxEvent;
  try {
    event = JSON.parse(raw) as CoaxEvent;
  } catch {
    return json({ error: 'Body is not JSON.' }, 400);
  }

  const client = serviceClient();

  if (event.type === 'delivery_status') {
    const { data, error } = await client.rpc('sms_delivery', { p_coax_id: event.coaxId, p_status: event.status, p_error: event.error ?? null });
    if (error) {
      console.error('sms_delivery failed', error.message);
      return json({ error: 'The status could not be saved.' }, 500);
    }
    return data === 'unknown' ? json({ status: 'unknown message' }, 202) : json({ status: data });
  }

  if (event.type === 'inbound') {
    // The database matches the reply to the newest referral with the same mobile, never by name, and flags it for the Inbox
    // when it asks to book or matches no referral.
    const { data, error } = await client.rpc('sms_inbound', { p_from: event.from, p_body: event.body });
    if (error) {
      console.error('sms_inbound failed', error.message);
      return json({ error: 'The reply could not be saved.' }, 500);
    }
    return json({ status: 'received', ...(data as object) }, 202);
  }

  return json({ error: 'Unknown event type.' }, 400);
});
