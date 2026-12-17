import { useMemo, useState } from 'react';
import { Button } from '@/components/ui/button';
import { Checkbox, Field, Input, Select } from '@/components/ui/forms';
import { Dialog } from '@/components/ui/overlays';
import { Skeleton } from '@/components/ui/surfaces';
import { notifyError, notifySuccess, notifyWithAction } from '@/components/ui/toast';
import { useBatchPreview, useBatchReferrals, useLookups, useSettings } from '@/data/hooks';
import { BATCH_MAX_ROWS, type BatchParams, type BatchRequest, type BatchResult, type BatchSelection, type BatchSkip } from '@/data/repository';
import { useSessionUser } from './queue-hooks';

/**
 * The outcomes a batch may log. Coax texts are not here: they are sent from Send messages, which logs them. Booking outcomes
 * need an Edge ID and a person, so they are never batched.
 */
export const BATCH_OUTCOME_OPTIONS: Array<{ value: 'spoke_pt_parent' | 'emailed'; label: string }> = [
  { value: 'spoke_pt_parent', label: 'Spoke with patient or parent' },
  { value: 'emailed', label: 'Emailed' },
];

export type BatchDialogKind = 'log_outcome' | 'assign_owner' | 'to_call_us' | 'close_unsuccessful' | 'export_csv';

export interface BatchDialogProps {
  kind: BatchDialogKind;
  selection: BatchSelection;
  /** Rows selected, for the title. */
  count: number;
  /** Backlog close: adds a reason and closes without the cadence finishing. */
  backlog?: boolean;
  /** Reasons offered for the backlog close. */
  reasonOptions?: readonly string[];
  open: boolean;
  onOpenChange: (open: boolean) => void;
  onDone: (result: BatchResult, kind: BatchDialogKind) => void;
}

const TITLES: Record<BatchDialogKind, string> = {
  log_outcome: 'Log the same outcome',
  assign_owner: 'Assign owner',
  to_call_us: 'Mark to call us',
  close_unsuccessful: 'Close as unsuccessful',
  export_csv: 'Export to CSV',
};

const CONFIRM: Record<BatchDialogKind, (n: number) => string> = {
  log_outcome: (n) => `Log outcome for ${n}`,
  assign_owner: (n) => `Assign ${n}`,
  to_call_us: (n) => `Mark ${n} to call us`,
  close_unsuccessful: (n) => `Close ${n} as unsuccessful`,
  export_csv: (n) => `Export ${n}`,
};

/** Plain-language summary of what the batch will do, for the first line of the preview. */
const WILL: Record<BatchDialogKind, (n: number) => string> = {
  log_outcome: (n) => `${n} ${n === 1 ? 'referral' : 'referrals'} will log this outcome for the current action.`,
  assign_owner: (n) => `${n} ${n === 1 ? 'referral' : 'referrals'} will change owner.`,
  to_call_us: (n) => `${n} ${n === 1 ? 'referral' : 'referrals'} will move to To call us.`,
  close_unsuccessful: (n) => `${n} ${n === 1 ? 'referral' : 'referrals'} will close as unsuccessful.`,
  export_csv: (n) => `${n} ${n === 1 ? 'referral' : 'referrals'} will be exported.`,
};

/**
 * Batch action dialog. It runs a dry run first, so the user sees how many rows will change, a rendered sample of
 * each text, and the skipped rows with their reasons. Confirm applies the batch through the same rules as the single
 * actions. Nothing is written until Confirm.
 */
