/**
 * Form state, validation and payload building for the public referral form, which is one page.
 * Pure functions only. ReferForm.tsx owns the React state and calls these.
 */
import { differenceInYears, isAfter, startOfDay } from 'date-fns';
import { digitsOnly, isAuMobile, isAuPhone, parseAuDate } from '@/domain/helpers';
import { MAX_FILE_BYTES, NEAREST_CLINIC, NEXT_AVAILABLE_ORTHO, type AttachmentKind } from './options';
import { EMAIL_PATTERN, NAME_PATTERN, digitsOf } from './format';
import { publicReferralSchema, type PublicReferralPayload } from './contract';

/** 'patient' is the website's "New patient appointment request", 'practice' is "Referring a patient". */
export type Submitter = 'practice' | 'patient';

export interface UploadedFile {
  id: string;
  fileName: string;
  sizeBytes: number;
  mimeType: 'application/pdf' | 'image/jpeg' | 'image/png';
  kind: AttachmentKind;
  status: 'reading' | 'ready' | 'error';
  progress: number; // 0 to 100 while the file is being checked
  error: string | null;
  /** The file itself, held in memory only until the form is sent. */
  file: File;
}

export interface FormState {
  submitter: Submitter | null;
  patient: {
    firstName: string;
    lastName: string;
    dob: string; // typed DD/MM/YYYY
    guardianName: string;
    mobile: string; // typed, masked
    email: string;
    street: string;
    suburb: string;
    postcode: string;
  };
  preferences: {
    clinicId: string;
    orthodontistId: string;
    /** The date of the referral, ISO. It defaults to today and can be set earlier when a referral is entered after the fact. */
    referralDate: string;
    needsInterpreter: boolean;
    interpreterLanguage: string;
    femaleOrthodontist: boolean;
    isUrgent: boolean;
    urgentReason: string;
    comments: string;
  };
  /** The person referring, as on the website form ("Referred by"), at a practice. */
  referrer: {
    firstName: string;
    lastName: string;
    practiceName: string;
    phone: string;
    email: string;
    street: string;
    suburb: string;
  };
  consent: boolean;
}

/** Today as YYYY-MM-DD in the browser's own time zone. */
export function todayIso(now: Date = new Date()): string {
  return `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, '0')}-${String(now.getDate()).padStart(2, '0')}`;
}

export const EMPTY_FORM: FormState = {
  submitter: null,
  patient: { firstName: '', lastName: '', dob: '', guardianName: '', mobile: '', email: '', street: '', suburb: '', postcode: '' },
  preferences: {
    clinicId: NEAREST_CLINIC,
    orthodontistId: NEXT_AVAILABLE_ORTHO,
    referralDate: todayIso(),
    needsInterpreter: false,
    interpreterLanguage: '',
    femaleOrthodontist: false,
    isUrgent: false,
    urgentReason: '',
    comments: '',
  },
  referrer: { firstName: '', lastName: '', practiceName: '', phone: '', email: '', street: '', suburb: '' },
  consent: false,
};

export type Errors = Record<string, string>;

/** The age in whole years from a typed DD/MM/YYYY date, or null when it is not a valid date. */
export function ageFromTypedDob(raw: string, today: Date = new Date()): number | null {
  const iso = parseAuDate(raw);
  if (!iso) return null;
  return differenceInYears(today, new Date(`${iso}T00:00:00`));
}

function isFutureIso(iso: string, today: Date): boolean {
  return isAfter(startOfDay(new Date(`${iso}T00:00:00`)), startOfDay(today));
}

