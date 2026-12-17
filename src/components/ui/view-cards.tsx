import { KpiCard, type SoftTone } from './kpi-card';

export interface ViewCardItem<V extends string> {
  id: V;
  label: string;
  /** From the server. Must NOT depend on which card is selected (it does follow search and the filter bar). */
  count: number;
  tone?: SoftTone;
  hint?: string;
}

/**
 * The one view selector at the top of a list page (DESIGN.md 10.2). Clicking a card filters the list to that
 * view; clicking the active card returns to the first card (All). Replaces tab strips and duplicate pill rows.
 * Desktop: one row that wraps if needed. Phone: a horizontal scroller with no scroll bar.
 */
export function ViewCards<V extends string>({
  items,
  value,
  onChange,
  label = 'Views',
}: {
  items: ViewCardItem<V>[];
  value: V;
  onChange: (next: V) => void;
  label?: string;
}) {
  const first = items[0]?.id;
  return (
    <section
      aria-label={label}
      className="scrollbar-none -mx-1 flex gap-2 overflow-x-auto px-1 pb-1 pt-1 md:grid md:grid-cols-[repeat(auto-fit,minmax(7rem,1fr))] md:overflow-visible"
    >
      {items.map((it) => (
        <KpiCard
          key={it.id}
          label={it.label}
          count={it.count}
          tone={it.tone}
          hint={it.hint}
          active={value === it.id}
          onClick={() => onChange(value === it.id && first !== undefined ? first : it.id)}
          className="min-h-[5.5rem] min-w-[8rem] shrink-0 gap-1.5 p-3 md:min-w-0"
        />
      ))}
    </section>
  );
}