export function BatchDialog({ kind, selection, count, backlog = false, reasonOptions = [], open, onOpenChange, onDone }: BatchDialogProps) {
  const user = useSessionUser();
  const actorId = user?.id ?? '';
  const lookups = useLookups();
  const settings = useSettings();
  const batch = useBatchReferrals();
  const [outcome, setOutcome] = useState<(typeof BATCH_OUTCOME_OPTIONS)[number]['value']>('spoke_pt_parent');
  const [notes, setNotes] = useState('');
  const [staffId, setStaffId] = useState('');
  const [notifyReferrer, setNotifyReferrer] = useState(settings.data?.cadence.notifyReferrerOnUnsuccessful ?? true);
  const [reason, setReason] = useState('');
  const [reasonError, setReasonError] = useState<string | undefined>();
  const [skippedOpen, setSkippedOpen] = useState(false);

  const params = useMemo<BatchParams>(() => {
    switch (kind) {
      case 'log_outcome':
        return { action: 'log_outcome', outcome, notes: notes.trim() || null, sendSms: false };
      case 'assign_owner':
        return { action: 'assign_owner', staffId: staffId || null };
      case 'to_call_us':
        return { action: 'to_call_us' };
      case 'close_unsuccessful':
        return { action: 'close_unsuccessful', notifyReferrer: backlog ? false : notifyReferrer, reason: backlog ? reason.trim() || null : null, beforeFinal: backlog };
      case 'export_csv':
        return { action: 'export_csv' };
    }
  }, [kind, outcome, notes, staffId, notifyReferrer, backlog, reason]);

  const needsPreview = kind !== 'export_csv' && (kind !== 'assign_owner' || !!staffId);
  const request: BatchRequest | null = open && needsPreview ? { selection, params } : null;
  const preview = useBatchPreview(request, actorId);
  const result = preview.data;
  const eligible = result?.done ?? 0;
  const skippedGroups = useMemo(() => groupSkips(result?.skipped ?? []), [result]);
  const staff = (lookups.data?.staff ?? []).filter((s) => s.active);
  const overLimit = count > BATCH_MAX_ROWS;

  const confirm = async () => {
    if (!user) return;
    if (kind === 'close_unsuccessful' && backlog && !reason.trim()) {
      setReasonError('Choose a reason for closing the backlog.');
      return;
    }
    try {
      const outcomeResult = await batch.mutateAsync({ request: { selection, params }, actorId: user.id });
      if (kind === 'export_csv' && outcomeResult.csv) {
        downloadCsv(outcomeResult.csv);
        notifySuccess(`${outcomeResult.done} ${outcomeResult.done === 1 ? 'referral' : 'referrals'} exported to CSV.`);
      }
      onDone(outcomeResult, kind);
      onOpenChange(false);
    } catch (error) {
      notifyError(error instanceof Error ? error.message : 'The batch could not be run. Nothing was changed for the rest of the rows.');
    }
  };

  const blocked = overLimit || (needsPreview && (preview.isPending || eligible === 0)) || (kind === 'assign_owner' && !staffId);
  const footer = (
    <>
      <Button variant="ghost" onClick={() => onOpenChange(false)}>
        Cancel
      </Button>
      <Button
        variant={kind === 'close_unsuccessful' ? 'danger' : 'primary'}
        loading={batch.isPending}
        disabled={blocked || batch.isPending}
        title={blocked && !batch.isPending ? blockedReason(kind, overLimit, preview.isPending, eligible, staffId) : undefined}
        onClick={() => void confirm()}
      >
        {kind === 'export_csv' ? 'Export' : CONFIRM[kind](needsPreview ? eligible : count)}
      </Button>
    </>
  );

  return (
    <Dialog open={open} onOpenChange={onOpenChange} title={TITLES[kind]} description={`${count} selected`} footer={footer}>
      <div className="flex flex-col gap-4">
        {overLimit ? (
          <p className="text-base text-danger">Select {BATCH_MAX_ROWS} referrals or fewer for one batch. Narrow the filters first.</p>
        ) : null}

        {kind === 'log_outcome' ? (
          <div className="grid gap-4 sm:grid-cols-2">
            <Field label="What happened" required>
              <Select value={outcome} onChange={(e) => setOutcome(e.target.value as typeof outcome)}>
                {BATCH_OUTCOME_OPTIONS.map((o) => (
                  <option key={o.value} value={o.value}>
                    {o.label}
                  </option>
                ))}
              </Select>
            </Field>
            <Field label="Note for all (optional)" id="batch-notes">
              <Input value={notes} onChange={(e) => setNotes(e.target.value)} maxLength={300} autoComplete="off" />
            </Field>
          </div>
        ) : null}

        {kind === 'assign_owner' ? (
          <Field label="New owner" required>
            <Select value={staffId} onChange={(e) => setStaffId(e.target.value)}>
              <option value="">Choose a staff member</option>
              {staff.map((s) => (
                <option key={s.id} value={s.id}>
                  {s.name} ({s.initials})
                </option>
              ))}
            </Select>
          </Field>
        ) : null}

        {kind === 'close_unsuccessful' && !backlog ? (
          <Checkbox checked={notifyReferrer} onCheckedChange={setNotifyReferrer} label="Create a referrer notice for each" description="The notice appears in Referrer notices to send. Nothing is emailed from here." />
        ) : null}

        {kind === 'close_unsuccessful' && backlog ? (
          <Field label="Reason" required error={reasonError} id="batch-reason">
            <Select
              value={reason}
              onChange={(e) => {
                setReason(e.target.value);
                setReasonError(undefined);
              }}
            >
              <option value="">Choose a reason</option>
              {reasonOptions.map((r) => (
                <option key={r} value={r}>
                  {r}
                </option>
              ))}
            </Select>
          </Field>
        ) : null}

        {kind === 'export_csv' ? (
          <p className="text-base text-ink-muted">The CSV has the same columns as the referrals export. It is saved to your downloads folder.</p>
        ) : null}

        {needsPreview ? (
          preview.isPending && !result ? (
            <div className="flex flex-col gap-2" aria-busy="true">
              <Skeleton className="h-5 w-72" />
              <Skeleton className="h-24 w-full" />
            </div>
          ) : preview.isError ? (
            <p className="text-base text-danger">The preview could not be loaded. Close and try again.</p>
          ) : result ? (
            <div className="flex flex-col gap-4" aria-live="polite">
              <p className="text-base font-medium text-ink">
                {WILL[kind](eligible)}
              </p>
              {result.skipped.length > 0 ? (
                <p className="text-base text-ink-muted">
                  {result.skipped.length} {result.skipped.length === 1 ? 'referral is' : 'referrals are'} skipped. See the reasons below.
                </p>
              ) : null}

              {skippedGroups.length > 0 ? (
                <section aria-label="Skipped referrals" className="flex flex-col gap-2">
                  <button type="button" onClick={() => setSkippedOpen((o) => !o)} aria-expanded={skippedOpen} className="self-start text-base font-medium text-accent underline underline-offset-4">
                    {skippedOpen ? 'Hide skipped' : `Show skipped (${result.skipped.length})`}
                  </button>
                  {skippedOpen ? <SkippedList groups={skippedGroups} /> : null}
                </section>
              ) : null}
            </div>
          ) : null
        ) : null}
      </div>
    </Dialog>
  );
}

