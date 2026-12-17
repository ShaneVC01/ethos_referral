import type { ReactNode } from 'react';
import { subDays } from 'date-fns';
import { CalendarDateField } from './CalendarDateField';
import { ageFromTypedDob, todayIso, type FormState, type UploadedFile } from './form';
import { maskDateInput, maskPhoneInput } from './format';
import { ATTACHMENT_KINDS, MAX_FILES, NEAREST_CLINIC, NEXT_AVAILABLE_ORTHO, type AttachmentKind } from './options';
import type { Choices } from './choices';
import { Turnstile, TURNSTILE_SITE_KEY } from './Turnstile';
import { CheckField, ChoiceGroup, FieldShell, PublicButton, SelectField, TextField, TextareaField } from './fields';

/**
 * The sections of the one page referral form. Fields follow the Ethos website form (ethosorthodontics.com.au/dentist-referral):
 * orthodontist and branch, the patient (name, date of birth, address, phone, comments), and "Referred by" (name, address, phone,
 * email) with files. The extras the clinics rely on (guardian, interpreter, urgency, consent) stay.
 */
export interface SectionProps {
  state: FormState;
  patch: (fn: (s: FormState) => FormState) => void;
  errorFor: (key: string) => string | undefined;
  touch: (key: string) => void;
}

/** A numbered, titled block of the page. */
export function FormSection({ number, title, intro, children }: { number: number; title: string; intro?: ReactNode; children: ReactNode }) {
  const id = `section-${number}`;
  return (
    <section aria-labelledby={id} className="public-section">
      <h2 id={id} className="public-section-title">
        <span className="public-section-number" aria-hidden="true">
          {number}
        </span>
        {title}
      </h2>
      {intro ? <p className="-mt-2 text-base leading-relaxed text-ink-muted">{intro}</p> : null}
      <div className="flex flex-col gap-5">{children}</div>
    </section>
  );
}

/* ---------- Who ---------- */

export function WhoSection({ state, patch, errorFor, touch }: SectionProps) {
  return (
    <ChoiceGroup
      name="submitter"
      legend="Are you submitting this for:"
      value={state.submitter}
      onChange={(value) => patch((s) => ({ ...s, submitter: value as FormState['submitter'] }))}
      onBlur={() => touch('submitter')}
      error={errorFor('submitter')}
      options={[
        {
          value: 'patient',
          label: 'New patient appointment request',
          description: 'You are the patient, or the parent or guardian, and want to book an appointment.',
        },
        {
          value: 'practice',
          label: 'Referring a patient',
          description: 'You are a dentist or practice referring a patient to Ethos.',
        },
      ]}
    />
  );
}

/* ---------- Referred by (practice only) ---------- */

export function ReferrerSection({ state, patch, errorFor, touch }: SectionProps) {
  const r = state.referrer;
  const setRef = (key: keyof FormState['referrer'], value: string) => patch((s) => ({ ...s, referrer: { ...s.referrer, [key]: value } }));
  return (
    <>
      <div className="grid gap-5 sm:grid-cols-2">
        <TextField
          id="ref-firstName"
          label="Your first name"
          autoComplete="given-name"
          autoCapitalize="words"
          spellCheck={false}
          value={r.firstName}
          onChange={(e) => setRef('firstName', e.target.value)}
          onBlur={() => touch('referrer.firstName')}
          error={errorFor('referrer.firstName')}
        />
        <TextField
          id="ref-lastName"
          label="Your last name"
          autoComplete="family-name"
          autoCapitalize="words"
          spellCheck={false}
          value={r.lastName}
          onChange={(e) => setRef('lastName', e.target.value)}
          onBlur={() => touch('referrer.lastName')}
          error={errorFor('referrer.lastName')}
        />
      </div>
      <TextField
        id="ref-practiceName"
        label="Practice name"
        optional
        hint="For example Smith Dental."
        autoComplete="organization"
        value={r.practiceName}
        onChange={(e) => setRef('practiceName', e.target.value)}
        onBlur={() => touch('referrer.practiceName')}
        error={errorFor('referrer.practiceName')}
      />
      <div className="grid gap-5 sm:grid-cols-2">
        <TextField
          id="ref-phone"
          label="Practice phone"
          inputMode="tel"
          autoComplete="tel"
          placeholder="07 xxxx xxxx"
          maxLength={12}
          value={r.phone}
          onChange={(e) => setRef('phone', maskPhoneInput(e.target.value))}
          onBlur={() => touch('referrer.phone')}
          error={errorFor('referrer.phone')}
        />
        <TextField
          id="ref-email"
          label="Practice email"
          inputMode="email"
          autoComplete="email"
          spellCheck={false}
          value={r.email}
          onChange={(e) => setRef('email', e.target.value)}
          onBlur={() => touch('referrer.email')}
          error={errorFor('referrer.email')}
        />
      </div>
      <div className="grid gap-5 sm:grid-cols-[1fr_1fr]">
        <TextField
          id="ref-street"
          label="Practice street address"
          autoComplete="address-line1"
          value={r.street}
          onChange={(e) => setRef('street', e.target.value)}
          onBlur={() => touch('referrer.street')}
          error={errorFor('referrer.street')}
        />
        <TextField
          id="ref-suburb"
          label="Practice suburb"
          autoComplete="address-level2"
          value={r.suburb}
          onChange={(e) => setRef('suburb', e.target.value)}
          onBlur={() => touch('referrer.suburb')}
          error={errorFor('referrer.suburb')}
        />
      </div>
    </>
  );
}

