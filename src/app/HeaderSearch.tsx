import { useEffect, useId, useRef, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { ICONS } from '@/components/ui/icons';
import { useReferralMatches } from '@/data/hooks';
import { useDebouncedValue } from '@/data/use-server-list';
import { STATUS_META, formatDate } from '@/domain';
import { cn } from '@/lib/utils';

/**
 * The header search. Type a patient's name, phone number or email address and a short list of matching referrals drops
 * down. Picking one opens that referral's full page (/referrals/:id/full). It is only a quick way to a referral: it has no pages or commands.
 */
export function HeaderSearch({ autoFocus = false, onDone, className }: { autoFocus?: boolean; onDone?: () => void; className?: string }) {
  const navigate = useNavigate();
  const listId = useId();
  const root = useRef<HTMLDivElement>(null);
  const [query, setQuery] = useState('');
  const [open, setOpen] = useState(false);
  const [active, setActive] = useState(0);
  const q = useDebouncedValue(query.trim());
  const ready = q.length >= 2;
  const matches = useReferralMatches(q, ready, 8);
  const items = ready ? (matches.data?.items ?? []) : [];
  const showPanel = open && query.trim().length >= 2;

  // Close when the click or focus leaves the search.
  useEffect(() => {
    const onDown = (e: MouseEvent) => {
      if (root.current && !root.current.contains(e.target as Node)) setOpen(false);
    };
    document.addEventListener('mousedown', onDown);
    return () => document.removeEventListener('mousedown', onDown);
  }, []);

  const pick = (id: string) => {
    setQuery('');
    setOpen(false);
    onDone?.();
    navigate(`/referrals/${id}/full`);
  };

  const onKeyDown = (e: React.KeyboardEvent<HTMLInputElement>) => {
    if (e.key === 'Escape') {
      setOpen(false);
      if (!query) onDone?.();
    } else if (e.key === 'ArrowDown' && items.length) {
      e.preventDefault();
      setActive((a) => (a + 1) % items.length);
    } else if (e.key === 'ArrowUp' && items.length) {
      e.preventDefault();
      setActive((a) => (a - 1 + items.length) % items.length);
    } else if (e.key === 'Enter' && items[active]) {
      e.preventDefault();
      pick(items[active].id);
    }
  };

  return (
    <div ref={root} className={cn('relative w-full max-w-xl', className)}>
      <ICONS.search size={16} strokeWidth={1.5} aria-hidden="true" className="pointer-events-none absolute left-3 top-1/2 -translate-y-1/2 text-white/80" />
      <input
        type="search"
        role="combobox"
        aria-expanded={showPanel}
        aria-controls={listId}
        aria-autocomplete="list"
        aria-label="Search patients by name, phone number or email"
        placeholder="Search patients by name, phone or email"
        autoComplete="off"
        autoFocus={autoFocus}
        value={query}
        onChange={(e) => {
          setQuery(e.target.value);
          setActive(0);
          setOpen(true);
        }}
        onFocus={() => setOpen(true)}
        onKeyDown={onKeyDown}
        className="h-10 w-full rounded-control border border-white/15 bg-white/10 pl-9 pr-3 text-sm text-white placeholder:text-white/70 hover:bg-white/15 focus-visible:outline-2 focus-visible:outline-focus"
      />
      {showPanel ? (
        <div id={listId} role="listbox" aria-label="Matching referrals" className="absolute left-0 right-0 top-full z-50 mt-1 max-h-96 overflow-auto rounded-panel border border-line bg-surface p-1 text-ink shadow-overlay">
          {items.map((r, i) => (
            <button
              key={r.id}
              type="button"
              role="option"
              aria-selected={i === active}
              onMouseEnter={() => setActive(i)}
              onClick={() => pick(r.id)}
              className={cn('flex min-h-11 w-full items-center justify-between gap-3 rounded-control px-3 py-1.5 text-left md:min-h-10', i === active && 'bg-accent-subtle')}
            >
              <span className="flex min-w-0 flex-col">
                <span className="truncate text-base font-medium">{[r.patientLastName, r.patientFirstName].filter(Boolean).join(', ') || 'Name not entered'}</span>
                <span className="tabular truncate text-sm text-ink-muted">
                  {r.dob ? formatDate(r.dob) : 'DOB not set'} · {STATUS_META[r.status].label}
                </span>
              </span>
              <span className="tabular shrink-0 text-sm text-ink-muted">{r.referenceNumber}</span>
            </button>
          ))}
          {matches.isLoading || (ready && matches.isFetching && items.length === 0) ? <p className="px-3 py-2 text-base text-ink-muted">Searching...</p> : null}
          {ready && matches.isSuccess && !matches.isFetching && items.length === 0 ? <p className="px-3 py-2 text-base text-ink-muted">No referral matches “{q}”.</p> : null}
        </div>
      ) : null}
    </div>
  );
}