function blockedReason(kind: BatchDialogKind, overLimit: boolean, pending: boolean, eligible: number, staffId: string): string {
  if (overLimit) return `Select ${BATCH_MAX_ROWS} referrals or fewer.`;
  if (kind === 'assign_owner' && !staffId) return 'Choose the new owner first.';
  if (pending) return 'Checking the selection.';
  if (eligible === 0) return 'None of the selected referrals can take this action. See the skipped reasons.';
  return '';
}

export interface SkipGroup {
  reason: string;
  items: BatchSkip[];
}

/** Groups skipped rows by reason, most common first, so the list reads as a short summary. */
export function groupSkips(skipped: BatchSkip[]): SkipGroup[] {
  const map = new Map<string, BatchSkip[]>();
  for (const s of skipped) map.set(s.reason, [...(map.get(s.reason) ?? []), s]);
  return [...map.entries()].map(([reason, items]) => ({ reason, items })).sort((a, b) => b.items.length - a.items.length);
}

/** Skipped rows by reason, with reference numbers only (no patient names). */
export function SkippedList({ groups }: { groups: SkipGroup[] }) {
  return (
    <ul className="flex flex-col gap-3">
      {groups.map((g) => (
        <li key={g.reason} className="flex flex-col gap-1">
          <span className="text-base font-medium text-ink">
            {g.reason} <span className="tabular text-ink-muted">({g.items.length})</span>
          </span>
          <span className="tabular text-sm text-ink-muted break-words">{g.items.map((i) => i.label).join(', ')}</span>
        </li>
      ))}
    </ul>
  );
}

/** Shows the skipped list for a finished batch, from the result toast. */
export function SkippedDialog({ result, open, onOpenChange }: { result: BatchResult | null; open: boolean; onOpenChange: (open: boolean) => void }) {
  const groups = groupSkips(result?.skipped ?? []);
  return (
    <Dialog open={open} onOpenChange={onOpenChange} title="Skipped referrals" description={`${result?.skipped.length ?? 0} skipped, with the reason for each.`} footer={<Button onClick={() => onOpenChange(false)}>Done</Button>}>
      {groups.length ? <SkippedList groups={groups} /> : <p className="text-base text-ink-muted">Nothing was skipped.</p>}
    </Dialog>
  );
}

/** The result line shown after a batch. "View skipped" is only offered when something was skipped. */
export function batchResultMessage(kind: BatchDialogKind, result: BatchResult): string {
  const n = result.done;
  const skipped = result.skipped.length;
  const tail = skipped ? `, ${skipped} skipped` : '';
  switch (kind) {
    case 'log_outcome':
      return `${n} ${n === 1 ? 'outcome' : 'outcomes'} logged${tail}`;
    case 'assign_owner':
      return `${n} ${n === 1 ? 'referral' : 'referrals'} reassigned${tail}`;
    case 'to_call_us':
      return `${n} marked to call us${tail}`;
    case 'close_unsuccessful':
      return `${n} closed as unsuccessful${tail}`;
    case 'export_csv':
      return `${n} exported`;
  }
}

export function notifyBatchResult(kind: BatchDialogKind, result: BatchResult, onViewSkipped: () => void) {
  const message = batchResultMessage(kind, result);
  if (result.skipped.length) notifyWithAction(message, 'View skipped', onViewSkipped);
  else notifySuccess(message);
}

function downloadCsv(csv: string) {
  const blob = new Blob([csv], { type: 'text/csv;charset=utf-8' });
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = 'referrals-export.csv';
  document.body.appendChild(a);
  a.click();
  a.remove();
  window.setTimeout(() => URL.revokeObjectURL(url), 1000);
}