/* ---------- Patient ---------- */

export function PatientSection({ state, patch, errorFor, touch }: SectionProps) {
  const p = state.patient;
  const setPatient = (key: keyof FormState['patient'], value: string) => patch((s) => ({ ...s, patient: { ...s.patient, [key]: value } }));
  const pr = state.preferences;
  const setPref = <K extends keyof FormState['preferences']>(key: K, value: FormState['preferences'][K]) =>
    patch((s) => ({ ...s, preferences: { ...s.preferences, [key]: value } }));
  const age = ageFromTypedDob(p.dob);
  const under18 = age !== null && age < 18;

  return (
    <>
      <div className="grid gap-5 sm:grid-cols-2">
        <TextField
          id="patient-firstName"
          label="First name"
          autoComplete="off"
          autoCapitalize="words"
          spellCheck={false}
          value={p.firstName}
          onChange={(e) => setPatient('firstName', e.target.value)}
          onBlur={() => touch('patient.firstName')}
          error={errorFor('patient.firstName')}
        />
        <TextField
          id="patient-lastName"
          label="Last name"
          autoComplete="off"
          autoCapitalize="words"
          spellCheck={false}
          value={p.lastName}
          onChange={(e) => setPatient('lastName', e.target.value)}
          onBlur={() => touch('patient.lastName')}
          error={errorFor('patient.lastName')}
        />
      </div>

      <div className="grid gap-5 sm:grid-cols-2">
        <TextField
          id="patient-dob"
          label="Date of birth"
          hint="For example 04/11/2014."
          inputMode="numeric"
          autoComplete="off"
          placeholder="DD/MM/YYYY"
          maxLength={10}
          value={p.dob}
          onChange={(e) => setPatient('dob', maskDateInput(e.target.value))}
          onBlur={() => touch('patient.dob')}
          error={errorFor('patient.dob')}
        />
        <TextField
          id="patient-mobile"
          label="Mobile number"
          hint="We text the patient from this number."
          inputMode="tel"
          autoComplete="tel"
          placeholder="04xx xxx xxx"
          maxLength={12}
          value={p.mobile}
          onChange={(e) => setPatient('mobile', maskPhoneInput(e.target.value))}
          onBlur={() => touch('patient.mobile')}
          error={errorFor('patient.mobile')}
        />
      </div>

      {under18 || p.guardianName ? (
        <TextField
          id="patient-guardianName"
          label="Parent or guardian name"
          hint="Needed because the patient is under 18."
          autoComplete="name"
          value={p.guardianName}
          onChange={(e) => setPatient('guardianName', e.target.value)}
          onBlur={() => touch('patient.guardianName')}
          error={errorFor('patient.guardianName')}
        />
      ) : null}

      <TextField
        id="patient-email"
        label="Email address"
        optional
        inputMode="email"
        autoComplete="email"
        spellCheck={false}
        value={p.email}
        onChange={(e) => setPatient('email', e.target.value)}
        onBlur={() => touch('patient.email')}
        error={errorFor('patient.email')}
      />

      <TextField
        id="patient-street"
        label="Street address"
        autoComplete="address-line1"
        value={p.street}
        onChange={(e) => setPatient('street', e.target.value)}
        onBlur={() => touch('patient.street')}
        error={errorFor('patient.street')}
      />
      <div className="grid gap-5 sm:grid-cols-[1fr_9rem]">
        <TextField
          id="patient-suburb"
          label="Suburb"
          autoComplete="address-level2"
          value={p.suburb}
          onChange={(e) => setPatient('suburb', e.target.value)}
          onBlur={() => touch('patient.suburb')}
          error={errorFor('patient.suburb')}
        />
        <TextField
          id="patient-postcode"
          label="Postcode"
          optional
          inputMode="numeric"
          autoComplete="postal-code"
          maxLength={4}
          value={p.postcode}
          onChange={(e) => setPatient('postcode', e.target.value.replace(/\D/g, '').slice(0, 4))}
          onBlur={() => touch('patient.postcode')}
          error={errorFor('patient.postcode')}
        />
      </div>

      <div className="flex flex-col gap-1">
        <TextareaField
          id="pref-comments"
          label="Comments"
          hint="The reason for the referral and anything we should know."
          rows={5}
          maxLength={1000}
          value={pr.comments}
          onChange={(e) => setPref('comments', e.target.value)}
          onBlur={() => touch('preferences.comments')}
          error={errorFor('preferences.comments')}
        />
        <p className="text-right text-sm tabular text-ink-muted" aria-live="polite">
          {pr.comments.length} of 1,000
        </p>
      </div>

      <fieldset className="flex flex-col gap-4">
        <legend className="mb-2 text-base font-semibold text-ink">Anything we should arrange?</legend>

        <CheckField
          id="pref-interpreter"
          checked={pr.needsInterpreter}
          onChange={(v) => setPref('needsInterpreter', v)}
          label="The patient or parent needs an interpreter"
        />
        {pr.needsInterpreter ? (
          <TextField
            id="pref-interpreterLanguage"
            label="Language"
            autoComplete="off"
            value={pr.interpreterLanguage}
            onChange={(e) => setPref('interpreterLanguage', e.target.value)}
            onBlur={() => touch('preferences.interpreterLanguage')}
            error={errorFor('preferences.interpreterLanguage')}
          />
        ) : null}

        <CheckField
          id="pref-female"
          checked={pr.femaleOrthodontist}
          onChange={(v) => setPref('femaleOrthodontist', v)}
          label="Request a female orthodontist"
          description="We will try to match this, but it cannot always be guaranteed."
        />

        <CheckField
          id="pref-urgent"
          checked={pr.isUrgent}
          onChange={(v) => setPref('isUrgent', v)}
          label="This is urgent"
          description="For example pain, trauma or a treatment that cannot wait."
        />
        {pr.isUrgent ? (
          <TextareaField
            id="pref-urgentReason"
            label="Why is it urgent?"
            rows={3}
            value={pr.urgentReason}
            onChange={(e) => setPref('urgentReason', e.target.value)}
            onBlur={() => touch('preferences.urgentReason')}
            error={errorFor('preferences.urgentReason')}
          />
        ) : null}
      </fieldset>

    </>
  );
}

