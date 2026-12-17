/**
 * public-referral-submit
 *
 * The only public door into the referral system, used by the anonymous form at /referral-form in the staff app.
 *
 *  GET   the clinics and orthodontists the form offers (active ones, from internal.public_form_choices).
 *  POST  multipart/form-data: a `payload` field (JSON), a `website` honeypot field, an optional `cf-turnstile-response`
 *        field and files `file-0`, `file-1`...
 *
 * Order of work for a POST:
 *  1. Method and size checks.
 *  2. Honeypot: a filled `website` field gets a fake reference and nothing is saved.
 *  3. Turnstile verification, only while TURNSTILE_SECRET_KEY is set (the captcha is optional until it is added).
 *  4. Schema validation. The schema mirrors src/public/contract.ts. Keep the two in step.
 *  4. File checks: size, declared type, and magic bytes (PDF, JPEG, PNG).
 *  5. internal.public_referral_create does the real work in one transaction: checks again, flags a likely duplicate (kept,
 *     never rejected or echoed back), inserts the referral and queues Coax #1 when texting is on. Nothing is sent: staff
 *     send Coax #1 from the work queue.
 *  6. Files go to private storage under <referral id>/<uuid>, then internal.public_referral_attach records them. A file that
 *     fails to upload leaves a note on the referral instead of failing the whole submission.
 *
 * The response carries the reference number only. Patient data is never echoed. The function never reads a table: it only
 * calls internal functions, which only the service role can run.
 */
import { z } from 'npm:zod@3.25.76';
import { corsHeaders, json as plainJson, serviceClient } from '../_shared/client.ts';

const MAX_FILE_BYTES = 2 * 1024 * 1024;
const MAX_FILES = 6; // matches src/public/options.ts
const BUCKET = 'referral-attachments';
const isoDate = z.string().regex(/^\d{4}-\d{2}-\d{2}$/);

// Mirror of publicReferralSchema in src/public/contract.ts. Keep in sync.
const publicReferralSchema = z
  .object({
    version: z.literal(1),
    submitter: z.enum(['practice', 'patient']),
    referralDate: isoDate.nullable(), // "Referring a patient" only: the day of the referral, today unless entered after the fact
    patient: z.object({
      firstName: z.string().min(1).max(60),
      lastName: z.string().min(1).max(60),
      dob: isoDate.nullable(), // a new patient request has none
      guardianName: z.string().max(120).nullable(),
      mobile: z.string().regex(/^04\d{8}$/),
      email: z.string().max(120).nullable(),
      street: z.string().min(3).max(120).nullable(),
      suburb: z.string().min(2).max(60).nullable(),
      postcode: z.string().regex(/^(\d{4})?$/),
    }),
    preferences: z.object({
      clinicId: z.string().min(1),
      orthodontistId: z.string().min(1),
      interpreterLanguage: z.string().max(60).nullable(),
      femaleOrthodontist: z.boolean(),
      urgentReason: z.string().max(500).nullable(),
      comments: z.string().max(1000).nullable(),
    }),
    referrer: z
      .object({
        firstName: z.string().min(1).max(60),
        lastName: z.string().min(1).max(60),
        practiceName: z.string().max(120).nullable(),
        phone: z.string().regex(/^0\d{9}$/),
        email: z.string().max(120),
        street: z.string().min(3).max(120),
        suburb: z.string().min(2).max(60),
      })
      .nullable(),
    attachments: z
      .array(
        z.object({
          kind: z.string().min(1).max(40),
          fileName: z.string().max(200),
          sizeBytes: z.number().int().positive().max(MAX_FILE_BYTES),
          mimeType: z.enum(['application/pdf', 'image/jpeg', 'image/png']),
        }),
      )
      .max(MAX_FILES),
    consent: z.literal(true),
  })
  .strict()
    .superRefine((v, ctx) => {
      // Each sender has its own required fields. A new patient request is only name, mobile, email, a branch and a message.
      const need = (ok: boolean, path: (string | number)[], message: string) => {
        if (!ok) ctx.addIssue({ code: z.ZodIssueCode.custom, path, message });
      };
      if (v.submitter === 'practice') {
        need(v.patient.dob !== null, ['patient', 'dob'], 'Date of birth is required.');
        need(v.patient.street !== null, ['patient', 'street'], 'Street address is required.');
        need(v.patient.suburb !== null, ['patient', 'suburb'], 'Suburb is required.');
        need(!!v.preferences.comments, ['preferences', 'comments'], 'The referral details are required.');
      } else {
        need(!!v.patient.email, ['patient', 'email'], 'Email is required.');
        need(!!v.preferences.comments, ['preferences', 'comments'], 'A message is required.');
        need(v.preferences.clinicId !== 'nearest', ['preferences', 'clinicId'], 'Choose a branch.');
      }
    });

type Payload = z.infer<typeof publicReferralSchema>;

const MAGIC: Record<string, number[][]> = {
  'application/pdf': [[0x25, 0x50, 0x44, 0x46]], // %PDF
  'image/jpeg': [[0xff, 0xd8, 0xff]],
  'image/png': [[0x89, 0x50, 0x4e, 0x47]],
};

function startsWith(bytes: Uint8Array, sig: number[]): boolean {
  return sig.every((b, i) => bytes[i] === b);
}

/**
 * Turnstile server-side check. The captcha is optional for now: with no TURNSTILE_SECRET_KEY the check is skipped (the
 * honeypot, validation and the flood guard in the database still apply). Setting the secret switches it on, and from then
 * on every submission needs a token that passes.
 */
