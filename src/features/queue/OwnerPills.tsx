import { PillFilter } from '@/components/ui/pill-filter';
import { cn } from '@/lib/utils';
import type { Staff } from '@/domain';

/** Selected pill look, shared by the stage and owner pills on the work queue and All referrals. */
export const pillClass = (on: boolean) => (on ? 'border-accent bg-accent text-accent-fg hover:bg-accent-hover' : undefined);

/**
 * Owner buttons: Everyone, My queue (the signed in person), then everyone else by initials.
 * value is null (or 'all') for everyone, otherwise a staff id.
 */
export function OwnerPills({ value, onChange, staff, meId, counts, className }: { value: string | null; onChange: (id: string | null) => void; staff: Staff[]; meId: string | undefined; counts?: Record<string, number>; className?: string }) {
  const current = value && value !== 'all' ? value : null;
  // Counts come from the server. Everyone is the sum, including referrals with no owner.
  const count = (id: string) => (counts ? (counts[id] ?? 0) : undefined);
  const everyone = counts ? Object.values(counts).reduce((n, c) => n + c, 0) : undefined;
  return (
    <div role="group" aria-label="Owner" className={cn(className)}>
      <PillFilter label="Everyone" count={everyone} active={current === null} onClick={() => onChange(null)} className={pillClass(current === null)} />
      {meId ? <PillFilter label="My queue" count={count(meId)} active={current === meId} onClick={() => onChange(meId)} className={pillClass(current === meId)} /> : null}
      {staff
        .filter((s) => s.id !== meId)
        .map((s) => (
          <PillFilter key={s.id} label={s.initials} count={count(s.id)} active={current === s.id} onClick={() => onChange(s.id)} className={pillClass(current === s.id)} />
        ))}
    </div>
  );
}
