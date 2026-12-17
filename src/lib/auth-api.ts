/**
 * Sign in, registration and password calls for the staff app (Supabase Auth). Each one turns an auth error into a
 * plain sentence for the screen.
 *
 * The rules that matter (first user is Admin, then the Ethos domain only, role and permissions) are enforced in
 * the database. The checks here only save a round trip and give clearer wording.
 */
import { getSupabase } from './supabase';

/** Mirrors supabase/config.jsonc: minimum_password_length 12, password_requirements letters_digits. */
export const MIN_PASSWORD_LENGTH = 12;

export function passwordProblem(password: string): string | null {
  if (password.length < MIN_PASSWORD_LENGTH) return `Use at least ${MIN_PASSWORD_LENGTH} characters.`;
  if (!/[A-Za-z]/.test(password) || !/\d/.test(password)) return 'Use both letters and numbers.';
  return null;
}

const MESSAGES: Record<string, string> = {
  invalid_credentials: 'The email or password is not right. Check them and try again.',
  email_not_confirmed: 'Confirm your email first. Open the link we sent you, then sign in.',
  user_banned: 'This account has been deactivated. Ask an administrator for help.',
  user_already_exists: 'An account with that email already exists. Sign in, or reset your password.',
  email_exists: 'An account with that email already exists. Sign in, or reset your password.',
  signup_disabled: 'Registration is closed.',
  same_password: 'Choose a password you have not used before.',
  over_email_send_rate_limit: 'Too many emails have been sent. Wait a few minutes and try again.',
  over_request_rate_limit: 'Too many attempts. Wait a few minutes and try again.',
  otp_expired: 'That link has expired or was already used. Request a new one.',
  flow_state_expired: 'That link has expired. Request a new one.',
  flow_state_not_found: 'That link could not be used here. Open it in the same browser you asked from, or request a new one.',
  session_not_found: 'Your sign in has ended. Please sign in again.',
};

interface AuthLikeError {
  code?: string;
  status?: number;
  message?: string;
  name?: string;
}

/**
 * A known code gets our wording. A 403 is the registration rule from the database hook, written for people.
 * Anything else becomes a generic message and the detail goes to the console only.
 */
export function authError(error: AuthLikeError | null | undefined, fallback = 'Something went wrong. Please try again.'): Error {
  if (!error) return new Error(fallback);
  if (error.code && MESSAGES[error.code]) return new Error(MESSAGES[error.code]);
  if (error.code === 'weak_password' && error.message) return new Error(error.message);
  if (error.status === 403 && error.message) return new Error(error.message);
  console.error('Auth error', error.code ?? error.status, error.message);
  return new Error(fallback);
}

export async function signInWithPassword(email: string, password: string): Promise<void> {
  const { error } = await getSupabase().auth.signInWithPassword({ email: email.trim(), password });
  if (error) throw authError(error, 'Could not sign in. Please try again.');
}

/**
 * Creates the account. With email confirmation on there is no session until the person opens the link we email.
 * An address that is already registered looks the same as a new one, so this cannot be used to find out who has an account.
 */
export async function signUp(input: { name: string; email: string; password: string }): Promise<void> {
  const { error } = await getSupabase().auth.signUp({
    email: input.email.trim(),
    password: input.password,
    options: {
      data: { full_name: input.name.trim() },
      emailRedirectTo: `${window.location.origin}/auth/callback`,
    },
  });
  if (error) throw authError(error, 'Could not create the account. Please try again.');
}

/** Always resolves for an unknown address too, so the screen never reveals which emails are registered. */
export async function requestPasswordReset(email: string): Promise<void> {
  const { error } = await getSupabase().auth.resetPasswordForEmail(email.trim(), {
    redirectTo: `${window.location.origin}/reset-password`,
  });
  if (error && (error.code === 'over_email_send_rate_limit' || error.code === 'over_request_rate_limit')) throw authError(error);
  if (error) console.error('Password reset request failed', error.code ?? error.status, error.message);
}

/** Sets a new password for the signed in (or recovering) user. */
export async function updatePassword(password: string): Promise<void> {
  const { error } = await getSupabase().auth.updateUser({ password });
  if (error) throw authError(error, 'Could not change the password. Please try again.');
}

/** Ends this browser's session only. Other devices stay signed in. */
export async function signOutLocal(): Promise<void> {
  await getSupabase().auth.signOut({ scope: 'local' });
}
