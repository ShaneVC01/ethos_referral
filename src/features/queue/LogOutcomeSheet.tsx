import { useState } from 'react';
import { OUTCOME_META, STATUS_META, type CadenceSettings, type ContactChannel, type ContactOutcome, type Referral, type ReferralStatus } from '@/domain';
import { Button } from '@/components/ui/button';
import { Checkbox, Field, Textarea } from '@/components/ui/forms';
import { DatePicker } from '@/components/ui/date-picker';
import { Sheet } from '@/components/ui/overlays';
import { PatientIdentity } from '@/components/ui/patient-identity';
import { notifyError, notifySuccess, showUndoToast } from '@/components/ui/toast';
import { cn } from '@/lib/utils';
import { useMediaQuery, useSessionUser } from './queue-hooks';
import { REFERRAL_OUTCOMES, clinicDay, type ReferralOutcome } from './queue-model';
import { useChangeStatus, useNow, useLogContact } from '@/data/hooks';

/** What happened on the call. Texts are not logged here: Send SMS sends them and logs them. */
const CALL_OUTCOMES: Array<{ value: ContactOutcome; label: string; hint: string; channel: ContactChannel }> = [
  { value: 'lm_coax_sent', label: 'Left voicemail', hint: 'No answer. A message was left.', channel: 'call' },
  { value: 'spoke_pt_parent', label: OUTCOME_META.spoke_pt_parent.label, hint: 'The patient or parent answered.', channel: 'call' },
  { value: 'emailed', label: OUTCOME_META.emailed.label, hint: 'No call connected. The patient was emailed.', channel: 'email' },
  { value: 'called_booked', label: OUTCOME_META.called_booked.label, hint: 'Booked on the call. Marks the referral booked.', channel: 'call' },
  { value: 'booked_via_cc', label: OUTCOME_META.booked_via_cc.label, hint: 'Booked by the call centre. Marks the referral booked.', channel: 'call' },
];

const BOOKING_OUTCOMES: ContactOutcome[] = ['called_booked', 'booked_via_cc'];
const NEEDS_REASON: ReferralOutcome[] = ['declined', 'return', 'do_not_contact'];

export interface LogOutcomeSheetProps {
  referral: Referral;
  cadence: CadenceSettings;
  open: boolean;
  onOpenChange: (open: boolean) => void;
  /** Call step to log, 1 to 3. Defaults to the referral's current step. An earlier step updates a call already logged. */
  step?: number;
}

/**
 * Logs one call against a cadence step, and or sets the referral outcome. Either part is optional but one is needed.
 * Calling for step 1 to 3 moves the cadence. A booked call outcome books the referral.
 */
