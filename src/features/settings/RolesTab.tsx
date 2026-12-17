import { useEffect, useMemo, useState } from 'react';
import { useAuth } from '@/app/auth';
import { Badge } from '@/components/ui/badges';
import { SaveBar } from '@/components/ui/save-bar';
import { Checkbox } from '@/components/ui/forms';
import { Panel, Skeleton } from '@/components/ui/surfaces';
import { notifyError, notifySuccess } from '@/components/ui/toast';
import { useRolesMatrix, useSetRolePermissions } from '@/data/hooks';
import type { PermissionInfo, RoleGrant, StaffRole } from '@/domain';
import { sameSet, togglePermission } from './role-grid';
import type { TabProps } from './types';

/**
 * Settings, Roles and permissions (Administrators). A grid of permissions down and roles across. Pick what each role
 * may do, then save. Administrator is fixed (it always holds everything) and so is the role you hold yourself.
 */
export function RolesTab({ onDirtyChange }: TabProps) {
  const { user } = useAuth();
  const matrix = useRolesMatrix();
  const save = useSetRolePermissions();
  // Only roles with unsaved changes are held here. Everything else reads straight from the server copy.
  const [edits, setEdits] = useState<Partial<Record<StaffRole, Set<string>>>>({});
  const [note, setNote] = useState('');

  const roles = matrix.data?.roles;
  const catalogue = matrix.data?.permissions;

  const baseline = useMemo(() => new Map((roles ?? []).map((r) => [r.key, new Set(r.permissions)])), [roles]);
  const effective = (role: RoleGrant): ReadonlySet<string> => edits[role.key] ?? baseline.get(role.key) ?? new Set<string>();
  const dirtyRoles = (roles ?? []).filter((r) => edits[r.key] && !sameSet(edits[r.key]!, baseline.get(r.key) ?? new Set()));
  const dirty = dirtyRoles.length > 0;

  useEffect(() => {
    onDirtyChange(dirty);
  }, [dirty, onDirtyChange]);
  useEffect(() => () => onDirtyChange(false), [onDirtyChange]);

  const groups = useMemo(() => {
    const out: { category: string; items: PermissionInfo[] }[] = [];
    for (const p of catalogue ?? []) {
      const last = out[out.length - 1];
      if (last && last.category === p.category) last.items.push(p);
      else out.push({ category: p.category, items: [p] });
    }
    return out;
  }, [catalogue]);

  if (matrix.isError) {
    return (
      <Panel title="Roles and permissions">
        <p role="alert" className="text-base text-danger">
          {matrix.error instanceof Error ? matrix.error.message : 'The roles could not be loaded.'}
        </p>
      </Panel>
    );
  }
  if (!roles || !catalogue) return <Skeleton className="h-96 w-full" />;

  const lockReason = (role: RoleGrant): string | null =>
    role.key === 'admin' ? 'Administrators always hold every permission.' : role.key === user?.role ? 'You cannot change the role you hold yourself.' : null;

  const change = (role: RoleGrant, key: string, on: boolean) => {
    const before = effective(role);
    const after = togglePermission(before, key, on, catalogue);
    setEdits((e) => ({ ...e, [role.key]: after }));
    const label = (k: string) => catalogue.find((p) => p.key === k)?.label ?? k;
    const also = [...(on ? after : before)].filter((k) => k !== key && (on ? !before.has(k) : !after.has(k))).map(label);
    setNote(also.length ? `${on ? 'Also switched on' : 'Also switched off'} for ${role.label}: ${also.join(', ')}.` : '');
  };

  const discard = () => {
    setEdits({});
    setNote('');
  };

  const saveAll = async () => {
    const saved: string[] = [];
    for (const role of dirtyRoles) {
      try {
        await save.mutateAsync({ role: role.key, permissions: [...effective(role)] });
        saved.push(role.label);
        setEdits((e) => {
          const rest = { ...e };
          delete rest[role.key];
          return rest;
        });
      } catch (error) {
        notifyError(error instanceof Error ? error.message : `${role.label} could not be saved. Try again.`);
        if (saved.length) notifySuccess(`Saved ${saved.join(' and ')}.`);
        return;
      }
    }
    setNote('');
    notifySuccess(`Saved ${saved.join(' and ')}. Changes apply to the next thing each person does.`);
  };

  return (
    <Panel
      title="Roles and permissions"
      description="Choose what each role can do. Ticking a permission also ticks the ones it needs. People see menu changes the next time they sign in or reload the page, but the system applies your change to their next action straight away."
    >
      <SaveBar dirty={dirty} saving={save.isPending} saveLabel="Save changes" onSave={() => void saveAll()} onDiscard={discard} />
      <p role="status" aria-live="polite" className="mb-3 min-h-5 text-sm text-ink-muted">
        {note}
      </p>

      <div className="overflow-x-auto rounded-panel border border-line">
        <table className="w-full min-w-[40rem] border-collapse text-base">
          <caption className="sr-only">What each role can do. One row per permission, one column per role.</caption>
          <thead>
            <tr className="border-b border-line bg-panel text-left">
              <th scope="col" className="px-4 py-3 text-sm font-semibold text-ink">
                Permission
              </th>
              {roles.map((role) => (
                <th key={role.key} scope="col" className="w-36 px-3 py-3 text-sm font-semibold text-ink">
                  <span className="block">{role.label}</span>
                  <span className="block text-xs font-normal text-ink-muted">
                    {role.userCount} {role.userCount === 1 ? 'person' : 'people'}
                  </span>
                  {lockReason(role) ? (
                    <Badge tone="neutral" icon="lock" title={lockReason(role) ?? undefined} className="mt-1">
                      Fixed
                    </Badge>
                  ) : null}
                </th>
              ))}
            </tr>
          </thead>
          {groups.map((group) => (
            <tbody key={group.category}>
              <tr className="border-b border-line-subtle bg-canvas">
                <th scope="rowgroup" colSpan={roles.length + 1} className="px-4 py-2 text-left text-xs font-semibold uppercase tracking-wide text-ink-muted">
                  {group.category}
                </th>
              </tr>
              {group.items.map((p) => (
                <tr key={p.key} className="border-b border-line-subtle last:border-b-0">
                  <th scope="row" className="px-4 py-3 text-left align-top font-normal">
                    <span className="block text-base font-medium text-ink">{p.label}</span>
                    {p.description ? <span className="block text-sm text-ink-muted">{p.description}</span> : null}
                    {p.requires.length ? (
                      <span className="block text-sm text-ink-muted">
                        Needs: {p.requires.map((k) => catalogue.find((c) => c.key === k)?.label ?? k).join(', ')}
                      </span>
                    ) : null}
                  </th>
                  {roles.map((role) => (
                    <td key={role.key} className="px-3 py-3 align-top">
                      <Checkbox
                        checked={role.key === 'admin' ? true : effective(role).has(p.key)}
                        disabled={!!lockReason(role) || save.isPending}
                        onCheckedChange={(on) => change(role, p.key, on)}
                        label={`${role.label}: ${p.label}`}
                        hideLabel
                      />
                    </td>
                  ))}
                </tr>
              ))}
            </tbody>
          ))}
        </table>
      </div>
    </Panel>
  );
}
