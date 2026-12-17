/// <reference types="vite/client" />
/// <reference types="vite-plugin-pwa/client" />

interface ImportMetaEnv {
  /** https://<project-ref>.supabase.co. Public. */
  readonly VITE_SUPABASE_URL?: string;
  /** The publishable (anon) key. Public by design. Never the service role or secret key. */
  readonly VITE_SUPABASE_ANON_KEY?: string;
  /** The public form's Turnstile site key. Public by design. The secret key lives in Supabase secrets only. */
  readonly VITE_TURNSTILE_SITE_KEY?: string;
  /** Optional: the public-referral-submit address. Defaults to <VITE_SUPABASE_URL>/functions/v1/public-referral-submit. */
  readonly VITE_REFERRAL_SUBMIT_URL?: string;
}
