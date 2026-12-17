/**
 * Shared helpers for the Edge Functions. Runs on Deno. Import with a relative path from each function.
 * Every function here uses the service role, so each one must check its caller itself.
 */
import { createClient, type SupabaseClient } from 'npm:@supabase/supabase-js@2.45.4';

/**
 * The service role client. Its database door is schema `internal`, the only schema service_role can use (migrations 0003 and
 * 0022). Call internal functions with client.rpc(name, args). It never reads tables. The auth admin API (ban a user) also
 * goes through it.
 */
export function serviceClient(): SupabaseClient {
  const url = Deno.env.get('SUPABASE_URL');
  const key = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
  if (!url || !key) throw new Error('SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY must be set.');
  return createClient(url, key, { auth: { persistSession: false, autoRefreshToken: false }, db: { schema: 'internal' } });
}

/** Compares two secrets without stopping at the first difference. */
export function constantTimeEquals(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i += 1) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
}

export function json(body: unknown, status = 200, extraHeaders: Record<string, string> = {}): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { 'content-type': 'application/json', 'cache-control': 'no-store', ...extraHeaders },
  });
}

/**
 * CORS for functions the browser calls. The allowed origins come from a secret, a comma separated list: APP_ORIGINS for the
 * staff app, PUBLIC_FORM_ORIGINS for the public form. It defaults to the local dev server. An origin not on the list gets no
 * Access-Control-Allow-Origin header, so the browser refuses to read the answer. A list of `*` allows any origin: only for
 * the public form, which carries no cookies or tokens, so CORS adds nothing there (bots ignore it).
 */
export function corsHeaders(req: Request, secretName = 'APP_ORIGINS', fallback = 'http://localhost:5173'): Record<string, string> {
  const allowed = (Deno.env.get(secretName) ?? fallback)
    .split(',')
    .map((s) => s.trim())
    .filter(Boolean);
  const origin = req.headers.get('origin') ?? '';
  const headers: Record<string, string> = {
    vary: 'Origin',
    'access-control-allow-headers': 'authorization, x-client-info, apikey, content-type',
    'access-control-allow-methods': 'GET, POST, OPTIONS',
  };
  if (allowed.includes('*')) headers['access-control-allow-origin'] = '*';
  else if (allowed.includes(origin)) headers['access-control-allow-origin'] = origin;
  return headers;
}

/**
 * A client that acts as the CALLER: it sends the caller's own token, so the database sees auth.uid() and
 * every permission check, guard and audit row applies to them. Use it for anything a person may or may not
 * do. It talks to the api schema, the same door the browser uses. Never use the service client to decide
 * what a person is allowed to do.
 */
export function userClient(req: Request): SupabaseClient | null {
  const url = Deno.env.get('SUPABASE_URL');
  const anon = Deno.env.get('SUPABASE_ANON_KEY');
  const authorization = req.headers.get('authorization');
  if (!url || !anon) throw new Error('SUPABASE_URL and SUPABASE_ANON_KEY must be set.');
  if (!authorization || !/^Bearer\s+\S+/i.test(authorization)) return null;
  return createClient(url, anon, {
    auth: { persistSession: false, autoRefreshToken: false },
    global: { headers: { Authorization: authorization } },
    db: { schema: 'api' },
  });
}

/**
 * True when the request carries the service role key or the dedicated COAX_JOB_SECRET as its bearer. The Coax functions use it:
 * pg_cron (through pg_net) and the operator are the only callers, and the browser holds neither. The job secret exists because
 * the service role key Supabase injects into a function can differ from the key the CLI shows. It must be at least 32 characters.
 */
export function isServiceCaller(req: Request): boolean {
  const auth = req.headers.get('authorization') ?? '';
  const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';
  const jobSecret = Deno.env.get('COAX_JOB_SECRET') ?? '';
  const viaService = serviceKey !== '' && constantTimeEquals(auth, `Bearer ${serviceKey}`);
  const viaJob = jobSecret.length >= 32 && constantTimeEquals(auth, `Bearer ${jobSecret}`);
  return viaService || viaJob;
}
