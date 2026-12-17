import type { StaffRole } from './enums';

/**
 * Permissions: what a signed in person may do. One key per ability, named area.action.
 *
 * In Supabase this is data, not code. The tables roles, permissions and role_permissions hold it
 * (supabase/migrations/0004_reference_data.sql), the single function public.authorize() enforces it in every
 * RLS policy and every write function, and api.app_bootstrap() sends the signed in user's list to the app.
 * The UI hides or disables controls from that list. The server is the real boundary.
 *
 * ROLE_PERMISSIONS below is a reference copy of the starting grants. The app never reads it to decide anything for a signed
 * in person, and scripts/check-permissions.mjs fails the build when it drifts from the database. When you add a permission: add the key here, add it to
 * 0004's catalogue (or a later migration), grant it to roles, and check it in the write function and policy.
 */
export const PERMISSIONS = [
  'dashboard.view',
  'referral.view',
  'referral.create',
  'referral.edit',
  'referral.batch',
  'referral.export',
  'contact.log',
  'sms.send',
  'sms.review',
  'notice.manage',
  'attachment.manage',
  'referrer.view',
  'referrer.create',
  'referrer.edit',
  'referrer.deactivate',
  'practice.edit',
  'audit.view',
  'lookups.view',
  'lookups.edit',
  'templates.edit',
  'cadence.edit',
  'settings.edit',
  'import.run',
  'staff.edit',
  'users.manage',
  'roles.manage',
] as const;
export type Permission = (typeof PERMISSIONS)[number];

/** Older name used across the app. */
export type Capability = Permission;

const AGENT: Permission[] = [
  'referral.view', 'referral.create', 'referral.edit', 'referral.batch', 'contact.log',
  'sms.send', 'sms.review', 'notice.manage', 'attachment.manage',
  'referrer.view', 'referrer.create', 'referrer.edit', 'practice.edit',
  'audit.view', 'lookups.view',
];
const MANAGER: Permission[] = [
  ...AGENT,
  'dashboard.view', 'referrer.deactivate', 'lookups.edit', 'templates.edit', 'cadence.edit',
  'settings.edit', 'import.run', 'staff.edit',
];

/** Mirror of the 0004 grants (reference only, checked against the database by check-permissions). */
export const ROLE_PERMISSIONS: Record<StaffRole, readonly Permission[]> = {
  admin: PERMISSIONS,
  manager: MANAGER,
  agent: AGENT,
};

/**
 * Plain-language reason shown as a tooltip beside a disabled control, and as the error when a write is refused.
 * Roles are editable (Settings, Roles and permissions), so these never name a role: they say what is missing.
 */
const PERMISSION_REASONS: Partial<Record<Permission, string>> = {
  'referral.edit': 'Your role cannot change referral details. Ask an administrator if you need this.',
  'referrer.create': 'Your role cannot add referrers. Ask an administrator if you need this.',
  'referrer.edit': 'Your role cannot edit referrers. Ask an administrator if you need this.',
  'referrer.deactivate': 'Your role cannot deactivate referrers. Ask an administrator if you need this.',
  'practice.edit': 'Your role cannot edit practices. Ask an administrator if you need this.',
  'lookups.edit': 'Your role cannot change clinics, orthodontists or the roster. Ask an administrator if you need this.',
  'staff.edit': 'Your role cannot change staff members. Ask an administrator if you need this.',
  'templates.edit': 'Your role cannot change message wording. Ask an administrator if you need this.',
  'cadence.edit': 'Your role cannot change the cadence. Ask an administrator if you need this.',
  'settings.edit': 'Your role cannot change settings. Ask an administrator if you need this.',
  'import.run': 'Your role cannot run imports. Ask an administrator if you need this.',
  'dashboard.view': 'Your role cannot see the dashboard. Ask an administrator if you need this.',
  'users.manage': 'Your role cannot manage users. Ask an administrator if you need this.',
  'roles.manage': 'Your role cannot manage roles. Ask an administrator if you need this.',
};
export const CAPABILITY_REASONS = PERMISSION_REASONS;

/** Who is asking: a signed in user (with the server's permission list), or a bare role. */
export type PermissionSubject = StaffRole | { permissions: readonly Permission[] } | null | undefined;

export function canDo(subject: PermissionSubject, permission: Permission): boolean {
  if (!subject) return false;
  if (typeof subject === 'string') return ROLE_PERMISSIONS[subject]?.includes(permission) ?? false;
  return subject.permissions.includes(permission);
}

/** One permission, or a list where holding any one of them is enough (a page several permissions open). */
export type PermissionNeed = Permission | readonly Permission[];

export function canDoAny(subject: PermissionSubject, need: PermissionNeed): boolean {
  return typeof need === 'string' ? canDo(subject, need) : need.some((p) => canDo(subject, p));
}

/**
 * The Settings page opens for anyone who may change something on it. Each tab then checks its own permission
 * (lookups.view is left out on purpose: it is read only and nearly everyone holds it).
 */
export const SETTINGS_PERMISSIONS: readonly Permission[] = [
  'settings.edit', 'cadence.edit', 'templates.edit', 'lookups.edit', 'staff.edit', 'users.manage', 'roles.manage',
];

/** The reason to show when a permission is not available, or null when it is allowed. */
export function denialReason(subject: PermissionSubject, permission: Permission): string | null {
  if (canDo(subject, permission)) return null;
  return PERMISSION_REASONS[permission] ?? 'Your role does not allow this.';
}
