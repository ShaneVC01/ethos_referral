import { useState } from 'react';
import { cn } from '@/lib/utils';
import { Checkbox, controlClass, useFieldContext } from './forms';
import { ICONS } from './icons';
import { Popover } from './overlays';

export interface MultiSelectOption {
  value: string;
  label: string;
}

export interface MultiSelectProps {
  /** Accessible name when used outside a Field. */
  label: string;
  options: MultiSelectOption[];
  /** The ticked values. An empty list means no filter, the same as ticking every option. */
  values: string[];
  onChange: (values: string[]) => void;
  /** Text for the empty choice, such as "All sources". Choosing it clears every tick. */
  allLabel: string;
  id?: string;
  className?: string;
}

/**
 * A filter that takes several values. "All" at the top clears the ticks and means no filter. A ticked item narrows the
 * list to that item, and several ticks match any of them. The trigger shows the item's name for one tick, otherwise a count.
 */
export function MultiSelect({ label, options, values, onChange, allLabel, id, className }: MultiSelectProps) {
  const field = useFieldContext();
  const [open, setOpen] = useState(false);
  const ChevronDown = ICONS.chevronDown;
  const picked = options.filter((o) => values.includes(o.value));
  const summary = picked.length === 0 ? allLabel : picked.length === 1 ? picked[0].label : `${picked.length} selected`;
  const toggle = (value: string, on: boolean) => onChange(on ? [...values, value] : values.filter((v) => v !== value));

  return (
    <Popover
      open={open}
      onOpenChange={setOpen}
      className="w-72"
      trigger={
        <button
          type="button"
          id={id ?? field?.id}
          aria-label={`${label}: ${summary}`}
          aria-haspopup="dialog"
          className={cn(controlClass, 'flex h-11 items-center justify-between gap-2 text-left md:h-9', picked.length === 0 && 'text-ink-muted', className)}
        >
          <span className="truncate">{summary}</span>
          <ChevronDown size={16} strokeWidth={1.75} aria-hidden="true" className="shrink-0 text-ink-muted" />
        </button>
      }
    >
      <div role="group" aria-label={`${label}, choose one or more`} className="flex max-h-72 flex-col gap-1 overflow-y-auto">
        <div className="rounded-control px-2 py-1.5 hover:bg-canvas">
          <Checkbox id={`${id ?? 'ms'}-${label}-all`} checked={picked.length === 0} onCheckedChange={() => onChange([])} label={allLabel} />
        </div>
        <div className="my-1 border-t border-line-subtle" role="separator" />
        {options.map((o) => (
          <div key={o.value} className="rounded-control px-2 py-1.5 hover:bg-canvas">
            <Checkbox id={`${id ?? 'ms'}-${label}-${o.value}`} checked={values.includes(o.value)} onCheckedChange={(on) => toggle(o.value, on)} label={o.label} />
          </div>
        ))}
      </div>
    </Popover>
  );
}
