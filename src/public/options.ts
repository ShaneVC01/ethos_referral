/**
 * Fixed choices on the public form. The clinics and orthodontists are not listed here: the form asks the database for the
 * active ones (see choices.ts), so a clinic added or retired in Settings shows up on the form without a rebuild.
 */
export const NEAREST_CLINIC = 'nearest';
export const NEXT_AVAILABLE_ORTHO = 'next_available';

export const ATTACHMENT_KINDS = [
  { value: 'xray_opg', label: 'X-ray or OPG' },
  { value: 'referral_letter', label: 'Referral letter' },
  { value: 'other', label: 'Other' },
] as const;

export type AttachmentKind = (typeof ATTACHMENT_KINDS)[number]['value'];

export const ACCEPTED_FILE_TYPES = ['application/pdf', 'image/jpeg', 'image/png'] as const;
export const MAX_FILE_BYTES = 2 * 1024 * 1024;
export const MAX_FILES = 6;
