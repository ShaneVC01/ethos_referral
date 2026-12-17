import type { PermissionInfo } from '@/domain';

/**
 * Switching a permission on also switches on the ones it cannot work without (edit a referral needs open referrals).
 * Switching one off also switches off everything that needs it. The database checks the same rule again on save.
 */
export function togglePermission(current: ReadonlySet<string>, key: string, on: boolean, catalogue: readonly PermissionInfo[]): Set<string> {
  const next = new Set(current);
  const add = (k: string) => {
    if (next.has(k)) return;
    next.add(k);
    catalogue.find((p) => p.key === k)?.requires.forEach(add);
  };
  const drop = (k: string) => {
    if (!next.delete(k)) return;
    catalogue.filter((p) => p.requires.includes(k)).forEach((p) => drop(p.key));
  };
  if (on) add(key);
  else drop(key);
  return next;
}

export const sameSet = (a: ReadonlySet<string>, b: ReadonlySet<string>) => a.size === b.size && [...a].every((k) => b.has(k));
