/**
 * Counts open inline editors, so an overlay can let Escape cancel an edit before it closes the panel.
 * Module state on purpose: overlays read it on Escape without a context provider.
 */
let activeEdits = 0;

export function beginInlineEdit(): void {
  activeEdits += 1;
}

export function endInlineEdit(): void {
  activeEdits = Math.max(0, activeEdits - 1);
}

export function hasInlineEdit(): boolean {
  return activeEdits > 0;
}
