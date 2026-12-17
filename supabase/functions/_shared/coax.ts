/**
 * The only module that talks to Coax. Every Edge Function that needs Coax imports it, so the host, timeout, redirect rule,
 * retry rule and redaction live in one place. Pure helpers (phone, matcher, poll plan) sit alongside and are unit tested in
 * coax.test.ts. Runs on Deno.
 *
 * Contract (confirmed from the Coax docs, 2026-12-11): Authorization Bearer key, envelope { success, message, body }, UUID ids.
 */

export const COAX_HOST = 'https://api.coax.com.au';
const TIMEOUT_MS = 10_000;
const GET_ATTEMPTS = 3;

export type CoaxResponse = { status: number; body: unknown };

/** The call did not complete: timeout, network error or a redirect. For a PUT the outcome is unknown. */
export class CoaxUnreachable extends Error {}

/** A call that cannot be made at all (no key, unknown path). Nothing was sent. */
export class CoaxNotConfigured extends Error {}

/** Removes the key and phone-like digit runs so an error can be logged or stored safely. */
export function redact(text: string, key?: string): string {
  let out = text.replace(/\+?\d[\d \-()]{6,}\d/g, '[number]');
  if (key) out = out.replaceAll(key, '[key]');
  return out.slice(0, 300);
}

const sleep = (ms: number) => new Promise((resolve) => setTimeout(resolve, ms));

async function once(method: 'GET' | 'PUT', path: string, body: unknown, key: string): Promise<CoaxResponse> {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), TIMEOUT_MS);
  try {
    const res = await fetch(COAX_HOST + path, {
      method,
      headers: {
        authorization: `Bearer ${key}`,
        accept: 'application/json',
        ...(body === undefined ? {} : { 'content-type': 'application/json' }),
      },
      body: body === undefined ? undefined : JSON.stringify(body),
      redirect: 'error',
      signal: controller.signal,
    });
    const text = await res.text();
    let parsed: unknown = null;
    try {
      parsed = text ? JSON.parse(text) : null;
    } catch {
      parsed = null;
    }
    return { status: res.status, body: parsed };
  } catch (err) {
    throw new CoaxUnreachable(redact(String(err), key));
  } finally {
    clearTimeout(timer);
  }
}

/**
 * One call to Coax. GET is retried (up to 3 tries) on 429 and 5xx with a short backoff. PUT is never retried: a repeat could send
 * the patient a second text. A PUT that times out, or returns 5xx, throws CoaxUnreachable or returns that status for the caller
 * to treat as unknown.
 */
export async function coaxCall(method: 'GET' | 'PUT', path: string, body?: unknown): Promise<CoaxResponse> {
  const key = Deno.env.get('COAX_API_KEY');
  if (!key) throw new CoaxNotConfigured('Text sending is not configured.');
  if (!path.startsWith('/api/v2/')) throw new CoaxNotConfigured('Unknown Coax path.');
  for (let attempt = 1; ; attempt += 1) {
    const res = await once(method, path, body, key);
    const retryable = res.status === 429 || res.status >= 500;
    if (method !== 'GET' || !retryable || attempt >= GET_ATTEMPTS) return res;
    await sleep(500 * 2 ** attempt);
  }
}

/** The path and query of a next_page_url, only when it is on the pinned host. Anything else is refused. */
export function pathFromNextUrl(next: string): string {
  const url = new URL(next);
  if (url.origin !== COAX_HOST) throw new CoaxNotConfigured('Unexpected Coax page address.');
  return url.pathname + url.search;
}

/** 04xxxxxxxx (or 614xxxxxxxx) to E.164 +614xxxxxxxx, as the docs example shows. Null when it is not an Australian mobile. */
export function toCoaxPhone(raw: string | null | undefined): string | null {
  const digits = (raw ?? '').replace(/\D/g, '');
  if (/^04\d{8}$/.test(digits)) return `+61${digits.slice(1)}`;
  if (/^614\d{8}$/.test(digits)) return `+${digits}`;
  return null;
}

export type ClinicForMatch = { id: string; code: string; name: string; phone: string | null; address: string | null };
export type LocationForMatch = { name: string; address: string | null; number: string | null };

const normalise = (s: string | null | undefined) => (s ?? '').toLowerCase().replace(/[^a-z0-9]+/g, ' ').trim();
const lastNine = (s: string | null | undefined) => (s ?? '').replace(/\D/g, '').slice(-9);
const tokens = (s: string | null | undefined) => new Set(normalise(s).split(' ').filter((t) => t.length > 2));

/**
 * Suggests a clinic for a Coax location, or null. Phone first, then a single name match, then the single clinic whose address
 * shares at least 3 words. A tie gives null. The result is only a suggestion: a person confirms it.
 */
export function suggestClinic(loc: LocationForMatch, clinics: ClinicForMatch[]): string | null {
  const phone = lastNine(loc.number);
  if (phone.length === 9) {
    const byPhone = clinics.filter((c) => lastNine(c.phone) === phone);
    if (byPhone.length === 1) return byPhone[0].id;
  }
  const name = normalise(loc.name);
  if (name) {
    const byName = clinics.filter((c) => {
      const cn = normalise(c.name);
      return cn !== '' && (cn === name || name.includes(cn) || cn.includes(name));
    });
    if (byName.length === 1) return byName[0].id;
  }
  const want = tokens(loc.address);
  const scored = clinics
    .map((c) => ({ id: c.id, score: [...tokens(c.address)].filter((t) => want.has(t)).length }))
    .filter((s) => s.score >= 3)
    .sort((a, b) => b.score - a.score);
  if (scored.length === 1 || (scored.length > 1 && scored[0].score > scored[1].score)) return scored[0].id;
  return null;
}

/**
 * The poll plan from the open list. Targets seen in the list are applied from the list. Targets not in the list are "vanished"
 * and need a detail call, but only when the list was read to its end. A capped or failed read defers them to the next run, so a
 * partial list never closes or fetches anything by mistake.
 */
export function pollPlan(targetIds: string[], listedIds: Set<string>, listComplete: boolean): {
  listed: string[];
  vanished: string[];
  deferred: string[];
} {
  const listed = targetIds.filter((id) => listedIds.has(id));
  const missing = targetIds.filter((id) => !listedIds.has(id));
  return { listed, vanished: listComplete ? missing : [], deferred: listComplete ? [] : missing };
}
