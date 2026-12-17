import { createContext, useContext, useEffect, useMemo, useState, type ReactNode } from 'react';
import { cn } from '@/lib/utils';
import { Button } from './button';
import { Checkbox } from './forms';

/**
 * Row selection for lists that act on many rows at once. Selection is a set of ids on the current page, or
 * "all matching": the whole server query, resolved by the server when the action runs (lists are server paged,
 * so the client never holds every row). Changing one row after "all matching" falls back to the rows on this page.
 * See DESIGN.md "Bulk actions" and PRODUCT.md "Batch actions".
 */
export interface SelectionApi {
  selected: ReadonlySet<string>;
  /** Selectable row ids on the current page, in table order. */
  pageIds: string[];
  /** Every selectable row on the page is selected. */
  pageAll: boolean;
  /** The whole query is selected (not only the page). */
  allMatching: boolean;
  /** Rows matching the query on the server (the count behind "Select all N matching"). */
  matchingCount: number;
  /** Rows that will be acted on: the matching count when allMatching, otherwise the explicit selection. */
  count: number;
  toggle: (id: string, on: boolean) => void;
  togglePage: (on: boolean) => void;
  selectAllMatching: () => void;
  clear: () => void;
}

const SelectionContext = createContext<SelectionApi | null>(null);

/** Provides selection to the row checkboxes. Cells read it from context, so the table's column definitions stay stable. */
export const SelectionProvider = SelectionContext.Provider;

export function useRowSelection({ pageIds, matchingCount, resetKey }: { pageIds: string[]; matchingCount: number; resetKey: string }): SelectionApi {
  const [selected, setSelected] = useState<Set<string>>(() => new Set());
  const [allMatching, setAllMatching] = useState(false);

  // A new filter, stage, owner or search clears the selection. The server result for the old query no longer applies.
  useEffect(() => {
    setSelected(new Set());
    setAllMatching(false);
  }, [resetKey]);

  return useMemo<SelectionApi>(() => {
    const pageAll = pageIds.length > 0 && pageIds.every((id) => selected.has(id) || allMatching);
    return {
      selected,
      pageIds,
      pageAll,
      allMatching,
      matchingCount,
      count: allMatching ? matchingCount : selected.size,
      toggle: (id, on) => {
        setAllMatching(false);
        setSelected((prev) => {
          const base = allMatching ? new Set(pageIds) : new Set(prev);
          if (on) base.add(id);
          else base.delete(id);
          return base;
        });
      },
      togglePage: (on) => {
        setAllMatching(false);
        setSelected(on ? new Set(pageIds) : new Set());
      },
      selectAllMatching: () => {
        setAllMatching(true);
        setSelected(new Set());
      },
      clear: () => {
        setAllMatching(false);
        setSelected(new Set());
      },
    };
    // The memo keys on the selection state and the page, so every row sees the same snapshot.
  }, [selected, allMatching, pageIds, matchingCount]);
}

const stop = (e: { stopPropagation: () => void }) => e.stopPropagation();

/** Row checkbox for the table's first column. Rows that cannot be selected show a dash with the reason, when one is given. */
export function RowSelectCheckbox({ id, label, selectable = true, reason }: { id: string; label: string; selectable?: boolean; reason?: string }) {
  const api = useContext(SelectionContext);
  if (!api) return null;
  if (!selectable) {
    return reason ? (
      <span title={reason} aria-label={reason} className="text-ink-muted">
        {'\u2013'}
      </span>
    ) : null;
  }
  const checked = api.allMatching || api.selected.has(id);
  return (
    <span onClick={stop} onKeyDown={stop}>
      <Checkbox id={`sel-${id}`} checked={checked} onCheckedChange={(v) => api.toggle(id, v)} label={label} hideLabel />
    </span>
  );
}

/** Header checkbox: selects or clears every selectable row on this page. */
export function PageSelectCheckbox({ label }: { label: string }) {
  const api = useContext(SelectionContext);
  if (!api || api.pageIds.length === 0) return null;
  return (
    <span onClick={stop} onKeyDown={stop}>
      <Checkbox id="sel-page" checked={api.pageAll} onCheckedChange={(v) => api.togglePage(v)} label={label} hideLabel />
    </span>
  );
}

export interface BatchBarProps {
  api: SelectionApi;
  /** The page size, so "Select all N matching" only appears when there is more than one page. */
  pageSize: number;
  /** Largest selection one batch may act on. Above it the link is replaced with the reason. */
  maxRows: number;
  children: ReactNode;
}

/**
 * Sticky bulk action bar. Desktop: above the table, stuck to the top. Phone: a bar above the bottom navigation.
 * Shows the count, the "Select all N matching" link when the page is fully selected, the actions and Clear.
 */
export function BatchBar({ api, pageSize, maxRows, children }: BatchBarProps) {
  const canSelectAll = api.pageAll && !api.allMatching && api.matchingCount > pageSize;
  return (
    <div
      role="region"
      aria-label="Bulk actions"
      className={cn(
        'z-20 flex flex-wrap items-center gap-x-3 gap-y-2 rounded-panel border border-accent bg-accent-subtle px-4 py-3 shadow-card',
        'fixed inset-x-3 bottom-[calc(var(--bottom-nav-height)+env(safe-area-inset-bottom)+0.5rem)] md:sticky md:inset-x-auto md:bottom-auto md:top-0',
      )}
    >
      <span className="text-base font-medium text-ink" aria-live="polite">
        {api.count} selected{api.allMatching ? ' (all matching)' : ''}
      </span>
      {canSelectAll ? (
        api.matchingCount <= maxRows ? (
          <Button variant="secondary" size="sm" onClick={api.selectAllMatching}>
            Select all {api.matchingCount} matching
          </Button>
        ) : (
          <span className="text-sm text-ink-muted">Narrow the filters to {maxRows} or fewer to select all {api.matchingCount}.</span>
        )
      ) : null}
      <div className="flex min-w-0 flex-wrap items-center gap-2">{children}</div>
      <Button variant="ghost" size="sm" className="ml-auto" onClick={api.clear}>
        Clear
      </Button>
    </div>
  );
}