/* ---------- Appointment ---------- */

export function AppointmentSection({ state, patch, errorFor, touch, choices }: SectionProps & { choices: Choices }) {
  const pr = state.preferences;
  const setPref = <K extends keyof FormState['preferences']>(key: K, value: FormState['preferences'][K]) =>
    patch((s) => ({ ...s, preferences: { ...s.preferences, [key]: value } }));

  return (
    <>
      <div className="grid gap-5 sm:grid-cols-[1fr_1fr_11.5rem]">
        <SelectField
          id="pref-ortho"
          label="Orthodontist"
          value={pr.orthodontistId === NEXT_AVAILABLE_ORTHO ? '' : pr.orthodontistId}
          onChange={(e) => setPref('orthodontistId', e.target.value || NEXT_AVAILABLE_ORTHO)}
          onBlur={() => touch('preferences.orthodontistId')}
          error={errorFor('preferences.orthodontistId')}
        >
          <option value="">Choose one</option>
          {choices.orthodontists.map((o) => (
            <option key={o.id} value={o.id}>
              {o.name}
            </option>
          ))}
        </SelectField>
        <SelectField
          id="pref-clinic"
          label="Branch"
          value={pr.clinicId === NEAREST_CLINIC ? '' : pr.clinicId}
          onChange={(e) => setPref('clinicId', e.target.value || NEAREST_CLINIC)}
        >
          <option value="">Choose one</option>
          {choices.clinics.map((b) => (
            <option key={b.id} value={b.id}>
              {b.name}
            </option>
          ))}
        </SelectField>
        <CalendarDateField
          id="pref-date"
          label="Date of referral"
          max={todayIso()}
          min={todayIso(subDays(new Date(), 365))}
          value={pr.referralDate}
          onChange={(v) => setPref('referralDate', v)}
          onBlur={() => touch('preferences.referralDate')}
          error={errorFor('preferences.referralDate')}
        />
      </div>
      <p className="-mt-2 text-sm text-ink-muted">Choose an orthodontist, a branch or both. The date is today unless you are entering an earlier referral.</p>

    </>
  );
}

