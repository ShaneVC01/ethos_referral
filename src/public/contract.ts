/**
 * The contract between the public form (/referral-form) and the Edge Function `public-referral-submit`.
 * No React here: the form and the staff intake screen both import this file. The Edge Function has its own copy of the schema
 * (supabase/functions/public-referral-submit/index.ts). Keep the two in step.
 */
import { z } from 'zod';
import { ATTACHMENT_KINDS, MAX_FILE_BYTES, MAX_FILES, NEAREST_CLINIC, NEXT_AVAILABLE_ORTHO } from './options';

const isoDate = z.string().regex(/^\d{4}-\d{2}-\d{2}$/);

export const publicReferralSchema = z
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
      postcode: z.string().regex(/^(\d{4})?$/), // optional, as on the website form
    }),
    preferences: z.object({
      clinicId: z.string().min(1), // a clinic id, or NEAREST_CLINIC
      orthodontistId: z.string().min(1), // an orthodontist id, or NEXT_AVAILABLE_ORTHO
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
          kind: z.enum(ATTACHMENT_KINDS.map((k) => k.value) as [string, ...string[]]),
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

export type PublicReferralPayload = z.infer<typeof publicReferralSchema>;

export { NEAREST_CLINIC, NEXT_AVAILABLE_ORTHO };
