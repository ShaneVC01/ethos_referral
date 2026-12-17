import { useEffect, useRef, useState, type KeyboardEvent as ReactKeyboardEvent, type ReactNode } from 'react';
import { cn } from '@/lib/utils';
import { Field, Input, Select, Textarea } from './forms';
import { ICONS } from './icons';
import { beginInlineEdit, endInlineEdit } from './inline-edit-state';

export interface InlineEditOption {
  value: string;
  label: string;
  /** Shown as the current value but left out of the list when it is opened (for example an inactive clinic). */
  hidden?: boolean;
}

export interface InlineEditProps {
  label: string;
  /** The value as text in the editor's own format ('' when empty). Phone digits, DD/MM/YYYY for dates. */
  value: string;
  /** The stored value, when it differs from the editor text (for example 'YYYY-MM-DD' for a DD/MM/YYYY draft). Defaults to value. */
  stored?: string | null;
  /** How the value shows when not editing. Defaults to the value, or emptyText. */
  display?: ReactNode;
  emptyText?: string;
  kind?: 'text' | 'textarea' | 'select';
  options?: InlineEditOption[];
  inputMode?: 'text' | 'tel' | 'email' | 'numeric' | 'search';
  autoComplete?: string;
  maxLength?: number;
  /** Shapes the draft as the user types, for example the AU phone mask. */
  format?: (draft: string) => string;
  /** Turns the draft into the stored value, or an error to show under the field. A null value clears the field. */
  parse?: (draft: string) => { value: string | null; error?: string };
  /** Saves the value. Throw an Error with a plain-language message to show it under the field. */
  onSave: (value: string | null) => Promise<unknown>;
  /** Change this number to open the editor from outside (keyboard shortcut or menu). */
  openSignal?: number;
  disabled?: boolean;
  /** Shown as the tooltip and inline note when the control is disabled. */
  disabledReason?: string;
  hint?: string;
  id?: string;
}

const SAVED_MS = 1600;

/**
 * One field that becomes an input on a single click (or from a shortcut). Enter or leaving the field saves,
 * Escape cancels. A saved change shows "Saved" for a moment. An error stays under the field and keeps focus.
 * Used on the referral record. Escape is guarded by the overlays so it cancels the edit first.
 */
