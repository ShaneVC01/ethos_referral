/**
 * The one Supabase client for the staff app (browser).
 *
 * - It talks to the `api` schema: the only schema the browser can reach. Tables are not published.
 * - It uses the publishable key (public by design). The service role key never goes in this app.
 * - PKCE flow: the confirmation and reset links carry a one time code that this client exchanges for a session.
 *   The code verifier lives in this browser, so those links must be opened in the same browser.
 *
 * The client is created on first use so a missing key fails with a plain message.
 */
import { createClient } from '@supabase/supabase-js';

function makeClient(url: string, key: string) {
  return createClient(url, key, {
    db: { schema: 'api' },
    auth: { flowType: 'pkce', persistSession: true, autoRefreshToken: true, detectSessionInUrl: true },
  });
}

let client: ReturnType<typeof makeClient> | null = null;

export function getSupabase() {
  if (client) return client;
  const url = import.meta.env.VITE_SUPABASE_URL;
  const key = import.meta.env.VITE_SUPABASE_ANON_KEY;
  if (!url || !key) {
    throw new Error('Supabase is not configured. Set VITE_SUPABASE_URL and VITE_SUPABASE_ANON_KEY.');
  }
  client = makeClient(url, key);
  return client;
}

/** Postgres codes our functions raise on purpose. Their messages are written for people, so they are shown as is. */
const PLAIN_CODES = new Set(['42501', '22023', 'P0002', '23505', '23503', '23514', '55000']);

/**
 * Turns a Supabase error into one the UI can show. A message our own functions raised on purpose is kept.
 * Anything else (network, server, schema) becomes a generic message and the detail goes to the console only,
 * so a database error never reaches the screen.
 */
export function toUserError(error: { code?: string; message?: string; status?: number } | null | undefined, fallback = 'Something went wrong. Please try again.'): Error {
  if (!error) return new Error(fallback);
  if (error.code && PLAIN_CODES.has(error.code) && error.message) return new Error(error.message);
  console.error('Supabase error', error.code ?? error.status, error.message);
  return new Error(fallback);
}

/** Calls a function in the api schema and returns its JSON result. Throws a plain language Error on failure. */
export async function rpc<T>(fn: string, args?: Record<string, unknown>): Promise<T> {
  const { data, error } = await getSupabase().rpc(fn, args);
  if (error) throw toUserError(error);
  return data as T;
}
