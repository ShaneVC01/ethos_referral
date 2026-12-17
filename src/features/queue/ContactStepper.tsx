import type { ReactNode } from 'react';
import { OUTCOME_META, formatDateTime, stepDueAt, type CadenceSettings, type ContactAttempt, type NextAction, type Referral, type SmsMessage } from '@/domain';
import { cn } from '@/lib/utils';
import { Button } from '@/components/ui/button';
import { ICONS } from '@/components/ui/icons';
import { Tooltip } from '@/components/ui/overlays';
import { shortDate, clinicDay, canText } from './queue-model';

const STEP_TITLES = ['SMS', '1st call', '2nd call', '3rd call'] as const;
const STEP_TIMING = ['Within 24h', 'Day 1', 'Day 14', '3 months'] as const;
const CALL_WORD = ['', '1st call', '2nd call', '3rd call'] as const;

export interface ContactStepperProps {
  referral: Referral;
  cadence: CadenceSettings;
  contacts: ContactAttempt[];
  texts: SmsMessage[];
  staffName: (id: string | null) => string;
  /** The referral is open, so actions are offered. */
  canLog: boolean;
  /** The next action on the timeline, or null when nothing is due. */
  next: NextAction | null;
  now: Date;
  /** Logs a call for the step. Offered for the next action and to update a call already logged. */
  onLog: (step: number) => void;
  /** Opens the SMS composer (choose a template, edit, send). Always offered while the referral is open. */
  onSend: () => void;
}

/** Explains a disabled SMS button. A disabled button takes no pointer events, so the tooltip wraps it in a focusable span. */
function NoPhoneTip({ show, children, className = 'block w-full' }: { show: boolean; children: ReactNode; className?: string }) {
  if (!show) return <>{children}</>;
  return (
    <Tooltip
      content={
        <span className="flex flex-col gap-0.5">
          <span className="font-semibold">SMS cannot be sent</span>
          <span>No mobile phone number is recorded for this patient. Add one in the patient details to send texts.</span>
        </span>
      }
    >
      <span tabIndex={0} className={cn(className, 'rounded-control')}>
        {children}
      </span>
    </Tooltip>
  );
}

/** The step a text sits under: the latest logged call before it was sent, else the first SMS step. */
function textStep(m: SmsMessage, contacts: ContactAttempt[]): number {
  const sent = Date.parse(m.createdAt);
  return contacts.reduce((step, c) => (c.step >= 1 && Date.parse(c.at) <= sent && c.step > step ? c.step : step), 0);
}

/**
 * Contact timeline and actions as a vertical stepper: SMS, 1st call, 2nd call, 3rd call. The next action is stated at the
 * top and marked on its step. Each step's action sits on its own line in a fixed column. The SMS step goes grey once sent
 * and a call step logs the call, or updates it once logged. Every call step always keeps its button, even when its due date
 * has passed or a later step is now due, because a call can be logged a day or two late. Any text sent later shows under the step it followed, and one
 * Send message button at the bottom right sends a text at any time.
 */