export function InlineEdit({
  label,
  value,
  stored,
  display,
  emptyText = 'Not set',
  kind = 'text',
  options = [],
  inputMode,
  autoComplete = 'off',
  maxLength,
  format,
  parse,
  onSave,
  openSignal,
  disabled = false,
  disabledReason,
  hint,
  id,
}: InlineEditProps) {
  const [editing, setEditing] = useState(false);
  const [draft, setDraft] = useState('');
  const [error, setError] = useState<string | undefined>();
  const [saving, setSaving] = useState(false);
  const [saved, setSaved] = useState(false);
  const control = useRef<HTMLInputElement & HTMLTextAreaElement & HTMLSelectElement>(null);
  const committing = useRef(false);
  const fieldId = id ?? `inline-${label.replace(/\s+/g, '-').toLowerCase()}`;

  const open = () => {
    if (disabled) return;
    setDraft(format ? format(value) : value);
    setError(undefined);
    setEditing(true);
  };

  // Opening from outside (the "e" shortcut or a row menu). The signal is the number of requests so far.
  useEffect(() => {
    if (openSignal && !disabled) {
      setDraft(format ? format(value) : value);
      setError(undefined);
      setEditing(true);
    }
    // Only a new signal opens the editor. The value is read at that moment.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [openSignal]);

  useEffect(() => {
    if (!editing) return;
    beginInlineEdit();
    const el = control.current;
    el?.focus();
    if (el && (el.tagName === 'INPUT' || el.tagName === 'TEXTAREA')) (el as HTMLInputElement).select();
    return () => endInlineEdit();
  }, [editing]);

  useEffect(() => {
    if (!saved) return;
    const timer = window.setTimeout(() => setSaved(false), SAVED_MS);
    return () => window.clearTimeout(timer);
  }, [saved]);

  const finish = () => {
    setEditing(false);
    setError(undefined);
  };

  const commit = async (raw: string) => {
    if (committing.current) return;
    const parsed = parse ? parse(raw) : { value: raw.trim() || null };
    if (parsed.error) {
      setError(parsed.error);
      window.requestAnimationFrame(() => control.current?.focus());
      return;
    }
    const next = parsed.value;
    const before = stored !== undefined ? stored : value || null;
    if (next === before) {
      finish();
      return;
    }
    committing.current = true;
    setSaving(true);
    try {
      await onSave(next);
      finish();
      setSaved(true);
    } catch (e) {
      setError(e instanceof Error ? e.message : 'The change could not be saved. Try again.');
      window.requestAnimationFrame(() => control.current?.focus());
    } finally {
      committing.current = false;
      setSaving(false);
    }
  };

  if (!editing) {
    const shown = display ?? (value ? value : emptyText);
    return (
      <div className="group flex min-w-0 flex-col gap-0.5">
        <span className="text-sm text-ink-muted">{label}</span>
        <button
          type="button"
          id={fieldId}
          disabled={disabled}
          title={disabled ? disabledReason : undefined}
          aria-describedby={disabled && disabledReason ? `${fieldId}-reason` : undefined}
          onClick={open}
          aria-label={`Edit ${label.toLowerCase()}`}
          className={cn(
            '-mx-2 flex min-h-11 min-w-0 items-center justify-between gap-2 rounded-control px-2 py-1 text-left text-base text-ink md:min-h-9',
            !disabled && 'hover:bg-panel focus-visible:bg-panel',
            disabled && 'cursor-not-allowed text-ink-muted',
            !value && 'text-ink-muted',
          )}
        >
          <span className={cn('min-w-0 break-words', kind === 'textarea' && 'whitespace-pre-wrap')}>{shown}</span>
          {disabled ? null : (
            <span className="flex shrink-0 items-center gap-2">
              {saved ? (
                <span role="status" className="inline-flex items-center gap-1 text-sm text-ok">
                  <ICONS.check size={14} strokeWidth={1.5} aria-hidden="true" />
                  Saved
                </span>
              ) : null}
              <ICONS.edit size={14} strokeWidth={1.5} aria-hidden="true" className="text-ink-muted md:opacity-0 md:group-hover:opacity-100 md:group-focus-within:opacity-100" />
            </span>
          )}
        </button>
        {disabled && disabledReason ? (
          <span id={`${fieldId}-reason`} className="text-sm text-ink-muted">
            {disabledReason}
          </span>
        ) : null}
      </div>
    );
  }

  const shared = {
    onBlur: () => {
      if (!committing.current) void commit(draft);
    },
    onKeyDown: (e: ReactKeyboardEvent<HTMLElement>) => {
      if (e.key === 'Escape') {
        e.preventDefault();
        finish();
        return;
      }
      if (e.key === 'Enter' && (kind !== 'textarea' || e.ctrlKey || e.metaKey)) {
        e.preventDefault();
        void commit(draft);
      }
    },
  };

  return (
    <div className="flex min-w-0 flex-col gap-1">
      <Field label={label} error={error} hint={hint ?? 'Enter saves. Escape cancels.'} id={fieldId}>
        {kind === 'select' ? (
          <Select
            ref={control}
            value={draft}
            disabled={saving}
            onChange={(e) => {
              setDraft(e.target.value);
              void commit(e.target.value);
            }}
            onKeyDown={shared.onKeyDown}
            onBlur={shared.onBlur}
          >
            {options.map((o) => (
              <option key={o.value} value={o.value} hidden={o.hidden}>
                {o.label}
              </option>
            ))}
          </Select>
        ) : kind === 'textarea' ? (
          <Textarea ref={control} value={draft} disabled={saving} onChange={(e) => setDraft(e.target.value)} onKeyDown={shared.onKeyDown} onBlur={shared.onBlur} rows={6} />
        ) : (
          <Input
            ref={control}
            value={draft}
            disabled={saving}
            inputMode={inputMode}
            autoComplete={autoComplete}
            maxLength={maxLength}
            onChange={(e) => setDraft(format ? format(e.target.value) : e.target.value)}
            onKeyDown={shared.onKeyDown}
            onBlur={shared.onBlur}
          />
        )}
      </Field>
      <span className="text-sm text-ink-muted" aria-live="polite">
        {saving ? 'Saving' : null}
      </span>
    </div>
  );
}
