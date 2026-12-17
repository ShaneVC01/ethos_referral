import { useState, type ReactNode } from 'react';
import { Button } from '@/components/ui/button';
import { Popover } from '@/components/ui/overlays';
import { ICONS, type UiIconName } from '@/components/ui/icons';
import { canDo } from '@/domain';
import type { BatchDialogKind } from './BatchDialog';
import { useSessionUser } from './queue-hooks';

/** The rest of the batch actions, and the ones that cannot be batched, with the reason for each. */
export function BatchMoreMenu({ onPick }: { onPick: (kind: BatchDialogKind) => void }) {
  const [open, setOpen] = useState(false);
  const canExport = canDo(useSessionUser(), 'referral.export');
  const pick = (kind: BatchDialogKind) => {
    setOpen(false);
    onPick(kind);
  };
  return (
    <Popover
      open={open}
      onOpenChange={setOpen}
      align="start"
      trigger={
        <Button variant="secondary" icon="more" aria-label="More batch actions">
          More
        </Button>
      }
    >
      <div role="menu" className="flex min-w-64 flex-col">
        <MenuItem onSelect={() => pick('assign_owner')} icon="user">
          Assign owner
        </MenuItem>
        <MenuItem onSelect={() => pick('to_call_us')} icon="phone">
          Mark to call us
        </MenuItem>
        <MenuItem onSelect={() => pick('close_unsuccessful')} icon="x">
          Close as unsuccessful
        </MenuItem>
        {canExport ? (
          <MenuItem onSelect={() => pick('export_csv')} icon="download">
            Export to CSV
          </MenuItem>
        ) : null}
        <div className="mt-2 flex flex-col gap-1 border-t border-line-subtle pt-2" role="none">
          <p className="px-2 text-sm text-ink-muted">One at a time only:</p>
          <DisabledMenuItem icon="check" reason="Each booking has its own booking date.">
            Appointment booked
          </DisabledMenuItem>
          <DisabledMenuItem icon="ban" reason="Needs a reason for each referral.">
            Do not contact
          </DisabledMenuItem>
          <DisabledMenuItem icon="x" reason="Needs a reason for each referral.">
            Declined
          </DisabledMenuItem>
        </div>
      </div>
    </Popover>
  );
}

function DisabledMenuItem({ icon, reason, children }: { icon: UiIconName; reason: string; children: ReactNode }) {
  const Icon = ICONS[icon];
  return (
    <div role="menuitem" aria-disabled="true" title={reason} className="flex min-h-10 cursor-not-allowed flex-col justify-center rounded-control px-2 text-left text-base text-ink-muted">
      <span className="flex items-center gap-2">
        <Icon size={16} strokeWidth={1.5} aria-hidden="true" />
        {children}
      </span>
      <span className="pl-6 text-sm">{reason}</span>
    </div>
  );
}

function MenuItem({ icon, onSelect, children }: { icon: UiIconName; onSelect: () => void; children: ReactNode }) {
  const Icon = ICONS[icon];
  return (
    <button type="button" role="menuitem" onClick={onSelect} className="flex h-10 items-center gap-2 rounded-control px-2 text-left text-base text-ink hover:bg-panel">
      <Icon size={16} strokeWidth={1.5} aria-hidden="true" className="text-ink-muted" />
      {children}
    </button>
  );
}
