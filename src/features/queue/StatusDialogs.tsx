import { useState } from 'react';
import { CLOSED_REASON_LABELS, type Referral } from '@/domain';
import { Button } from '@/components/ui/button';
import { Checkbox, Field, Textarea } from '@/components/ui/forms';
import { DatePicker } from '@/components/ui/date-picker';
import { Dialog } from '@/components/ui/overlays';
import { notifyError, notifySuccess } from '@/components/ui/toast';
import { useSessionUser } from './queue-hooks';
import { clinicDay } from './queue-model';
import { useChangeStatus, useNow } from '@/data/hooks';

/** Appointment booked. The date is the day the booking was made: today unless it came through another channel. */
export function BookedDialog({ referral, open, onOpenChange }: { referral: Referral; open: boolean; onOpenChange: (open: boolean) => void }) {
  const user = useSessionUser();
  const now = useNow();
  const changeStatus = useChangeStatus();
  const today = clinicDay(now);
  const receivedDay = clinicDay(referral.receivedAt);
  const [date, setDate] = useState<string | null>(today);
  const [error, setError] = useState<string | undefined>();

  const submit = async () => {
    if (!date) return setError('Choose the day the booking was made, as DD/MM/YYYY.');
    if (date < receivedDay) return setError('The booking date cannot be before the referral was received.');
    if (date > today) return setError('The booking date cannot be in the future.');
    if (!user) return;
    try {
      // Today stays unset so the server stamps the moment. An earlier day is the booking made another way.
      await changeStatus.mutateAsync({
        id: referral.id,
        input: { status: 'booked', bookedAt: date === today ? undefined : new Date(`${date}T09:00:00+10:00`).toISOString() },
        actorId: user.id,
      });
      notifySuccess('Appointment booked');
      onOpenChange(false);
    } catch (e) {
      notifyError(e instanceof Error ? e.message : 'The referral could not be marked booked.');
    }
  };

  return (
    <Dialog
      open={open}
      onOpenChange={onOpenChange}
      title="Appointment booked"
      description="The cadence stops and the referral closes as booked. The change is recorded in the Audit tab with your name and the time."
      footer={
        <>
          <Button variant="secondary" onClick={() => onOpenChange(false)}>
            Cancel
          </Button>
          <Button variant="primary" icon="check" loading={changeStatus.isPending} onClick={() => void submit()}>
            Appointment booked
          </Button>
        </>
      }
    >
      <div className="flex flex-col gap-2">
        <DatePicker id="booked-date" label="Booking made on" value={date} min={receivedDay} max={today} onChange={(v) => { setDate(v); setError(undefined); }} invalid={!!error} errorText={error} />
        <p className="text-sm text-ink-muted">Today unless it was booked earlier, for example through another channel.</p>
      </div>
    </Dialog>
  );
}

export type ReasonKind = 'do_not_contact' | 'declined' | 'return' | 'unsuccessful';

const REASON_COPY: Record<ReasonKind, { title: string; description: string; confirm: string }> = {
  do_not_contact: {
    title: 'Mark do not contact?',
    description: 'The cadence stops and no more texts or calls go out. Record why.',
    confirm: 'Mark do not contact',
  },
  declined: {
    title: 'Mark declined?',
    description: 'The patient or dentist has declined. The cadence stops. Record why.',
    confirm: 'Mark declined',
  },
  unsuccessful: {
    title: 'Close as unsuccessful?',
    description: 'The patient could not be reached or did not book. The cadence stops. Record why.',
    confirm: 'Close as unsuccessful',
  },
  return: {
    title: 'Return to referrer?',
    description: 'Closes the referral as returned and creates a notification for the referrer. Record why.',
    confirm: 'Return to referrer',
  },
};

/**
 * Do not contact, declined, unsuccessful and return to referrer each need a reason. These close the referral,
 * so they confirm first. Declined, do not contact and unsuccessful can tell the referrer (default on).
 */
export function ReasonDialog({ referral, kind, open, onOpenChange }: { referral: Referral; kind: ReasonKind; open: boolean; onOpenChange: (open: boolean) => void }) {
  const user = useSessionUser();
  const changeStatus = useChangeStatus();
  const [reason, setReason] = useState('');
  const [tellReferrer, setTellReferrer] = useState(true);
  const [error, setError] = useState<string | undefined>();
  const copy = REASON_COPY[kind];
  const canTellReferrer = kind !== 'return' && !!referral.referrerId;

  const submit = async () => {
    if (!reason.trim()) {
      setError('Add a reason before closing this referral.');
      document.getElementById('reason-text')?.focus();
      return;
    }
    if (!user) return;
    try {
      if (kind === 'return') {
        await changeStatus.mutateAsync({
          id: referral.id,
          input: { status: 'unsuccessful', reason: reason.trim(), returnToReferrer: true },
          actorId: user.id,
        });
        notifySuccess('Returned to referrer. A notice is waiting in Referrer notices.');
      } else {
        await changeStatus.mutateAsync({
          id: referral.id,
          input: { status: kind, reason: reason.trim(), notifyReferrer: canTellReferrer && tellReferrer },
          actorId: user.id,
        });
        notifySuccess(`Marked ${REASON_LABEL[kind]}`);
      }
      setReason('');
      onOpenChange(false);
    } catch (err) {
      notifyError(err instanceof Error ? err.message : 'The referral could not be closed.');
    }
  };

  return (
    <Dialog
      open={open}
      onOpenChange={onOpenChange}
      title={copy.title}
      description={copy.description}
      footer={
        <>
          <Button variant="secondary" onClick={() => onOpenChange(false)}>
            Cancel
          </Button>
          <Button variant={kind === 'do_not_contact' ? 'danger' : 'primary'} loading={changeStatus.isPending} onClick={() => void submit()}>
            {copy.confirm}
          </Button>
        </>
      }
    >
      <div className="flex flex-col gap-4">
        <Field label="Reason" error={error} required hint={kind === 'return' ? 'Shown to the referrer team. Keep it factual.' : undefined}>
          <Textarea id="reason-text" rows={3} value={reason} onChange={(e) => setReason(e.target.value)} aria-invalid={!!error} />
        </Field>
        {canTellReferrer ? (
          <Checkbox
            id="reason-tell-referrer"
            checked={tellReferrer}
            onCheckedChange={(v) => setTellReferrer(v)}
            label="Tell the referrer"
            description="Adds a notice to Referrer notices for the team to send."
          />
        ) : null}
        <p className="text-sm text-ink-muted">
          Closing reason: {kind === 'return' ? CLOSED_REASON_LABELS.returned : CLOSED_REASON_LABELS[kind]}. Recorded with your name and the time.
        </p>
      </div>
    </Dialog>
  );
}

const REASON_LABEL: Record<Exclude<ReasonKind, 'return'>, string> = {
  do_not_contact: 'do not contact',
  declined: 'declined',
  unsuccessful: 'unsuccessful',
};
