import { useEffect, useState } from 'react';
import * as Popover from '@radix-ui/react-popover';
import { addMonths, endOfMonth, format, getDay, isAfter, isBefore, isSameDay, parseISO, startOfDay, startOfMonth } from 'date-fns';
import { formatAuDate, parseAuDate } from '@/domain/helpers';
import { FieldShell, controlClass } from './fields';
import { maskDateInput } from './format';

interface CalendarDateFieldProps {
  id: string;
  label: string;
  hint?: string;
  error?: string;
  /** 'YYYY-MM-DD', or '' when empty. */
  value: string;
  onChange: (iso: string) => void;
  onBlur?: () => void;
  /** Earliest and latest day that can be picked, 'YYYY-MM-DD'. */
  min?: string;
  max?: string;
}

const WEEKDAYS = ['Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su'];
const iso = (d: Date) => format(d, 'yyyy-MM-dd');

/**
 * A date typed as DD/MM/YYYY, with a calendar that opens beside it. The calendar is drawn here, in the form's own fonts and
 * colours, instead of the browser's date popup, which cannot be styled. It keeps the browser popup's Clear and Today buttons.
 */
export function CalendarDateField({ id, label, hint, error, value, onChange, onBlur, min, max }: CalendarDateFieldProps) {
  const [open, setOpen] = useState(false);
  const [text, setText] = useState(() => formatAuDate(value || null));
  const [month, setMonth] = useState(() => startOfMonth(value ? parseISO(value) : new Date()));

  // Follow the value when the form changes it (Clear, Today, a reset).
  useEffect(() => {
    setText(formatAuDate(value || null));
    if (value) setMonth(startOfMonth(parseISO(value)));
  }, [value]);

  const outOfRange = (d: Date) => (min ? isBefore(d, parseISO(min)) : false) || (max ? isAfter(d, parseISO(max)) : false);
  const pick = (next: string) => {
    onChange(next);
    setOpen(false);
  };
  const today = startOfDay(new Date());

  // Monday first grid: blanks before the 1st, then every day of the month.
  const first = startOfMonth(month);
  const lead = (getDay(first) + 6) % 7;
  const days = Array.from({ length: endOfMonth(month).getDate() }, (_, i) => new Date(month.getFullYear(), month.getMonth(), i + 1));
  const selected = value ? parseISO(value) : null;

  return (
    <FieldShell id={id} label={label} hint={hint} error={error}>
      <Popover.Root open={open} onOpenChange={setOpen}>
        <div className="relative">
          <input
            id={id}
            aria-invalid={error ? true : undefined}
            aria-describedby={error ? `${id}-error` : hint ? `${id}-hint` : undefined}
            className={`h-12 pr-12 ${controlClass}`}
            inputMode="numeric"
            autoComplete="off"
            placeholder="DD/MM/YYYY"
            maxLength={10}
            value={text}
            onChange={(e) => {
              const masked = maskDateInput(e.target.value);
              setText(masked);
              onChange(parseAuDate(masked) ?? '');
            }}
            onBlur={onBlur}
          />
          <Popover.Trigger asChild>
            <button
              type="button"
              aria-label="Choose a date from the calendar"
              className="absolute inset-y-0 right-0 flex w-12 items-center justify-center rounded-r-control text-ink-muted hover:text-ink focus-visible:outline-2 focus-visible:outline-offset-[-2px] focus-visible:outline-accent"
            >
              <svg width="20" height="20" viewBox="0 0 20 20" fill="none" stroke="currentColor" strokeWidth="1.6" aria-hidden="true">
                <rect x="3" y="4.5" width="14" height="12.5" rx="2" />
                <path d="M3 8.5h14M7 3v3M13 3v3" strokeLinecap="round" />
              </svg>
            </button>
          </Popover.Trigger>
        </div>
        {/* Not portalled, so it keeps the form's fonts and colours. */}
        <Popover.Content
          align="end"
          sideOffset={6}
          className="z-30 w-[19rem] max-w-[calc(100vw-2rem)] rounded-panel border border-line bg-surface p-3 shadow-[var(--shadow-overlay)]"
        >
          <div className="mb-2 flex items-center justify-between">
            <button type="button" aria-label="Previous month" onClick={() => setMonth(addMonths(month, -1))} className="size-9 rounded-control text-lg text-ink hover:bg-panel">
              ‹
            </button>
            <p aria-live="polite" className="text-base font-semibold text-ink">
              {format(month, 'MMMM yyyy')}
            </p>
            <button type="button" aria-label="Next month" onClick={() => setMonth(addMonths(month, 1))} className="size-9 rounded-control text-lg text-ink hover:bg-panel">
              ›
            </button>
          </div>
          <div className="grid grid-cols-7 text-center text-sm text-ink-muted">
            {WEEKDAYS.map((w) => (
              <span key={w} className="py-1">
                {w}
              </span>
            ))}
          </div>
          <div className="grid grid-cols-7 gap-y-0.5">
            {Array.from({ length: lead }, (_, i) => (
              <span key={`b${i}`} />
            ))}
            {days.map((d) => {
              const isSelected = !!selected && isSameDay(d, selected);
              return (
                <button
                  key={iso(d)}
                  type="button"
                  disabled={outOfRange(d)}
                  aria-label={format(d, 'EEEE d MMMM yyyy')}
                  aria-pressed={isSelected}
                  onClick={() => pick(iso(d))}
                  className={
                    'mx-auto size-9 rounded-full text-sm tabular-nums disabled:text-ink-disabled disabled:line-through ' +
                    (isSelected
                      ? 'bg-accent font-semibold text-accent-fg'
                      : 'text-ink enabled:hover:bg-panel ' + (isSameDay(d, today) ? 'font-semibold ring-1 ring-accent' : ''))
                  }
                >
                  {d.getDate()}
                </button>
              );
            })}
          </div>
          <div className="mt-2 flex items-center justify-between border-t border-line-subtle pt-2 text-sm font-semibold">
            <button type="button" onClick={() => pick('')} className="rounded-control px-2 py-1.5 text-accent hover:bg-panel">
              Clear
            </button>
            <button
              type="button"
              disabled={outOfRange(today)}
              onClick={() => pick(iso(today))}
              className="rounded-control px-2 py-1.5 text-accent hover:bg-panel disabled:text-ink-disabled"
            >
              Today
            </button>
          </div>
        </Popover.Content>
      </Popover.Root>
    </FieldShell>
  );
}