/** Every rule on the page, for the chosen sender. Keys match the field ids in ReferForm (FIELD_IDS). */
export function validateForm(state: FormState, today: Date = new Date()): Errors {
  const errors: Errors = {};

  if (!state.submitter) {
    errors['submitter'] = 'Choose what you are sending.';
    return errors;
  }

  // A new patient request is a short message: name, mobile, email, the nearest branch and what we can help with.
  if (state.submitter === 'patient') {
    const p = state.patient;
    const pr = state.preferences;
    if (!p.firstName.trim()) errors['patient.firstName'] = 'Enter your first name.';
    else if (!NAME_PATTERN.test(p.firstName.trim())) errors['patient.firstName'] = 'Use letters only. Apostrophes and hyphens are fine.';
    if (!p.lastName.trim()) errors['patient.lastName'] = 'Enter your last name.';
    else if (!NAME_PATTERN.test(p.lastName.trim())) errors['patient.lastName'] = 'Use letters only. Apostrophes and hyphens are fine.';
    if (!isAuMobile(p.mobile)) errors['patient.mobile'] = 'Enter a mobile number starting 04, with 10 digits.';
    if (!EMAIL_PATTERN.test(p.email.trim())) errors['patient.email'] = 'Enter an email address like name@example.com.';
    if (pr.clinicId === NEAREST_CLINIC) errors['preferences.clinicId'] = 'Select the nearest branch.';
    if (!pr.comments.trim()) errors['preferences.comments'] = 'Tell us how we can help.';
    else if (pr.comments.length > 1000) errors['preferences.comments'] = 'Keep this under 1,000 characters.';
    if (!state.consent) errors['consent'] = 'Tick the consent box before you send your message.';
    return errors;
  }

  // "Referring a patient", in page order: who it is for and when, the patient, then the person referring.
  const pr = state.preferences;
  if (pr.clinicId === NEAREST_CLINIC && pr.orthodontistId === NEXT_AVAILABLE_ORTHO) {
    errors['preferences.orthodontistId'] = 'Choose an orthodontist, a branch or both.';
  }
  if (!pr.referralDate) errors['preferences.referralDate'] = 'Enter the date of the referral as DD/MM/YYYY, or choose Today.';
  else if (isFutureIso(pr.referralDate, today)) errors['preferences.referralDate'] = 'This date is in the future. Check the date.';
  else if (differenceInYears(today, new Date(`${pr.referralDate}T00:00:00`)) >= 1) errors['preferences.referralDate'] = 'This date is more than a year ago. Check the year.';

  const p = state.patient;
  const first = p.firstName.trim();
  const last = p.lastName.trim();
  if (!first) errors['patient.firstName'] = 'Enter the patient first name.';
  else if (!NAME_PATTERN.test(first)) errors['patient.firstName'] = 'Use letters only. Apostrophes and hyphens are fine.';
  if (!last) errors['patient.lastName'] = 'Enter the patient last name.';
  else if (!NAME_PATTERN.test(last)) errors['patient.lastName'] = 'Use letters only. Apostrophes and hyphens are fine.';

  const dobIso = parseAuDate(p.dob);
  if (!p.dob.trim()) {
    errors['patient.dob'] = 'Enter the date of birth as DD/MM/YYYY.';
  } else if (!dobIso) {
    errors['patient.dob'] = 'Enter a real date as DD/MM/YYYY, for example 04/11/2014.';
  } else if (isFutureIso(dobIso, today)) {
    errors['patient.dob'] = 'This date is in the future. Check the year.';
  } else if (differenceInYears(today, new Date(`${dobIso}T00:00:00`)) >= 120) {
    errors['patient.dob'] = 'Check the year of birth.';
  }

  const age = ageFromTypedDob(p.dob, today);
  if (age !== null && age < 18 && !p.guardianName.trim()) {
    errors['patient.guardianName'] = 'Enter the parent or guardian name, because the patient is under 18.';
  }

  if (!isAuMobile(p.mobile)) errors['patient.mobile'] = 'Enter a mobile number starting 04, with 10 digits.';

  if (p.email.trim() && !EMAIL_PATTERN.test(p.email.trim())) {
    errors['patient.email'] = 'Enter an email address like name@example.com or leave this blank.';
  }

  if (p.street.trim().length < 3) errors['patient.street'] = 'Enter the street address.';
  if (!p.suburb.trim()) errors['patient.suburb'] = 'Enter the suburb.';
  if (p.postcode.trim() && !/^\d{4}$/.test(p.postcode.trim())) errors['patient.postcode'] = 'Enter a 4 digit postcode or leave this blank.';

  if (!pr.comments.trim()) errors['preferences.comments'] = 'Enter the referral details, for example why you are referring this patient.';
  else if (pr.comments.length > 1000) errors['preferences.comments'] = 'Keep comments under 1,000 characters.';
  if (pr.needsInterpreter && !pr.interpreterLanguage.trim()) {
    errors['preferences.interpreterLanguage'] = 'Tell us the language, so we can arrange an interpreter.';
  }
  if (pr.isUrgent && !pr.urgentReason.trim()) {
    errors['preferences.urgentReason'] = 'Tell us why this is urgent, so the team can prioritise it.';
  }

  if (state.submitter === 'practice') {
    const r = state.referrer;
    if (!r.firstName.trim()) errors['referrer.firstName'] = 'Enter your first name.';
    else if (!NAME_PATTERN.test(r.firstName.trim())) errors['referrer.firstName'] = 'Use letters only. Apostrophes and hyphens are fine.';
    if (!r.lastName.trim()) errors['referrer.lastName'] = 'Enter your last name.';
    else if (!NAME_PATTERN.test(r.lastName.trim())) errors['referrer.lastName'] = 'Use letters only. Apostrophes and hyphens are fine.';
    if (!isAuPhone(r.phone)) errors['referrer.phone'] = 'Enter the practice phone with 10 digits, for example 07 3123 4567.';
    if (!EMAIL_PATTERN.test(r.email.trim())) errors['referrer.email'] = 'Enter the practice email address.';
    if (r.street.trim().length < 3) errors['referrer.street'] = 'Enter the practice street address.';
    if (r.suburb.trim().length < 2) errors['referrer.suburb'] = 'Enter the practice suburb.';
  }

  if (!state.consent) errors['consent'] = 'Tick the consent box before you send the referral.';

  return errors;
}