async function verifyTurnstile(token: string | null, ip: string | null): Promise<boolean> {
  const secret = Deno.env.get('TURNSTILE_SECRET_KEY');
  if (!secret) return true;
  if (!token) return false;
  const body = new FormData();
  body.set('secret', secret);
  body.set('response', token);
  if (ip) body.set('remoteip', ip);
  const res = await fetch('https://challenges.cloudflare.com/turnstile/v0/siteverify', { method: 'POST', body });
  if (!res.ok) return false;
  const result = (await res.json()) as { success?: boolean };
  return result.success === true;
}

Deno.serve(async (req) => {
  // The form is served by the staff app, a different origin from this function, so the browser asks permission first.
  // Any origin may read the answer unless PUBLIC_FORM_ORIGINS lists the only ones that may. There are no cookies to protect.
  const cors = corsHeaders(req, 'PUBLIC_FORM_ORIGINS', '*');
  const json = (body: unknown, status = 200, extra: Record<string, string> = {}) => plainJson(body, status, { ...cors, ...extra });
  if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: cors });

  if (req.method === 'GET') {
    const { data, error } = await serviceClient().rpc('public_form_choices');
    if (error) {
      console.error('public_form_choices failed', error.message);
      return json({ error: 'The form could not load. Try again in a few minutes.' }, 500);
    }
    return json(data, 200, { 'cache-control': 'no-store' });
  }
  if (req.method !== 'POST') return json({ error: 'Method not allowed.' }, 405);

  const contentLength = Number(req.headers.get('content-length') ?? '0');
  if (contentLength > MAX_FILE_BYTES * MAX_FILES + 64 * 1024) return json({ error: 'The submission is too large.' }, 413);

  let form: FormData;
  try {
    form = await req.formData();
  } catch {
    return json({ error: 'Send the form as multipart form data.' }, 400);
  }

  // Honeypot: a hidden field no person can see. A bot that fills it gets a convincing answer and nothing is saved.
  const trap = form.get('website');
  if (typeof trap === 'string' && trap.trim() !== '') return json({ reference: 'REF-0000-000000' }, 201);

  const turnstileToken = form.get('cf-turnstile-response');
  const ip = req.headers.get('cf-connecting-ip');
  if (!(await verifyTurnstile(typeof turnstileToken === 'string' ? turnstileToken : null, ip))) {
    return json({ error: 'The security check did not pass. Refresh the page and try again.' }, 403);
  }

  const rawPayload = form.get('payload');
  if (typeof rawPayload !== 'string') return json({ error: 'The form is missing its details.' }, 400);
  let parsedJson: unknown;
  try {
    parsedJson = JSON.parse(rawPayload);
  } catch {
    return json({ error: 'The form details could not be read.' }, 400);
  }
  const checked = publicReferralSchema.safeParse(parsedJson);
  if (!checked.success) return json({ error: 'Check the highlighted details and try again.' }, 422);
  const payload: Payload = checked.data;

  // Files: count and declared metadata must match, then magic bytes must match the declared type.
  const files: File[] = [];
  for (let i = 0; i < payload.attachments.length; i += 1) {
    const f = form.get(`file-${i}`);
    if (!(f instanceof File)) return json({ error: 'A file is missing. Attach it again.' }, 422);
    const meta = payload.attachments[i];
    if (!meta || f.size > MAX_FILE_BYTES || f.size !== meta.sizeBytes || f.type !== meta.mimeType) {
      return json({ error: 'A file does not match its details. Attach it again.' }, 422);
    }
    const head = new Uint8Array(await f.slice(0, 8).arrayBuffer());
    const sigs = MAGIC[meta.mimeType] ?? [];
    if (!sigs.some((sig) => startsWith(head, sig))) return json({ error: 'A file is not a valid PDF, JPEG or PNG.' }, 422);
    files.push(f);
  }

  const client = serviceClient();
  const { data: created, error: createError } = await client.rpc('public_referral_create', { p: payload });
  if (createError || !created) {
    // 22023 is a choice the person can fix (for example a clinic that no longer exists). Everything else is ours.
    console.error('public_referral_create failed', createError?.code, createError?.message);
    if (createError?.code === '22023') return json({ error: 'Check the highlighted details and try again.' }, 422);
    if (createError?.code === '53300') return json({ error: 'The form is busy. Try again in a few minutes.' }, 429);
    return json({ error: 'The referral could not be saved. Try again in a few minutes.' }, 500);
  }
  const referral = created as { id: string; reference: string };

  // Files go to private storage under <referral id>/<uuid>, then the rows are recorded in one call.
  const uploaded: { path: string; fileName: string; sizeBytes: number; mimeType: string }[] = [];
  for (let i = 0; i < files.length; i += 1) {
    const f = files[i];
    const meta = payload.attachments[i];
    if (!f || !meta) continue;
    const path = `${referral.id}/${crypto.randomUUID()}`;
    const { error: uploadError } = await client.storage.from(BUCKET).upload(path, f, { contentType: meta.mimeType, upsert: false });
    if (uploadError) {
      console.error('attachment upload failed', uploadError.message);
      continue;
    }
    uploaded.push({ path, fileName: meta.fileName.replace(/[^A-Za-z0-9._ -]/g, '_').slice(0, 120) || 'attachment', sizeBytes: f.size, mimeType: meta.mimeType });
  }
  if (files.length > 0) {
    const { error: attachError } = await client.rpc('public_referral_attach', { p_referral: referral.id, p_files: uploaded, p_missing: files.length - uploaded.length });
    if (attachError) console.error('public_referral_attach failed', attachError.message);
  }

  return json({ reference: referral.reference }, 201);
});