export function ContactStepper({ referral, cadence, contacts, texts, staffName, canLog, next, now, onLog, onSend }: ContactStepperProps) {
  const open = !referral.closedReason;
  const done = Math.min(referral.currentStep, 4);
  const today = clinicDay(now);
  const hasPhone = canText(referral);
  return (
    <section aria-label="Contact timeline" className="flex flex-col gap-4 rounded-panel border border-line bg-surface p-5 shadow-card">
      <h2 className="text-lg font-semibold text-ink">Contact timeline and actions</h2>
      {canLog ? (
        <p className="text-base">
          <span className="font-semibold text-ink">Next action: </span>
          <span className={next?.overdue ? 'font-semibold text-danger' : 'text-ink-muted'}>{next ? next.label : 'Nothing due'}</span>
        </p>
      ) : null}
      <ol className="flex flex-col">
        {STEP_TITLES.map((title, i) => {
          const due = stepDueAt(referral.receivedAt, cadence, i);
          const dueDay = clinicDay(due);
          const isDone = i < done;
          const isCurrent = open && i === (next?.step ?? done) && done < 4;
          const overdue = isCurrent && dueDay < today;
          const stepContacts = contacts.filter((c) => c.step === i);
          const stepTexts = texts
            .filter((m) => m.direction === 'outbound' && textStep(m, contacts) === i)
            .sort((a, b) => Date.parse(a.createdAt) - Date.parse(b.createdAt));
          const smsSent = i === 0 && stepTexts.some((m) => m.status !== 'failed');
          const isLast = i === 3;
          return (
            <li key={title} className="relative flex gap-4 pb-6 last:pb-0">
              {isLast ? null : <span aria-hidden="true" className={cn('absolute left-[15px] top-8 bottom-0 w-0.5', isDone ? 'bg-accent' : 'bg-line')} />}
              <span
                aria-hidden="true"
                className={cn(
                  'relative flex size-8 shrink-0 items-center justify-center rounded-pill border-2 text-sm font-semibold',
                  isDone && 'border-accent bg-accent text-accent-fg',
                  isCurrent && 'border-warn bg-warn-bg text-warn-fg',
                  !isDone && !isCurrent && 'border-line-strong bg-surface text-ink-muted',
                )}
              >
                {isDone ? <ICONS.check size={16} strokeWidth={2} /> : i + 1}
              </span>
              <div className="flex min-w-0 flex-1 flex-col gap-2">
                <div className="grid gap-x-3 gap-y-1 sm:grid-cols-[minmax(0,1fr)_11rem_10rem] sm:items-center">
                  <p className="text-base font-semibold text-ink">
                    {title} <span className="text-sm font-normal text-ink-muted">· {STEP_TIMING[i]}</span>
                  </p>
                  <span className={cn('tabular text-sm sm:text-right', overdue ? 'font-semibold text-danger' : 'text-ink-muted')}>
                    {isDone ? (stepContacts.length || stepTexts.length ? 'Done' : 'Skipped') : overdue ? `Overdue, due ${shortDate(due)}` : `Due ${shortDate(due)}`}
                  </span>
                  {canLog && i === 0 ? (
                    <NoPhoneTip show={!hasPhone && !smsSent}>
                      <Button variant={isCurrent && !smsSent ? 'primary' : 'secondary'} icon="send" className="w-full" disabled={!hasPhone || smsSent || done > 0} onClick={onSend}>
                        {smsSent ? 'SMS sent' : 'Send SMS'}
                      </Button>
                    </NoPhoneTip>
                  ) : null}
                  {canLog && i >= 1 ? (
                    <Button variant={isCurrent ? 'primary' : 'secondary'} icon="phone" className="w-full" onClick={() => onLog(i)}>
                      {stepContacts.length > 0 ? 'Update' : 'Log'} {CALL_WORD[i]}
                    </Button>
                  ) : null}
                </div>
                {stepTexts.map((m) => (
                  <div key={m.id} className="flex min-w-0 flex-col gap-1">
                    <span className={cn('inline-flex w-fit items-center gap-1.5 rounded-pill px-2.5 py-0.5 text-sm', m.status === 'failed' ? 'bg-danger-bg text-danger' : 'bg-ok-bg text-ok')}>
                      <span aria-hidden="true" className={cn('size-2 rounded-pill', m.status === 'failed' ? 'bg-danger' : 'bg-ok')} />
                      {m.status === 'failed' ? 'SMS failed' : 'SMS sent'}
                      <span className="text-ink-muted">· {formatDateTime(m.createdAt)}</span>
                    </span>
                    <blockquote className="line-clamp-3 border-l-2 border-line pl-3 text-sm text-ink-muted">{'\u201C'}{m.body}{'\u201D'}</blockquote>
                  </div>
                ))}
                {stepContacts.map((c) => (
                  <span key={c.id} className="inline-flex w-fit flex-wrap items-center gap-1.5 rounded-control bg-panel px-2.5 py-1 text-sm text-ink">
                    {OUTCOME_META[c.outcome].label}
                    <span className="text-ink-muted">
                      · {formatDateTime(c.at)}
                      {staffName(c.staffId) ? `, ${staffName(c.staffId)}` : ''}
                    </span>
                  </span>
                ))}
              </div>
            </li>
          );
        })}
      </ol>
      {canLog ? (
        <div className="flex justify-end border-t border-line pt-4">
          <NoPhoneTip show={!hasPhone} className="block w-auto">
            <Button variant="secondary" icon="send" disabled={!hasPhone} onClick={onSend}>
              Send message
            </Button>
          </NoPhoneTip>
        </div>
      ) : null}
    </section>
  );
}