/** Builds the payload for the transport. Throws when a value is missing or out of shape. */
export function buildPayload(state: FormState, files: UploadedFile[]): PublicReferralPayload {
  if (!state.submitter) throw new Error('Choose who is submitting the referral.');
  const isPractice = state.submitter === 'practice';
  // A new patient request has no date of birth, address, guardian, orthodontist choice or extras.
  const dobIso = isPractice ? parseAuDate(state.patient.dob) : null;
  if (isPractice && !dobIso) throw new Error('The date of birth is not valid.');
  const age = ageFromTypedDob(state.patient.dob) ?? 99;

  const payload = {
    version: 1 as const,
    submitter: state.submitter,
    referralDate: isPractice ? state.preferences.referralDate : null,
    patient: {
      firstName: state.patient.firstName.trim(),
      lastName: state.patient.lastName.trim(),
      dob: dobIso,
      guardianName: isPractice && age < 18 && state.patient.guardianName.trim() ? state.patient.guardianName.trim() : null,
      mobile: digitsOf(state.patient.mobile),
      email: state.patient.email.trim() || null,
      street: isPractice ? state.patient.street.trim() : null,
      suburb: isPractice ? state.patient.suburb.trim() : null,
      postcode: isPractice ? state.patient.postcode.trim() : '',
    },
    preferences: {
      clinicId: state.preferences.clinicId,
      orthodontistId: isPractice ? state.preferences.orthodontistId : NEXT_AVAILABLE_ORTHO,
      interpreterLanguage: isPractice && state.preferences.needsInterpreter ? state.preferences.interpreterLanguage.trim() : null,
      femaleOrthodontist: isPractice && state.preferences.femaleOrthodontist,
      urgentReason: isPractice && state.preferences.isUrgent ? state.preferences.urgentReason.trim() : null,
      comments: state.preferences.comments.trim() || null,
    },
    referrer: isPractice
      ? {
          firstName: state.referrer.firstName.trim(),
          lastName: state.referrer.lastName.trim(),
          practiceName: state.referrer.practiceName.trim() || null,
          phone: digitsOnly(state.referrer.phone) ?? '',
          email: state.referrer.email.trim(),
          street: state.referrer.street.trim(),
          suburb: state.referrer.suburb.trim(),
        }
      : null,
    attachments: files
      .filter((f) => f.status === 'ready')
      .map((f) => ({
        kind: f.kind,
        fileName: f.fileName,
        sizeBytes: Math.min(f.sizeBytes, MAX_FILE_BYTES),
        mimeType: f.mimeType,
      })),
    consent: true as const,
  };

  return publicReferralSchema.parse(payload);
}
