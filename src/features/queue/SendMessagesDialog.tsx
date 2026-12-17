import { useEffect, useRef, useState } from 'react';
import type { BatchSelection, DuePlan, SendNowRequest, SendNowResult } from '@/data/repository';
import { useDuePlan, useSendNow } from '@/data/hooks';
import { Button } from '@/components/ui/button';
import { Dialog } from '@/components/ui/overlays';
import { cn } from '@/lib/utils';
import { STAGE_NAMES } from './queue-model';

type RowState = 'waiting' | 'sending' | 'sent' | 'failed' | 'unknown' | 'not_sent';

interface Row {
  id: string;
  /** Reference number, the same label the queue shows. No other patient detail. */
  label: string;
  step: number;
  state: RowState;
  reason: string | null;
  /** Set once the text is queued. A failed row with a text is retried as that text, not as a new one. */
  smsMessageId: string | null;
}

type Phase = 'checking' | 'ready' | 'running' | 'done' | 'error';

const STATE_TEXT: Record<RowState, string> = {
  waiting: 'Waiting',
  sending: 'Sending',
  sent: 'Sent',
  failed: 'Failed',
  unknown: 'Unknown',
  not_sent: 'Not sent',
};

const STATE_TONE: Record<RowState, string> = {
  waiting: 'text-ink-muted',
  sending: 'bg-panel text-ink',
  sent: 'bg-ok-bg text-ok',
  failed: 'bg-danger-bg text-danger',
  unknown: 'bg-warn-bg text-warn-fg',
  not_sent: 'text-ink-muted',
};

const plural = (n: number, one: string, many: string) => `${n} ${n === 1 ? one : many}`;

export interface SendMessagesDialogProps {
  selection: BatchSelection;
  /** Called when the dialog closes. The caller clears the selection. */
  onClose: () => void;
}

/**
 * Sends the due Coax text for each selected referral, one after another. Each send waits for Coax to answer before the next one
 * starts, so a failure never stops the run. Rows the batch rules skip (no mobile, already queued, do not contact) are listed with
 * the reason and never sent. A busy Coax (429) fails only its own row, and the run carries on.
 */