export function LogOutcomeSheet({ referral, cadence, open, onOpenChange, step: stepProp }: LogOutcomeSheetProps) {
  const user = useSessionUser();
  const now = useNow();
  const today = clinicDay(now);
  const receivedDay = clinicDay(referral.receivedAt);
  const logContact = useLogContact();
  const changeStatus = useChangeStatus();
  const isDesktop = useMediaQuery('(min-width: 768px)');

  const step = Math.min(Math.max(stepProp ?? referral.currentStep, 1), 3) as 1 | 2 | 3;
  const [callOutcome, setCallOutcome] = useState<ContactOutcome | null>(null);
  const [notes, setNotes] = useState('');
  const [callDate, setCallDate] = useState<string | null>(today);
  const [outcome, setOutcome] = useState<ReferralOutcome | null>(null);
  const [bookingDate, setBookingDate] = useState<string | null>(today);
  const [reason, setReason] = useState('');
  const [tellReferrer, setTellReferrer] = useState(true);
  const [errors, setErrors] = useState<Partial<Record<'form' | 'notes' | 'callDate' | 'bookingDate' | 'reason', string>>>({});
  const [saving, setSaving] = useState(false);

  const stepLabel = cadence.steps[step]?.label ?? 'Call';
  const bookingLocked = !!callOutcome && BOOKING_OUTCOMES.includes(callOutcome);
  const canTellReferrer = !!referral.referrerId && (outcome === 'declined' || outcome === 'do_not_contact');

  const pickCall = (value: ContactOutcome) => {
    const next = callOutcome === value ? null : value;
    setCallOutcome(next);
    if (next && BOOKING_OUTCOMES.includes(next)) setOutcome('booked');
    setErrors({});
  };
  const pickOutcome = (value: ReferralOutcome) => {
    if (bookingLocked) return;
    setOutcome((current) => (current === value ? null : value));
    setErrors({});
  };

  const submit = async () => {
    const next: typeof errors = {};
    if (!callOutcome && !outcome) next.form = `Choose what happened on the ${stepLabel}, a referral outcome, or both.`;
    if (callOutcome) {
      if (!callDate) next.callDate = 'Choose the day of the call, as DD/MM/YYYY.';
      else if (callDate < receivedDay) next.callDate = 'The call date cannot be before the referral was received.';
      else if (callDate > today) next.callDate = 'The call date cannot be in the future.';
    }
    if (!callOutcome && notes.trim()) next.notes = `Choose what happened on the ${stepLabel} to save this note.`;
    if (outcome === 'booked') {
      if (!bookingDate) next.bookingDate = 'Choose the day the booking was made, as DD/MM/YYYY.';
      else if (bookingDate < receivedDay) next.bookingDate = 'The booking date cannot be before the referral was received.';
      else if (bookingDate > today) next.bookingDate = 'The booking date cannot be in the future.';
    }
    if (outcome && NEEDS_REASON.includes(outcome) && !reason.trim()) next.reason = 'Add a reason before closing this referral.';
    setErrors(next);
    if (Object.keys(next).length > 0) {
      const first = Object.keys(next)[0];
      document.getElementById(first === 'form' ? 'log-call-group' : `log-${first}`)?.focus();
      return;
    }
    if (!user) return;

    setSaving(true);
    const previousStatus: ReferralStatus = referral.status;
    try {
      if (callOutcome) {
        const call = CALL_OUTCOMES.find((c) => c.value === callOutcome);
        await logContact.mutateAsync({
          input: {
            referralId: referral.id,
            step,
            channel: call?.channel ?? 'call',
            outcome: callOutcome,
            notes: notes.trim() || null,
            // Today stays unset so the server stamps the moment. An earlier day is a call made before it was logged.
            at: callDate && callDate !== today ? new Date(`${callDate}T09:00:00+10:00`).toISOString() : undefined,
            sendSms: false,
            // A referral outcome follows, so a 3rd call must not close it as unsuccessful first.
            keepOpen: !!outcome,
          },
          actorId: user.id,
        });
      }
      if (outcome) {
        const why = reason.trim();
        const input =
          outcome === 'booked'
            ? // Today stays unset so the server stamps the moment. An earlier day is the booking made another way.
              { status: 'booked' as const, bookedAt: bookingDate && bookingDate !== today ? new Date(`${bookingDate}T09:00:00+10:00`).toISOString() : undefined }
            : outcome === 'to_call_us'
              ? { status: 'to_call_us' as const }
              : outcome === 'return'
                ? { status: 'unsuccessful' as const, reason: why, returnToReferrer: true }
                : { status: outcome, reason: why, notifyReferrer: canTellReferrer && tellReferrer };
        await changeStatus.mutateAsync({ id: referral.id, input, actorId: user.id });
        if (outcome === 'to_call_us') {
          showUndoToast(`Marked ${STATUS_META.to_call_us.label.toLowerCase()}`, () =>
            changeStatus.mutateAsync({ id: referral.id, input: { status: previousStatus }, actorId: user.id }).then(() => undefined),
          );
        }
      }
      notifySuccess(outcome ? 'Saved.' : 'Call logged.');
      onOpenChange(false);
    } catch (error) {
      notifyError(error instanceof Error ? error.message : 'This could not be saved. Try again.');
    } finally {
      setSaving(false);
    }
  };

  const footer = (
    <>
      <Button variant="secondary" onClick={() => onOpenChange(false)} disabled={saving}>
        Cancel
      </Button>
      <Button variant="primary" icon="check" loading={saving} onClick={() => void submit()}>
        Save
      </Button>
    </>
  );

  return (
    <Sheet open={open} onOpenChange={onOpenChange} title="Log call outcome" description={stepLabel} side={isDesktop ? 'right' : 'bottom'} footer={footer}>
      <div className="flex flex-col gap-5">
        <div className="rounded-control border border-line-subtle bg-canvas p-3">
          <PatientIdentity
            variant="header"
            firstName={referral.patientFirstName}
            lastName={referral.patientLastName}
            dob={referral.dob}
            ageGroup={referral.ageGroup}
            phone={referral.phone}
          />
        </div>

        <section className="flex flex-col gap-3" aria-labelledby="log-call-heading">
          <h3 id="log-call-heading" className="text-base font-semibold text-ink">
            What happened on the {stepLabel}
          </h3>
          <div id="log-call-group" tabIndex={-1} role="group" aria-label={`What happened on the ${stepLabel}`} className="flex flex-col gap-2 outline-none">
            {CALL_OUTCOMES.map((c) => (
              <button
                key={c.value}
                type="button"
                aria-pressed={callOutcome === c.value}
                onClick={() => pickCall(c.value)}
                className={cn(
                  'flex min-h-11 flex-col items-start rounded-control border px-3 py-2 text-left transition-colors',
                  callOutcome === c.value ? 'border-accent bg-accent-subtle' : 'border-line bg-surface hover:bg-panel',
                )}
              >
                <span className="text-base font-medium text-ink">{c.label}</span>
                <span className="text-sm text-ink-muted">{c.hint}</span>
              </button>
            ))}
          </div>
          {callOutcome ? (
            <div className="flex flex-col gap-1">
              <DatePicker
                id="log-callDate"
                label="Call date"
                value={callDate}
                min={receivedDay}
                max={today}
                onChange={(v) => {
                  setCallDate(v);
                  if (bookingLocked) setBookingDate(v);
                  setErrors({});
                }}
                invalid={!!errors.callDate}
                errorText={errors.callDate}
              />
              <p className="text-sm text-ink-muted">Today unless the call was made earlier, for example a day or two ago.</p>
            </div>
          ) : null}
          <p className="text-sm text-ink-muted">Logging a call moves this referral to the next action. No text is sent from here. Use Send SMS for texts.</p>
          <Field label="Note" hint="Optional. Keep it factual, for example what was said. It shows in the Audit and Messages tabs." error={errors.notes}>
            <Textarea id="log-notes" rows={3} value={notes} onChange={(e) => setNotes(e.target.value)} aria-invalid={!!errors.notes} />
          </Field>
        </section>

        <section className="flex flex-col gap-3 border-t border-line-subtle pt-4" aria-labelledby="log-outcome-heading">
          <h3 id="log-outcome-heading" className="text-base font-semibold text-ink">
            Referral outcome
          </h3>
          <p className="text-sm text-ink-muted">Optional. Leave it blank to keep contacting.</p>
          <div role="group" aria-label="Referral outcome" className="flex flex-wrap gap-2">
            {REFERRAL_OUTCOMES.map((o) => (
              <Button
                key={o.value}
                size="sm"
                variant={outcome === o.value ? 'primary' : 'secondary'}
                icon={o.icon}
                aria-pressed={outcome === o.value}
                disabled={bookingLocked && o.value !== 'booked'}
                className={o.value === 'do_not_contact' && outcome !== o.value ? 'border-danger text-danger hover:bg-danger-bg' : undefined}
                onClick={() => pickOutcome(o.value)}
              >
                {o.label}
              </Button>
            ))}
          </div>
          {outcome === 'booked' ? (
            <DatePicker
              id="log-bookingDate"
              label="Booking made on"
              value={bookingDate}
              min={receivedDay}
              max={today}
              onChange={setBookingDate}
              invalid={!!errors.bookingDate}
              errorText={errors.bookingDate}
            />
          ) : null}
          {outcome === 'booked' ? <p className="-mt-1 text-sm text-ink-muted">Today unless it was booked earlier, for example through another channel.</p> : null}
          {outcome && NEEDS_REASON.includes(outcome) ? (
            <Field label="Reason" error={errors.reason} required>
              <Textarea id="log-reason" rows={2} value={reason} onChange={(e) => setReason(e.target.value)} aria-invalid={!!errors.reason} />
            </Field>
          ) : null}
          {canTellReferrer ? <Checkbox id="log-tell-referrer" checked={tellReferrer} onCheckedChange={(v) => setTellReferrer(v)} label="Tell the referrer" /> : null}
          {errors.form ? (
            <p role="alert" className="text-sm text-danger">
              {errors.form}
            </p>
          ) : null}
          <p className="text-sm text-ink-muted">Every change is recorded in the Audit tab with your name and the time.</p>
        </section>
      </div>
    </Sheet>
  );
}
