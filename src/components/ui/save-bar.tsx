import { Button } from './button';

export interface SaveBarProps {
  /** The bar only shows while there are unsaved changes. */
  dirty: boolean;
  saving?: boolean;
  /** Keeps Save off while the changes are not valid yet. */
  saveDisabled?: boolean;
  saveLabel: string;
  onSave: () => void;
  onDiscard: () => void;
}

/**
 * Save and Discard, pinned to the bottom right of the screen so they stay in reach however far the page is scrolled.
 * It appears only while there is something to save. Discard sits on the left and Save, the main action, on the right.
 * On a phone it sits above the bottom navigation.
 */
export function SaveBar({ dirty, saving = false, saveDisabled = false, saveLabel, onSave, onDiscard }: SaveBarProps) {
  if (!dirty) return null;
  return (
    <div
      role="region"
      aria-label="Unsaved changes"
      className="fixed bottom-[calc(var(--bottom-nav-height)+env(safe-area-inset-bottom)+0.75rem)] right-3 z-40 flex items-center gap-3 rounded-panel border border-line bg-surface px-3 py-2.5 shadow-[var(--shadow-overlay)] md:bottom-6 md:right-6"
    >
      <p className="hidden text-sm text-ink-muted sm:block">Unsaved changes</p>
      <Button variant="secondary" disabled={saving} onClick={onDiscard}>
        Discard changes
      </Button>
      <Button loading={saving} disabled={saveDisabled} onClick={onSave}>
        {saveLabel}
      </Button>
    </div>
  );
}
