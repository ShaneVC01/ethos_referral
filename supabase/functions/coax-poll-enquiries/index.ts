/**
 * coax-poll-enquiries (internal)
 *
 * Daily. Coax has no webhook for replies, so this is how replies and closed enquiries are found. Read only towards Coax.
 *  1. Reads the open enquiries list, page by page (50 per page), following next_page_url only on the pinned host, up to MAX_CALLS.
 *  2. Applies each enquiry we opened from the list. Enquiries missing from a fully read list are fetched one by one (the
 *     detail call, which gives the raw status). A list cut short by the call cap or a rate limit fetches nothing, so it never
 *     closes or changes an enquiry by mistake. Unfinished work waits for the next run (least recently polled first).
 *  3. The database (coax_poll_apply) records any new reply for review, stores a snapshot, marks closed enquiries and never
 *     changes a referral.
 * Called by pg_cron through pg_net with the service role bearer.
 */
import { isServiceCaller, json, serviceClient } from '../_shared/client.ts';
import { CoaxNotConfigured, CoaxUnreachable, coaxCall, pathFromNextUrl, pollPlan } from '../_shared/coax.ts';

const PAGE_SIZE = 50;
/** Total Coax calls (list pages plus detail fetches) in one run. */
const MAX_CALLS = 30;
const MAX_TARGETS = 200;

type Enquiry = { id?: unknown; status?: unknown; last_message?: { id?: unknown; message?: unknown } | null };
type Target = { coaxEnquiryId: string; lastMessageId: string | null; status: string | null };

const str = (v: unknown): string | null => (typeof v === 'string' ? v : null);

Deno.serve(async (req) => {
  if (req.method !== 'POST') return json({ error: 'Method not allowed.' }, 405);
  if (!isServiceCaller(req)) return json({ error: 'Not allowed.' }, 401);

  const client = serviceClient();
  const { data: targetData, error: targetError } = await client.rpc('coax_poll_targets', { p_limit: MAX_TARGETS });
  if (targetError) {
    console.error('coax_poll_targets failed', targetError.message);
    return json({ error: 'Enquiries could not be read.' }, 500);
  }
  const targets = (targetData ?? []) as Target[];
  // Nothing open that we opened: no Coax call at all.
  if (targets.length === 0) return json({ targets: 0, applied: 0 });

  let calls = 0;
  let stopped: string | null = null;
  let listComplete = false;
  const listed = new Map<string, Enquiry>();
  let path: string | null = `/api/v2/message/enquiries?status=open&page=1&page_size=${PAGE_SIZE}`;

  while (path !== null) {
    if (calls >= MAX_CALLS) {
      stopped = 'call_cap';
      break;
    }
    calls += 1;
    let res;
    try {
      res = await coaxCall('GET', path);
    } catch (err) {
      stopped = err instanceof CoaxUnreachable ? 'unreachable' : err instanceof CoaxNotConfigured ? 'not_configured' : 'error';
      break;
    }
    if (res.status !== 200) {
      stopped = res.status === 429 ? 'rate_limited' : `status_${res.status}`;
      break;
    }
    const page = (res.body as { body?: { data?: unknown; next_page_url?: unknown } } | null)?.body;
    if (!Array.isArray(page?.data)) {
      stopped = 'unexpected_list';
      break;
    }
    for (const item of page.data as Enquiry[]) {
      const id = str(item.id);
      if (id) listed.set(id, item);
    }
    if (typeof page.next_page_url !== 'string' || page.next_page_url === '') {
      listComplete = true;
      path = null;
    } else {
      try {
        path = pathFromNextUrl(page.next_page_url);
      } catch {
        stopped = 'bad_next_page';
        path = null;
      }
    }
  }

  const plan = pollPlan(targets.map((t) => t.coaxEnquiryId), new Set(listed.keys()), listComplete);
  let applied = 0;
  let detailChecked = 0;
  let failed = 0;

  const apply = async (enquiryId: string, status: string | null, lastMessageId: string | null, body: string | null, error: string | null) => {
    const { error: applyError } = await client.rpc('coax_poll_apply', {
      p_enquiry: enquiryId,
      p_status: status,
      p_last_message_id: lastMessageId,
      p_body: body,
      p_error: error,
    });
    if (applyError) {
      console.error('coax_poll_apply failed', applyError.message);
      return;
    }
    if (error) failed += 1;
    else applied += 1;
  };

  for (const id of plan.listed) {
    const item = listed.get(id);
    if (!item) continue;
    await apply(id, str(item.status), str(item.last_message?.id), str(item.last_message?.message ?? null), null);
  }

  for (const id of plan.vanished) {
    if (calls >= MAX_CALLS) {
      stopped = stopped ?? 'call_cap';
      break;
    }
    calls += 1;
    detailChecked += 1;
    let res;
    try {
      res = await coaxCall('GET', `/api/v2/message/enquiries/${encodeURIComponent(id)}`);
    } catch {
      await apply(id, null, null, null, 'Coax could not be reached.');
      continue;
    }
    if (res.status === 429) {
      stopped = 'rate_limited';
      break;
    }
    if (res.status !== 200) {
      await apply(id, null, null, null, `Coax returned ${res.status} for this enquiry.`);
      continue;
    }
    const detail = (res.body as { body?: Enquiry } | null)?.body ?? {};
    await apply(id, str(detail.status), str(detail.last_message?.id), str(detail.last_message?.message ?? null), null);
  }

  return json({ targets: targets.length, listComplete, listed: listed.size, applied, failed, detailChecked, calls, stopped });
});
