import { useEffect, useRef, useState, type FormEvent, type RefObject } from 'react';
import { ZodError } from 'zod';
import { buildPayload, EMPTY_FORM, validateForm, type FormState, type UploadedFile } from './form';
import { useChoices } from './choices';
import { submitPublicReferral } from './submitPublicReferral';
import { TURNSTILE_SITE_KEY } from './Turnstile';
import { MAX_FILE_BYTES, MAX_FILES, type AttachmentKind } from './options';
import { AppointmentSection, ConsentSection, FilesSection, FormSection, PatientSection, ReferrerSection, RequestSection, WhoSection, type SectionProps } from './sections';
import { PublicButton } from './fields';

/** Maps a validation key to the id of the control that should take focus. */
const FIELD_IDS: Record<string, string> = {
  submitter: 'submitter-patient',
  'patient.firstName': 'patient-firstName',
  'patient.lastName': 'patient-lastName',
  'patient.dob': 'patient-dob',
  'patient.guardianName': 'patient-guardianName',
  'patient.mobile': 'patient-mobile',
  'patient.email': 'patient-email',
  'patient.street': 'patient-street',
  'patient.suburb': 'patient-suburb',
  'patient.postcode': 'patient-postcode',
  'preferences.clinicId': 'pref-clinic',
  'preferences.orthodontistId': 'pref-ortho',
  'preferences.referralDate': 'pref-date',
  'preferences.interpreterLanguage': 'pref-interpreterLanguage',
  'preferences.urgentReason': 'pref-urgentReason',
  'preferences.comments': 'pref-comments',
  'referrer.firstName': 'ref-firstName',
  'referrer.lastName': 'ref-lastName',
  'referrer.phone': 'ref-phone',
  'referrer.email': 'ref-email',
  'referrer.street': 'ref-street',
  'referrer.suburb': 'ref-suburb',
  consent: 'consent',
};

function focusField(key: string | undefined) {
  if (!key) return;
  window.setTimeout(() => document.getElementById(FIELD_IDS[key] ?? key)?.focus(), 0);
}

const ACCEPTED_MIME = ['application/pdf', 'image/jpeg', 'image/png'] as const;

function newFileId(): string {
  return `f-${Date.now().toString(36)}-${Math.random().toString(36).slice(2, 8)}`;
}

/**
 * The public referral form: one page, one Submit button. Choose what you are sending and the rest of the form appears, so
 * everything to fill in is visible at once. Anonymous, nothing is kept on this device and no data is echoed back after sending.
 */
