---
ontology: true
type: reference
domain: ethos-referrals
summary: How the staff app, with the public referral form route inside it, is built and deployed on Cloudflare, and what changes at go live
tags: [deployment, cloudflare, workers, supabase, go-live]
status: active
related: [README, DESIGN, PRODUCT]
relatedTo: [README, DESIGN, PRODUCT]
---

# Deploying Ethos Referrals

One app, one Cloudflare deployment. The anonymous referral form is a route inside the staff app at `/referral-form`. It is
outside the sign in guard and loaded on demand, so it adds nothing to the staff screens and staff code never runs on it.
Every other route needs a Supabase sign in.

| | |
|---|---|
| Cloudflare project | Worker `ethos-referrals` (`wrangler.toml`), built by Workers Builds from the GitHub repository |
| Hostname | `ethos-referrals.<account>.workers.dev` for now, then `referrals.<domain>` |
| Build and deploy | `npm run build`, then `npx wrangler deploy`. Output `dist` |
| Staff app | `/` and every other route. Sign in with a Supabase account |
| Public form | `/referral-form`. No sign in. No service worker is registered for visitors who open it |
| Data | Supabase only. The app holds no patient data of its own and does not build without `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY` |
| Headers | `public/_headers` for every route (CSP that allows the Supabase project and Turnstile, HSTS, noindex) |

## 1. Staff app

1. The Worker `ethos-referrals` is connected to the GitHub repository. Build command `npm run build`, deploy command
   `npx wrangler deploy`. `wrangler.toml` serves `./dist` and falls back to the app shell for every route that is not a file.
2. Build variables (Worker settings, Build, Variables and secrets). Vite reads them at build time:
   - `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY`: the project URL and the **publishable** key. Both are public by design.
   - Never put the service role key, a secret key or the database password in any `VITE_` variable. Everything with
     `VITE_` is visible to every visitor.
3. A local build reads `.env.local`, which is gitignored. Do not deploy a local build. Let Workers Builds build from GitHub.
4. `public/_headers` gives the security headers, including a content security policy that allows the Supabase project
   origin for requests (`connect-src`, including the `wss` origin) and for signed attachment images (`img-src`).
   Check after deploy: `curl -sI https://<staff app address>/` should show `X-Frame-Options: DENY`,
   `X-Robots-Tag: noindex, nofollow, noarchive` and the policy.
5. Optional: put Cloudflare Access (Zero Trust, a self hosted application, allow only the Ethos staff group) in front of
   a custom hostname. It is a second layer on top of the real sign in, not a replacement for it.

## 2. Public referral form

Nothing to deploy separately: it ships with the staff app. The address to share with referrers is
`https://<staff app address>/referral-form`.

- It reads the clinic and orthodontist choices from, and posts to, the Edge Function `public-referral-submit` at
  `<VITE_SUPABASE_URL>/functions/v1/public-referral-submit`. Set `VITE_REFERRAL_SUBMIT_URL` only to point it elsewhere.
- CORS: the function answers any origin, because the form sends no cookies or tokens. To restrict it, set the secret
  `PUBLIC_FORM_ORIGINS` to a comma separated list of origins.
- Protection today, without a captcha: server side validation, a hidden honeypot field (a filled field gets a fake reference
  and nothing is saved), and a database flood guard (100 online referrals in 10 minutes refuses more).
- The page is served with the staff `noindex` header, so search engines will not list it. Share the link directly.
- Add the captcha later in two steps, with no code change:
  1. Create a Turnstile widget in Cloudflare for the staff app hostname. Set the site key as the build variable
     `VITE_TURNSTILE_SITE_KEY` and redeploy. The form then shows the check and sends the token.
  2. Set the secret key with `supabase secrets set TURNSTILE_SECRET_KEY` (type the value at the prompt). From then on the function
     refuses every submission without a passing token. Set both together: the secret alone locks the form out.

## 3. Supabase

Everything is deployed with the Supabase CLI to the one production project. The full routine, the security model and the
tests are in `supabase/README.md`. In short:

- `supabase db push --remote --dry-run`, then `supabase db push --remote` for migrations.
- `supabase config diff`, then `supabase config push` for auth settings.
- `supabase functions deploy <name> --use-api --yes` for functions. `admin-set-user-status`, `public-referral-submit`,
  `coax-send` and `coax-webhook` are deployed. All four reach the database only through `internal.*` functions.
- Secrets with `supabase secrets set NAME`, typing the value at the prompt.

### Go live (end of Phase 3)

1. Set the Worker build variables `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY`. Without them the staff app shows a
   configuration error. Until they are set, do not let Workers Builds deploy this branch: the build that is live today may
   still be the old demo build.
2. Set `site_url` in `supabase/config.jsonc` to the deployed staff app address and add it to `additional_redirect_urls`,
   then `supabase config diff` and `supabase config push`. Confirmation and reset emails link to this address.
3. Confirm a confirmation email reaches an Ethos address that is not a member of the Supabase organisation. If it does
   not, invite the staff to the organisation or add a custom SMTP sender before anyone else registers.
4. Deploy from GitHub, then run the checks below.

## 4. Checks before go live

- `npm run typecheck` and `npm run build` pass. `npm run check:permissions` passes.
- Staff app: register and confirm an account, sign in, sign out, reset a password, and check that an Agent cannot open
  Settings. Install the PWA on a phone (Android and iOS), accept the update prompt on a new deploy, and confirm offline shell load.
- Public form: open `/referral-form` signed out, send a test referral and confirm the reference number appears and no
  patient data is echoed. Delete the test referral afterwards. Once the captcha is on, also confirm a submission without a
  token is refused.
- `curl -sI https://<staff app address>/referral-form` and check the security headers above.
- `supabase db advisors --remote --level info` shows only the findings recorded in `supabase/README.md`.

## Rollback

Cloudflare keeps every deployment. Roll back from the deployment list. Database migrations are not rolled back
automatically: add a new numbered migration to undo a change.
