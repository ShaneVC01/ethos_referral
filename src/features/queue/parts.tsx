import { Link } from 'react-router-dom';
import { type NextAction, type Referral, STATUS_META, formatDue, formatDate } from '@/domain';
import { cn } from '@/lib/utils';
import { StatusBadge } from '@/components/ui/badges';
import { PatientIdentity } from '@/components/ui/patient-identity';
import { ICONS } from '@/components/ui/icons';
import { STAGE_NAMES, clinicDay, shortDate } from './queue-model';

/** Next action in plain words, with overdue shown as icon and text, never colour alone. */
export function NextActionText({ next, closedText = 'No action due' }: { next: NextAction | null; closedText?: string }) {
  if (!next) return <span className="text-ink-muted">{closedText}</span>;
  return (
    <span className={cn('flex min-w-0 items-start gap-1.5', next.overdue ? 'text-danger' : 'text-ink')}>
      {next.overdue ? <ICONS.alert size={16} strokeWidth={1.5} aria-hidden="true" className="mt-0.5 shrink-0" /> : null}
      <span className="min-w-0">{next.label}</span>
    </span>
  );
}

/** Compact Next column: the step name and its due date, in red when the step is late. Same look as the work queue. */
export function NextCell({ next, closedText = 'No action due' }: { next: NextAction | null; closedText?: string }) {
  if (!next) return <span className="text-ink-muted">{closedText}</span>;
  return (
    <div className="flex min-w-0 flex-col">
      <span className={cn('truncate font-medium', next.overdue ? 'text-danger' : 'text-ink')}>{STAGE_NAMES[next.step]}</span>
      <span className={cn('tabular text-sm', next.overdue ? 'text-danger' : 'text-ink-muted')}>{shortDate(next.dueAt)}</span>
    </div>
  );
}

/** Patient cell for lists. Phone is masked until the row is opened. */
export function PatientCell({ r, possibleDuplicate = false }: { r: Referral; possibleDuplicate?: boolean }) {
  return (
    <PatientIdentity
      variant="row"
      firstName={r.patientFirstName}
      lastName={r.patientLastName}
      dob={r.dob}
      ageGroup={r.ageGroup}
      phone={r.phone}
      maskPhone
      urgent={r.flags.urgent}
      possibleDuplicate={possibleDuplicate}
    />
  );
}

/** The owner's initials in a circle. Blank (or emptyText) when the referral has no owner. */
export function OwnerBadge({ initials, name, emptyText = '' }: { initials: string; name: string; emptyText?: string }) {
  if (!initials) return emptyText ? <span className="text-ink-muted">{emptyText}</span> : null;
  return (
    <span title={name} aria-label={`Owner ${name}`} className="flex size-8 items-center justify-center rounded-pill bg-panel text-sm font-semibold text-ink">
      {initials}
    </span>
  );
}

export function StatusCell({ r }: { r: Referral }) {
  return <StatusBadge status={r.status} />;
}

export function dueText(r: Referral): string {
  return r.nextActionAt ? formatDue(r.nextActionAt) : '';
}

export function receivedText(r: Referral): string {
  return formatDate(clinicDay(r.receivedAt));
}

/** Plain-language status for the header and for screen readers. */
export function statusText(r: Referral): string {
  return STATUS_META[r.status].label;
}

/** A referral row link is not used: rows open through DataTable so the URL stays opaque and keyboard works. */
export function ReferrerLink({ referrerId, name }: { referrerId: string | null; name: string }) {
  if (!referrerId) return <span className="text-ink-muted">{name || 'Not set'}</span>;
  return (
    <Link
      to={`/referrers/${referrerId}`}
      onClick={(e) => e.stopPropagation()}
      className="text-ink underline decoration-line-strong underline-offset-4 hover:decoration-accent"
    >
      {name || referrerId}
    </Link>
  );
}
