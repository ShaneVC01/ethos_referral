/** Attachment rules for the staff intake. PDF, JPEG or PNG, 50 MB each. The public form keeps its own 2 MB limit. */
export const ALLOWED_MIME = ['application/pdf', 'image/jpeg', 'image/png'] as const;
export const ACCEPTED_TYPES_LABEL_STAFF = 'Use a PDF, JPEG or PNG file';
export const MAX_FILE_BYTES = 50 * 1024 * 1024;
export const MAX_STAGED_FILES = 6;