/* ---------- New patient appointment request ---------- */

/** The short form for someone booking for themselves: name, mobile, email, the nearest branch and what we can help with. */
export function RequestSection({ state, patch, errorFor, touch, choices }: SectionProps & { choices: Choices }) {
  const p = state.patient;
  const pr = state.preferences;
  const setPatient = (key: keyof FormState['patient'], value: string) => patch((s) => ({ ...s, patient: { ...s.patient, [key]: value } }));
  const setPref = <K extends keyof FormState['preferences']>(key: K, value: FormState['preferences'][K]) =>
    patch((s) => ({ ...s, preferences: { ...s.preferences, [key]: value } }));

  return (
    <>
      <div className="grid gap-5 sm:grid-cols-2">
        <TextField
          id="patient-firstName"
          label="First name"
          autoComplete="given-name"
          autoCapitalize="words"
          spellCheck={false}
          value={p.firstName}
          onChange={(e) => setPatient('firstName', e.target.value)}
          onBlur={() => touch('patient.firstName')}
          error={errorFor('patient.firstName')}
        />
        <TextField
          id="patient-lastName"
          label="Last name"
          autoComplete="family-name"
          autoCapitalize="words"
          spellCheck={false}
          value={p.lastName}
          onChange={(e) => setPatient('lastName', e.target.value)}
          onBlur={() => touch('patient.lastName')}
          error={errorFor('patient.lastName')}
        />
      </div>
      <div className="grid gap-5 sm:grid-cols-2">
        <TextField
          id="patient-mobile"
          label="Mobile number"
          inputMode="tel"
          autoComplete="tel"
          placeholder="04xx xxx xxx"
          maxLength={12}
          value={p.mobile}
          onChange={(e) => setPatient('mobile', maskPhoneInput(e.target.value))}
          onBlur={() => touch('patient.mobile')}
          error={errorFor('patient.mobile')}
        />
        <TextField
          id="patient-email"
          label="Email address"
          inputMode="email"
          autoComplete="email"
          spellCheck={false}
          value={p.email}
          onChange={(e) => setPatient('email', e.target.value)}
          onBlur={() => touch('patient.email')}
          error={errorFor('patient.email')}
        />
      </div>
      <SelectField
        id="pref-clinic"
        label="Select the nearest branch"
        value={pr.clinicId === NEAREST_CLINIC ? '' : pr.clinicId}
        onChange={(e) => setPref('clinicId', e.target.value || NEAREST_CLINIC)}
        onBlur={() => touch('preferences.clinicId')}
        error={errorFor('preferences.clinicId')}
      >
        <option value="">Select a branch</option>
        {choices.clinics.map((b) => (
          <option key={b.id} value={b.id}>
            {b.name}
          </option>
        ))}
      </SelectField>
      <div className="flex flex-col gap-1">
        <TextareaField
          id="pref-comments"
          label="What can we help you with?"
          rows={5}
          maxLength={1000}
          value={pr.comments}
          onChange={(e) => setPref('comments', e.target.value)}
          onBlur={() => touch('preferences.comments')}
          error={errorFor('preferences.comments')}
        />
        <p className="text-right text-sm tabular text-ink-muted" aria-live="polite">
          {pr.comments.length} of 1,000
        </p>
      </div>
    </>
  );
}

/* ---------- Files ---------- */

export interface FilesSectionProps {
  files: UploadedFile[];
  onAddFiles: (list: FileList) => void;
  onRemoveFile: (id: string) => void;
  onKindChange: (id: string, kind: AttachmentKind) => void;
}