export function SendMessagesDialog({ selection, onClose }: SendMessagesDialogProps) {
  const { mutateAsync: planSends } = useDuePlan();
  const { mutateAsync: sendOne } = useSendNow();
  const [phase, setPhase] = useState<Phase>('checking');
  const [rows, setRows] = useState<Row[]>([]);
  const [skipped, setSkipped] = useState<DuePlan['skipped']>([]);
  const [planError, setPlanError] = useState<string | null>(null);
  const [currentId, setCurrentId] = useState<string | null>(null);
  const [stopping, setStopping] = useState(false);
  const planned = useRef(false);
  // Guards double starts: a second click while a run is going does nothing.
  const running = useRef(false);
  const stopRequested = useRef(false);

  useEffect(() => {
    if (planned.current) return;
    planned.current = true;
    planSends(selection)
      .then((plan) => {
        setRows(plan.eligible.map((e) => ({ id: e.id, label: e.label, step: e.step, state: 'waiting', reason: null, smsMessageId: null })));
        setSkipped(plan.skipped);
        setPhase('ready');
      })
      .catch((err: unknown) => {
        setPlanError(err instanceof Error ? err.message : 'The selection could not be checked. Try again.');
        setPhase('error');
      });
  }, [planSends, selection]);

  const patchRow = (id: string, patch: Partial<Row>) => setRows((prev) => prev.map((r) => (r.id === id ? { ...r, ...patch } : r)));

  /** Sends the rows one at a time. A failure is recorded against its row and the run carries on. */
  const run = async (targets: Row[]) => {
    if (running.current || targets.length === 0) return;
    running.current = true;
    stopRequested.current = false;
    setStopping(false);
    setPhase('running');
    for (const target of targets) {
      if (stopRequested.current) break;
      setCurrentId(target.id);
      patchRow(target.id, { state: 'sending', reason: null });
      const request: SendNowRequest = target.smsMessageId
        ? { action: 'retry', referralId: target.id, step: target.step as 0 | 1 | 2 | 3, messageId: target.smsMessageId }
        : { action: 'due', referralId: target.id };
      let res: SendNowResult | null = null;
      let reason: string | null = null;
      try {
        res = await sendOne(request);
      } catch (err) {
        reason = err instanceof Error ? err.message : 'The text could not be sent. Try again.';
      }
      if (res) {
        patchRow(target.id, {
          state: res.status,
          reason: res.status === 'sent' ? res.warning : res.error,
          smsMessageId: res.smsMessageId ?? target.smsMessageId,
        });
      } else {
        patchRow(target.id, { state: 'failed', reason });
      }
    }
    setCurrentId(null);
    setRows((prev) => prev.map((r) => (r.state === 'waiting' ? { ...r, state: 'not_sent', reason: 'Stopped before this text was sent.' } : r)));
    running.current = false;
    setStopping(false);
    setPhase('done');
  };

  const stop = () => {
    stopRequested.current = true;
    setStopping(true);
  };

  const counts = {
    sent: rows.filter((r) => r.state === 'sent').length,
    failed: rows.filter((r) => r.state === 'failed').length,
    unknown: rows.filter((r) => r.state === 'unknown').length,
    notSent: rows.filter((r) => r.state === 'not_sent').length,
  };
  const finished = counts.sent + counts.failed + counts.unknown;
  const total = rows.length;
  const current = rows.find((r) => r.id === currentId) ?? null;
  const waiting = rows.filter((r) => r.state === 'waiting');

  const footer = (
    <>
      {phase === 'ready' ? (
        <>
          <Button variant="secondary" onClick={onClose}>
            Cancel
          </Button>
          <Button variant="primary" icon="send" disabled={rows.length === 0} onClick={() => void run(waiting)}>
            {rows.length === 1 ? 'Send 1 message' : `Send ${rows.length} messages`}
          </Button>
        </>
      ) : null}
      {phase === 'running' ? (
        <Button variant="secondary" onClick={stop} disabled={stopping}>
          {stopping ? 'Stopping after this message' : 'Stop after this message'}
        </Button>
      ) : null}
      {phase === 'done' ? (
        <>
          {counts.failed > 0 ? (
            <Button variant="secondary" icon="send" onClick={() => void run(rows.filter((r) => r.state === 'failed'))}>
              {`Retry ${plural(counts.failed, 'failed text', 'failed texts')}`}
            </Button>
          ) : null}
          <Button variant="primary" onClick={onClose}>
            Close
          </Button>
        </>
      ) : null}
      {phase === 'error' ? (
        <Button variant="primary" onClick={onClose}>
          Close
        </Button>
      ) : null}
    </>
  );

  return (
    <Dialog
      open
      // A run in flight cannot be dismissed, so every outcome is shown before the dialog closes.
      onOpenChange={(open) => {
        if (!open && phase !== 'running' && !running.current) onClose();
      }}
      title="Send messages"
      description={phase === 'ready' ? `${plural(total, 'referral is', 'referrals are')} due a Coax text` : undefined}
      footer={footer}
      className="max-h-[85dvh] w-[min(40rem,calc(100vw-2rem))]"
    >
      <div className="flex flex-col gap-5">
        {phase === 'checking' ? (
          <p className="text-base text-ink-muted" aria-busy="true">
            Checking the selection
          </p>
        ) : null}

        {phase === 'error' ? (
          <p role="alert" className="rounded-control border border-line bg-danger-bg p-3 text-base text-danger">
            {planError}
          </p>
        ) : null}

        {(phase === 'running' || phase === 'done') && total > 0 ? (
          <div className="flex flex-col gap-2">
            <div className="flex flex-wrap items-baseline justify-between gap-2 text-base">
              <span className="tabular font-semibold text-ink">
                {counts.sent} of {total} sent
              </span>
              <span className="tabular text-ink-muted">
                {counts.failed} failed, {counts.unknown} unknown, {total - finished} to go
              </span>
            </div>
            <div
              role="progressbar"
              aria-label="Messages processed"
              aria-valuemin={0}
              aria-valuemax={total}
              aria-valuenow={finished}
              className="h-2 w-full overflow-hidden rounded-pill bg-panel"
            >
              <div className="h-full rounded-pill bg-accent transition-[width]" style={{ width: `${(finished / total) * 100}%` }} />
            </div>
            {phase === 'running' && current ? (
              <p className="text-base text-ink" aria-live="polite">
                Sending to {current.label}
              </p>
            ) : null}
          </div>
        ) : null}

        {phase === 'done' ? (
          <p role="status" className="text-base text-ink">
            Sent {counts.sent}. Failed {counts.failed}. Unknown {counts.unknown}.
            {counts.notSent > 0 ? ` Not sent ${counts.notSent}.` : ''}
            {skipped.length > 0 ? ` Skipped ${skipped.length} before sending.` : ''}
          </p>
        ) : null}

        {rows.length > 0 && (phase === 'ready' || phase === 'running' || phase === 'done') ? (
          <ul aria-label="Referrals to send" className="flex max-h-72 flex-col divide-y divide-line-subtle overflow-auto rounded-control border border-line">
            {rows.map((r) => (
              <li key={r.id} className="flex flex-col gap-1 px-3 py-2 text-base">
                <div className="flex flex-wrap items-center justify-between gap-2">
                  <span className="tabular text-ink">
                    {r.label} <span className="text-sm text-ink-muted">{STAGE_NAMES[r.step] ?? ''}</span>
                  </span>
                  <span className={cn('inline-flex items-center rounded-pill px-2.5 py-0.5 text-sm', STATE_TONE[r.state])}>{STATE_TEXT[r.state]}</span>
                </div>
                {r.reason && r.state !== 'waiting' && r.state !== 'sending' ? <p className={cn('text-sm', r.state === 'sent' ? 'text-ink-muted' : 'text-ink')}>{r.reason}</p> : null}
              </li>
            ))}
          </ul>
        ) : null}

        {skipped.length > 0 && (phase === 'ready' || phase === 'done' || phase === 'running') ? (
          <section aria-label="Skipped referrals" className="flex flex-col gap-2">
            <h3 className="text-sm font-semibold text-ink-muted">Skipped, not sent ({skipped.length})</h3>
            <ul className="flex flex-col gap-1 text-base">
              {skipped.map((s) => (
                <li key={s.id} className="flex flex-wrap justify-between gap-2">
                  <span className="tabular text-ink">{s.label}</span>
                  <span className="text-ink-muted">{s.reason}</span>
                </li>
              ))}
            </ul>
          </section>
        ) : null}

        {phase === 'done' && counts.unknown > 0 ? (
          <p className="text-sm text-ink-muted">
            An unknown text may or may not have gone. It is not sent again here. Check the timeline in Coax first.
          </p>
        ) : null}
      </div>
    </Dialog>
  );
}
