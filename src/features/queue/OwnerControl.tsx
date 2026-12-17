import { Select } from '@/components/ui/forms';
import { Panel } from '@/components/ui/surfaces';
import { notifyError, notifySuccess } from '@/components/ui/toast';
import { useBatchReferrals, useLookups } from '@/data/hooks';
import { useSessionUser } from './queue-hooks';

/**
 * Who owns a referral, with a quick way to change it. The owner is the assigned person, or when nobody is assigned the
 * person who logged the latest contact. Picking someone assigns the referral to them. A closed referral cannot change owner.
 */
export function OwnerControl({ referralId, ownerId, editable, variant }: { referralId: string; ownerId: string | null; editable: boolean; variant: 'inline' | 'panel' }) {
  const user = useSessionUser();
  const lookups = useLookups();
  const batch = useBatchReferrals();
  const staff = lookups.data?.staff ?? [];
  // The current owner stays in the list even if they have since been deactivated.
  const options = staff.filter((s) => s.active || s.id === ownerId);
  const ownerName = staff.find((s) => s.id === ownerId)?.name ?? '';

  const change = (staffId: string) => {
    batch.mutate(
      { request: { selection: { kind: 'ids', ids: [referralId] }, params: { action: 'assign_owner', staffId } }, actorId: user?.id ?? '' },
      {
        onSuccess: (result) =>
          result.done > 0 ? notifySuccess(`Owner changed to ${staff.find((s) => s.id === staffId)?.name ?? 'the new owner'}`) : notifyError(result.skipped[0]?.reason ?? 'The owner could not be changed.'),
        onError: (error) => notifyError(error instanceof Error ? error.message : 'The owner could not be changed.'),
      },
    );
  };

  const control = editable ? (
    <Select
      aria-label="Owner"
      className={variant === 'inline' ? 'h-9 w-52' : 'w-full'}
      value={ownerId ?? ''}
      disabled={batch.isPending}
      onChange={(e) => change(e.target.value)}
    >
      <option value="" disabled>
        No assigned owner
      </option>
      {options.map((s) => (
        <option key={s.id} value={s.id}>
          {s.name}
          {s.active ? '' : ' (inactive)'}
        </option>
      ))}
    </Select>
  ) : (
    <span className="text-base text-ink">{ownerName || 'No assigned owner'}</span>
  );

  if (variant === 'panel') {
    return (
      <Panel title="Owner" description="Who is working this referral.">
        {control}
      </Panel>
    );
  }
  return (
    <div className="flex items-center gap-2">
      <span className="text-sm text-ink-muted">Owner</span>
      {control}
    </div>
  );
}