export function FilesSection({ files, onAddFiles, onRemoveFile, onKindChange }: FilesSectionProps) {
  const fullUp = files.length >= MAX_FILES;
  return (
    <>
      <FieldShell
        id="files-input"
        label="Referral letter, X-rays or OPG"
        optional
        hint={`PDF, JPEG or PNG. Up to 2 MB each, and up to ${MAX_FILES} files. Attaching them saves a call back.`}
      >
        <input
          id="files-input"
          type="file"
          accept="application/pdf,image/jpeg,image/png"
          multiple
          disabled={fullUp}
          aria-describedby="files-input-hint"
          className="min-h-12 w-full rounded-control border border-line bg-surface py-2 text-base text-ink file:mr-3 file:rounded-control file:border-0 file:bg-panel file:px-3 file:py-2 file:text-sm file:font-medium file:text-ink disabled:text-ink-disabled"
          onChange={(e) => {
            if (e.target.files?.length) onAddFiles(e.target.files);
            e.target.value = '';
          }}
        />
      </FieldShell>
      {files.length > 0 ? (
        <ul className="flex flex-col gap-3" aria-label="Files added">
          {files.map((f) => (
            <li key={f.id} className="flex flex-col gap-2 rounded-panel border border-line bg-surface p-4">
              <div className="flex items-start justify-between gap-3">
                <div className="min-w-0">
                  <p className="truncate text-base font-semibold text-ink">{f.fileName}</p>
                  <p className="tabular text-sm text-ink-muted">{formatSize(f.sizeBytes)}</p>
                </div>
                <PublicButton variant="text" onClick={() => onRemoveFile(f.id)} aria-label={`Remove ${f.fileName}`}>
                  Remove
                </PublicButton>
              </div>
              {f.status === 'reading' ? (
                <div className="flex flex-col gap-1">
                  <div
                    role="progressbar"
                    aria-label={`Checking ${f.fileName}`}
                    aria-valuemin={0}
                    aria-valuemax={100}
                    aria-valuenow={f.progress}
                    className="h-1.5 overflow-hidden rounded-pill bg-line-subtle"
                  >
                    <div className="h-full bg-accent transition-[width] duration-[var(--duration-fast)]" style={{ width: `${f.progress}%` }} />
                  </div>
                  <p className="text-sm text-ink-muted">Checking the file, {f.progress}%</p>
                </div>
              ) : null}
              {f.status === 'error' ? (
                <p role="alert" className="text-sm font-medium text-danger">
                  {f.error}
                </p>
              ) : null}
              {f.status === 'ready' ? (
                <label className="flex flex-col gap-1.5 text-sm text-ink-muted">
                  What is this file?
                  <select
                    value={f.kind}
                    onChange={(e) => onKindChange(f.id, e.target.value as AttachmentKind)}
                    className="h-11 rounded-control border border-line bg-surface px-3 text-base text-ink hover:border-line-strong"
                  >
                    {ATTACHMENT_KINDS.map((k) => (
                      <option key={k.value} value={k.value}>
                        {k.label}
                      </option>
                    ))}
                  </select>
                </label>
              ) : null}
            </li>
          ))}
        </ul>
      ) : null}
    </>
  );
}

function formatSize(bytes: number): string {
  if (bytes >= 1024 * 1024) return `${(bytes / (1024 * 1024)).toFixed(1)} MB`;
  return `${Math.max(1, Math.round(bytes / 1024))} KB`;
}

/* ---------- Consent and the security check, above the one Submit button ---------- */

export function ConsentSection({
  state,
  patch,
  errorFor,
  touch,
  onSecurityToken,
  securityProblem,
  securityError,
}: SectionProps & { onSecurityToken: (token: string | null) => void; securityProblem: (message: string) => void; securityError: string | null }) {
  return (
    <>
      <CheckField
        id="consent"
        checked={state.consent}
        onChange={(v) => patch((s) => ({ ...s, consent: v }))}
        onBlur={() => touch('consent')}
        label="The patient or their parent or guardian agrees to Ethos Orthodontics contacting them about this referral by text message and phone."
        description="We use these details only to arrange this referral, and we do not share them for marketing."
        error={errorFor('consent')}
      />
      {/* The Turnstile check appears once a site key is set (VITE_TURNSTILE_SITE_KEY). */}
      {TURNSTILE_SITE_KEY ? (
        <div className="flex flex-col gap-2">
          <Turnstile onToken={onSecurityToken} onProblem={securityProblem} />
          {securityError ? (
            <p role="alert" className="text-sm font-medium text-danger">
              {securityError}
            </p>
          ) : null}
        </div>
      ) : null}
    </>
  );
}
