/**
 * The one place the public form sends a referral. ReferForm calls submitPublicReferral and nothing else.
 *
 * It POSTs multipart form data to the Edge Function `public-referral-submit`: the payload as JSON, the Turnstile token and
 * the files. The function checks the token, the details and the files, then saves the referral and returns its reference.
 * Nothing about the patient is stored in this browser.
 */
import type { PublicReferralPayload } from './contract';

/** Where the form posts and reads its choices. VITE_REFERRAL_SUBMIT_URL wins, otherwise it is built from the project URL. */
export function submitUrl(): string | null {
  const explicit = import.meta.env.VITE_REFERRAL_SUBMIT_URL;
  if (explicit) return explicit;
  const project = import.meta.env.VITE_SUPABASE_URL;
  return project ? `${project.replace(/\/$/, '')}/functions/v1/public-referral-submit` : null;
}

export interface SubmitResult {
  /** The only thing shown back to the person after sending. */
  reference: string;
}

export async function submitPublicReferral(
  payload: PublicReferralPayload,
  files: File[],
  turnstileToken: string | null,
  honeypot: string,
): Promise<SubmitResult> {
  const url = submitUrl();
  if (!url) throw new Error('The form is not connected yet. Please try again later.');
  const body = new FormData();
  body.set('payload', JSON.stringify(payload));
  if (turnstileToken) body.set('cf-turnstile-response', turnstileToken);
  body.set('website', honeypot);
  files.forEach((file, i) => body.set(`file-${i}`, file, file.name));

  let res: Response;
  try {
    res = await fetch(url, { method: 'POST', body });
  } catch {
    throw new Error('We could not send your referral. Check your connection and try again. Your details are still here.');
  }
  const data = (await res.json().catch(() => null)) as { reference?: string; error?: string } | null;
  if (!res.ok || !data?.reference) {
    throw new Error(data?.error ?? 'We could not send your referral. Your details are still here. Try again.');
  }
  return { reference: data.reference };
}
