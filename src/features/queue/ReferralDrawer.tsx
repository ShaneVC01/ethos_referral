import { useState } from 'react';
import { Link } from 'react-router-dom';
import { Sheet } from '@/components/ui/overlays';
import { ICONS } from '@/components/ui/icons';
import { useReferral } from '@/data/hooks';
import type { TodayItem } from './queue-model';
import { ReferralDetailView } from './ReferralDetailView';

export interface ReferralDrawerProps {
  /** The open referral, or null when closed. Keep the component mounted so the close animation can run. */
  id: string | null;
  focusItem?: TodayItem | null;
  /** Opens an inline editor on load: 'phone' from the row menu. */
  editField?: string | null;
  onClose: () => void;
}

/**
 * The referral record as a slide-over panel from the right. It overlays the list, so the list keeps its full width
 * and does not reflow. On phones it takes the full width. Escape, the scrim and the close button all close it,
 * and focus returns to the row. Changing `id` updates the content without replaying the open animation.
 */
export function ReferralDrawer({ id, focusItem = null, editField = null, onClose }: ReferralDrawerProps) {
  // Keep the last referral while the panel animates out, so the content does not blank during the exit.
  const [shownId, setShownId] = useState<string | null>(id);
  if (id && id !== shownId) setShownId(id);
  const current = id ?? shownId;

  const referral = useReferral(current ?? undefined);
  const reference = referral.data?.referenceNumber;

  return (
    <Sheet
      open={!!id}
      onOpenChange={(next) => {
        if (!next) onClose();
      }}
      title={reference ? `Referral ${reference}` : 'Referral'}
      size="wide"
      onCloseAutoFocus={(event) => {
        // Return focus to the list (the table takes j and k), since the row that opened the panel is not focusable.
        const list = document.querySelector<HTMLElement>('[aria-label*="Use j and k"]');
        if (!list) return;
        event.preventDefault();
        list.focus({ preventScroll: true });
      }}
      headerActions={
        current ? (
          <Link
            to={`/referrals/${current}/full`}
            className="inline-flex h-11 items-center gap-1.5 rounded-control px-2 text-sm font-medium text-accent hover:bg-panel md:h-9"
          >
            <ICONS.edit size={16} strokeWidth={1.5} aria-hidden="true" />
            Open full page
          </Link>
        ) : null
      }
    >
      {current ? (
        <ReferralDetailView
          key={current}
          id={current}
          backTo=""
          focusItem={id === current ? focusItem : null}
          variant="drawer"
          onDeleted={onClose}
          editField={id === current ? editField : null}
        />
      ) : null}
    </Sheet>
  );
}
