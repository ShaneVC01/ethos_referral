import { useState } from 'react';
import { formatMonth } from '@/domain';
import { cn } from '@/lib/utils';
import { controlClass, useFieldContext } from './forms';
import { ICONS } from './icons';
import { Popover } from './overlays';

export interface MonthPickerProps {
  /** Accessible name when used outside a Field. */
  label: string;
  /** 'YYYY-MM' or null for all months. */
  value: string | null;
  onChange: (value: string | null) => void;
  /** Latest month offered, 'YYYY-MM'. Usually the current month. */
  max: string;
  /** Earliest month offered, 'YYYY-MM'. Default 36 months before max. A selected earlier month is still offered. */
  min?: string;
  /** Text shown when no month is chosen, and on the clear button. */
  allLabel?: string;
  id?: string;
  disabled?: boolean;
  className?: string;
}

const MONTH_NAMES = Array.from({ length: 12 }, (_, i) => new Date(Date.UTC(2000, i, 1)).toLocaleDateString('en-AU', { month: 'short', timeZone: 'UTC' }));

const monthKey = (year: number, index: number) => `${year}-${String(index + 1).padStart(2, '0')}`;

/** 36 months back from max, as 'YYYY-MM'. */
function defaultMin(max: string): string {
  const [year, mon] = max.split('-').map(Number);
  const d = new Date(Date.UTC(year, mon - 1 - 35, 1));
  return monthKey(d.getUTCFullYear(), d.getUTCMonth());
}

/**
 * Month selection as a small calendar: a year with arrows above a grid of twelve months.
 * Opens on the chosen month's year, or the current year. Value is 'YYYY-MM'.
 */
export function MonthPicker({ label, value, onChange, max, min, allLabel = 'All months', id, disabled, className }: MonthPickerProps) {
  const field = useFieldContext();
  const [open, setOpen] = useState(false);
  const maxYear = Number(max.slice(0, 4));
  const lowest = min ?? defaultMin(max);
  const minYear = Math.min(Number(lowest.slice(0, 4)), value ? Number(value.slice(0, 4)) : Infinity);
  const [year, setYear] = useState(() => Number((value ?? max).slice(0, 4)));
  const ChevronDown = ICONS.chevronDown;
  const Prev = ICONS.chevronLeft;
  const Next = ICONS.chevronRight;

  const choose = (m: string | null) => {
    onChange(m);
    setOpen(false);
  };

  return (
    <Popover
      open={open}
      onOpenChange={(next) => {
        // Reopen on the chosen month's year, or the current year.
        if (next) setYear(Number((value ?? max).slice(0, 4)));
        setOpen(next);
      }}
      className="w-64"
      trigger={
        <button
          type="button"
          id={id ?? field?.id}
          aria-label={`${label}: ${value ? formatMonth(value) : allLabel}`}
          aria-haspopup="dialog"
          disabled={disabled}
          className={cn(controlClass, 'flex h-11 items-center justify-between gap-2 text-left md:h-9', !value && 'text-ink-muted', className)}
        >
          <span className="truncate">{value ? formatMonth(value) : allLabel}</span>
          <ChevronDown size={16} strokeWidth={1.75} aria-hidden="true" className="shrink-0 text-ink-muted" />
        </button>
      }
    >
      <div role="group" aria-label={`${label}, choose a month`}>
        <div className="mb-2 flex items-center justify-between">
          <button
            type="button"
            aria-label="Previous year"
            disabled={year <= minYear}
            onClick={() => setYear((y) => y - 1)}
            className="grid size-9 place-items-center rounded-control text-ink-muted hover:bg-canvas hover:text-ink disabled:cursor-not-allowed disabled:opacity-40"
          >
            <Prev size={16} strokeWidth={1.75} aria-hidden="true" />
          </button>
          <span className="text-base font-medium text-ink" aria-live="polite">
            {year}
          </span>
          <button
            type="button"
            aria-label="Next year"
            disabled={year >= maxYear}
            onClick={() => setYear((y) => y + 1)}
            className="grid size-9 place-items-center rounded-control text-ink-muted hover:bg-canvas hover:text-ink disabled:cursor-not-allowed disabled:opacity-40"
          >
            <Next size={16} strokeWidth={1.75} aria-hidden="true" />
          </button>
        </div>
        <div className="grid grid-cols-3 gap-1">
          {MONTH_NAMES.map((name, i) => {
            const key = monthKey(year, i);
            const selected = key === value;
            const outOfRange = key > max || (key < lowest && !selected);
            return (
              <button
                key={key}
                type="button"
                aria-pressed={selected}
                aria-label={formatMonth(key)}
                disabled={outOfRange}
                onClick={() => choose(key)}
                className={cn(
                  'h-10 rounded-control border text-base',
                  selected ? 'border-accent bg-accent-subtle font-medium text-ink' : 'border-transparent text-ink hover:border-line-strong hover:bg-canvas',
                  'disabled:cursor-not-allowed disabled:text-ink-disabled disabled:hover:border-transparent disabled:hover:bg-transparent',
                )}
              >
                {name}
              </button>
            );
          })}
        </div>
        {value ? (
          <button type="button" onClick={() => choose(null)} className="mt-2 w-full rounded-control py-2 text-sm text-ink-muted hover:bg-canvas hover:text-ink">
            {allLabel}
          </button>
        ) : null}
      </div>
    </Popover>
  );
}
