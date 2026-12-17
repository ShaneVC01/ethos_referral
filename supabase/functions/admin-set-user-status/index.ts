/**
 * admin-set-user-status
 *
 * Deactivates or reactivates a user. Called by the staff app (Settings, Users and roles).
 *
 * Body: { "userId": "<uuid>", "status": "active" | "deactivated" }
 *
 * Order matters:
 *  1. As the CALLER, call api.user_set_status. The database checks users.manage, refuses self changes and
 *     removing the last administrator, writes the audit row, and flips profiles.status. From that moment
 *     public.authorize() returns false for the user, so a token that is still valid reaches no data.
 *  2. Then, with the service role (the only reason this is an Edge Function), ban or unban the auth user so
 *     they cannot sign in or refresh a token. A preloaded person who has not registered has no login yet
 *     (user_set_status returns null), so there is nothing to ban.
 *
 * The caller is never trusted from the request body. Their identity is their own token.
 */
import { corsHeaders, json, serviceClient, userClient } from '../_shared/client.ts';

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const BAN_FOR_GOOD = '876000h'; // about 100 years. The profile status is the real switch.

Deno.serve(async (req) => {
  const cors = corsHeaders(req);
  const reply = (body: unknown, status = 200) => json(body, status, cors);

  if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: cors });
  if (req.method !== 'POST') return reply({ error: 'Use POST.' }, 405);

  let body: { userId?: unknown; status?: unknown };
  try {
    body = await req.json();
  } catch {
    return reply({ error: 'The request was not valid JSON.' }, 400);
  }
  const userId = typeof body.userId === 'string' ? body.userId : '';
  const status = body.status;
  if (!UUID.test(userId) || (status !== 'active' && status !== 'deactivated')) {
    return reply({ error: 'A user and a status of active or deactivated are required.' }, 400);
  }

  const caller = userClient(req);
  if (!caller) return reply({ error: 'You are not signed in.' }, 401);

  // 1. The database decides whether this caller may do this, and does it.
  const { data: authUserId, error } = await caller.rpc('user_set_status', { p_user: userId, p_status: status });
  if (error) {
    if (error.code === '42501') return reply({ error: error.message }, 403);
    if (error.code === 'P0002') return reply({ error: 'User not found.' }, 404);
    if (error.code === '28000' || error.code === 'PGRST301') return reply({ error: 'You are not signed in.' }, 401);
    console.error('user_set_status failed', error.code, error.message);
    return reply({ error: 'The change could not be saved.' }, 400);
  }

  // 2. Block or allow sign in at the auth service (userId is the profile id, the login is authUserId).
  if (!authUserId) return reply({ ok: true });
  const admin = serviceClient();
  const { error: banError } = await admin.auth.admin.updateUserById(authUserId as string, {
    ban_duration: status === 'deactivated' ? BAN_FOR_GOOD : 'none',
  });
  if (banError) {
    console.error('ban update failed', banError.message);
    return reply(
      {
        ok: true,
        warning:
          status === 'deactivated'
            ? 'Access was removed, but the sign in block could not be set. Their token stops working within an hour.'
            : 'Access was restored, but the sign in block could not be cleared. Try again.',
      },
      200,
    );
  }

  return reply({ ok: true });
});