export function ReferForm() {
  const choices = useChoices();
  const [state, setState] = useState<FormState>(EMPTY_FORM);
  const [securityToken, setSecurityToken] = useState<string | null>(null);
  const [securityError, setSecurityError] = useState<string | null>(null);
  const [securityKey, setSecurityKey] = useState(0);
  const [files, setFiles] = useState<UploadedFile[]>([]);
  const [fileNotice, setFileNotice] = useState<string | null>(null);
  const [touched, setTouched] = useState<Record<string, boolean>>({});
  const [attempted, setAttempted] = useState(false);
  const [sending, setSending] = useState(false);
  const [sendError, setSendError] = useState<string | null>(null);
  const [reference, setReference] = useState<string | null>(null);
  const confirmRef = useRef<HTMLHeadingElement>(null);
  const honeypotRef = useRef<HTMLInputElement>(null);

  const errors = validateForm(state);
  const errorFor = (key: string) => (touched[key] || attempted ? errors[key] : undefined);
  const touch = (key: string) => setTouched((t) => ({ ...t, [key]: true }));
  const errorKeys = Object.keys(errors);

  useEffect(() => {
    if (reference) confirmRef.current?.focus();
  }, [reference]);

  const patch: SectionProps['patch'] = (fn) => setState((s) => fn(s));
  const sectionProps: SectionProps = { state, patch, errorFor, touch };

  function addFiles(list: FileList) {
    const room = MAX_FILES - files.length;
    const picked = Array.from(list);
    if (picked.length > room) {
      setFileNotice(`You can add up to ${MAX_FILES} files. ${picked.length - Math.max(room, 0)} were not added.`);
    } else {
      setFileNotice(null);
    }
    for (const file of picked.slice(0, Math.max(room, 0))) {
      const id = newFileId();
      const typeOk = (ACCEPTED_MIME as readonly string[]).includes(file.type);
      const sizeOk = file.size <= MAX_FILE_BYTES;
      const base: UploadedFile = {
        id,
        fileName: file.name,
        sizeBytes: file.size,
        mimeType: typeOk ? (file.type as UploadedFile['mimeType']) : 'application/pdf',
        kind: 'referral_letter',
        status: 'reading',
        progress: 0,
        error: null,
        file,
      };
      if (!typeOk) {
        setFiles((f) => [...f, { ...base, status: 'error', error: `Use a PDF, JPEG or PNG file. ${file.name} was not added.` }]);
        continue;
      }
      if (!sizeOk) {
        setFiles((f) => [...f, { ...base, status: 'error', error: 'This file is larger than 2 MB. Save a smaller copy and add it again.' }]);
        continue;
      }
      setFiles((f) => [...f, base]);
      const reader = new FileReader();
      reader.onprogress = (ev) => {
        const progress = ev.lengthComputable && ev.total > 0 ? Math.round((ev.loaded / ev.total) * 100) : 100;
        setFiles((list2) => list2.map((x) => (x.id === id ? { ...x, progress } : x)));
      };
      reader.onload = () => setFiles((list2) => list2.map((x) => (x.id === id ? { ...x, status: 'ready', progress: 100 } : x)));
      reader.onerror = () =>
        setFiles((list2) =>
          list2.map((x) => (x.id === id ? { ...x, status: 'error', error: 'We could not read this file. Save it again and add it.' } : x)),
        );
      reader.readAsArrayBuffer(file);
    }
  }

  function removeFile(id: string) {
    setFiles((f) => f.filter((x) => x.id !== id));
  }

  function setFileKind(id: string, kind: AttachmentKind) {
    setFiles((f) => f.map((x) => (x.id === id ? { ...x, kind } : x)));
  }

  async function send(e: FormEvent<HTMLFormElement>) {
    e.preventDefault();
    if (errorKeys.length > 0) {
      setAttempted(true);
      focusField(errorKeys[0]);
      return;
    }
    // A new patient request sends no files, even if some were chosen before the person switched.
    const sendFiles = state.submitter === 'practice' ? files : [];
    if (sendFiles.some((f) => f.status === 'reading')) {
      setSendError('Wait for the files to finish checking, then submit the referral.');
      return;
    }
    if (TURNSTILE_SITE_KEY && !securityToken) {
      setSecurityError('Complete the security check before you submit the referral.');
      focusField('security-check');
      return;
    }
    setSending(true);
    setSendError(null);
    try {
      const payload = buildPayload(state, sendFiles);
      const result = await submitPublicReferral(
        payload,
        sendFiles.filter((f) => f.status === 'ready').map((f) => f.file),
        securityToken,
        honeypotRef.current?.value ?? '',
      );
      setReference(result.reference);
      window.scrollTo({ top: 0 });
    } catch (err) {
      if (err instanceof ZodError) {
        setSendError('Some details need checking. Check each section and try again.');
      } else {
        setSendError(err instanceof Error ? err.message : 'We could not submit your referral. Your details are still here. Try again.');
      }
      // A security token works once, so the person completes the check again before the next try.
      setSecurityToken(null);
      setSecurityKey((k) => k + 1);
    } finally {
      setSending(false);
    }
  }

  function startAgain() {
    setState(EMPTY_FORM);
    setFiles([]);
    setFileNotice(null);
    setTouched({});
    setAttempted(false);
    setSendError(null);
    setSecurityToken(null);
    setSecurityError(null);
    setReference(null);
  }

  if (reference) {
    return <Confirmation reference={reference} headingRef={confirmRef} onAgain={startAgain} />;
  }

  const isPractice = state.submitter === 'practice';
  // Section numbers follow what is on the page: "your details" only appears for a practice.
  let n = 1;

  return (
    <form noValidate onSubmit={(e) => void send(e)} aria-labelledby="refer-title" className="flex flex-col">
      {/* Honeypot. People never see or fill it. A bot that fills every field is quietly ignored by the server. */}
      <div aria-hidden="true" className="absolute -left-[9999px] h-0 w-0 overflow-hidden">
        <label>
          Leave this field empty
          <input ref={honeypotRef} type="text" name="website" tabIndex={-1} autoComplete="off" />
        </label>
      </div>

      <h1 id="refer-title" className="public-title">
        refer a patient
      </h1>
      <p className="public-lede">
        Welcome to Ethos Orthodontics. Choose what you are sending, then fill in the form and submit it once. It takes about three minutes. Nothing is saved on this device, so keep this page open until you submit.
      </p>

      <FormSection number={n++} title="Get started">
        <WhoSection {...sectionProps} />
      </FormSection>

      {state.submitter ? (
        <>
          {isPractice ? (
            <>
              <FormSection number={n++} title="Who are you referring to" intro="The orthodontist, the branch or both, and the day of the referral.">
                <AppointmentSection {...sectionProps} choices={choices} />
              </FormSection>

              <FormSection number={n++} title="Patient details">
                <PatientSection {...sectionProps} />
              </FormSection>

              <FormSection number={n++} title="Your details" intro="The referring dentist or practice. We use these to send you updates on this referral.">
                <ReferrerSection {...sectionProps} />
              </FormSection>

              <FormSection number={n++} title="Files">
                <FilesSection files={files} onAddFiles={addFiles} onRemoveFile={removeFile} onKindChange={setFileKind} />
                {fileNotice ? (
                  <p role="status" className="text-sm text-ink-muted">
                    {fileNotice}
                  </p>
                ) : null}
              </FormSection>
            </>
          ) : (
            <FormSection number={n++} title="Your details">
              <RequestSection {...sectionProps} choices={choices} />
            </FormSection>
          )}

          <FormSection number={n++} title="Submit">
            <ConsentSection
              {...sectionProps}
              onSecurityToken={(token) => {
                setSecurityToken(token);
                if (token) setSecurityError(null);
              }}
              securityProblem={setSecurityError}
              securityError={securityError}
              key={securityKey}
            />

            {attempted && errorKeys.length > 0 ? (
              <div role="alert" className="rounded-panel bg-danger-bg px-4 py-3 text-sm text-danger">
                <p className="font-semibold">
                  {errorKeys.length === 1 ? 'One thing needs fixing before you can submit:' : `${errorKeys.length} things need fixing before you can submit:`}
                </p>
                <ul className="mt-2 flex list-disc flex-col gap-1 pl-5">
                  {errorKeys.map((key) => (
                    <li key={key}>
                      <button type="button" onClick={() => focusField(key)} className="text-left underline underline-offset-2">
                        {errors[key]}
                      </button>
                    </li>
                  ))}
                </ul>
              </div>
            ) : null}

            {sendError ? (
              <p role="alert" className="rounded-panel bg-danger-bg px-4 py-3 text-sm font-medium text-danger">
                {sendError}
              </p>
            ) : null}

            <PublicButton type="submit" loading={sending} className="w-full">
              {isPractice ? 'Submit referral' : 'Send message'}
            </PublicButton>
          </FormSection>
        </>
      ) : null}

      <p className="mt-10 text-sm leading-relaxed text-ink-muted">
        We use your details only to arrange this referral. Nothing is shared for marketing.
      </p>
    </form>
  );
}

function Confirmation({
  reference,
  headingRef,
  onAgain,
}: {
  reference: string;
  headingRef: RefObject<HTMLHeadingElement>;
  onAgain: () => void;
}) {
  return (
    <section aria-labelledby="done-title" className="flex flex-col gap-6">
      <h1 id="done-title" ref={headingRef} tabIndex={-1} className="public-title outline-none">
        thank you, we have your referral
      </h1>
      <p className="public-lede">
        Your reference is <span className="tabular font-semibold text-ink">{reference}</span>. Keep it for your records.
      </p>
      <div className="rounded-panel border border-line bg-surface p-5">
        <h2 className="text-base font-semibold text-ink">What happens next</h2>
        <ol className="mt-3 flex list-decimal flex-col gap-2 pl-5 text-base leading-relaxed text-ink">
          <li>We'll text the patient within one business day.</li>
          <li>If we cannot reach them by text, we will call.</li>
          <li>The patient can reply to the text or call the clinic to book.</li>
        </ol>
      </div>
      <PublicButton variant="secondary" onClick={onAgain} className="self-start">
        Refer another patient
      </PublicButton>
    </section>
  );
}
