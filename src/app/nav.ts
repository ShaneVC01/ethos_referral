import { canDoAny, SETTINGS_PERMISSIONS, type PermissionNeed, type PermissionSubject } from '@/domain';
import type { UiIconName } from '@/components/ui/icons';

export type NavGroup = 'Work' | 'Insights' | 'Admin';

export interface NavItem {
  to: string;
  label: string;
  icon: UiIconName;
  /** The permission that makes this page available (a list means any one of them). Omitted means every signed in person. */
  permission?: PermissionNeed;
  /** Sidebar section. Phone bottom nav and More sheet use the same list. */
  group: NavGroup;
  /** Shown in the phone bottom nav (4 items maximum). The rest live under the More sheet. */
  bottom?: boolean;
  /** false keeps the item out of the desktop sidebar (the page is reached another way, here the header button). */
  sidebar?: false;
  /** Matches sub-routes too, for example /referrals/123 keeps All referrals active. */
  match?: 'exact' | 'prefix';
}

export const NAV_ITEMS: NavItem[] = [
  { to: '/', label: 'Work queue', icon: 'calendar', permission: 'referral.view', group: 'Work', bottom: true, match: 'exact' },
  { to: '/referrals', label: 'All referrals', icon: 'referrals', permission: 'referral.view', group: 'Work', bottom: true, match: 'prefix' },
  // New referral has a button in the top bar on desktop, so it is not in the sidebar. Phones have no top bar button, so it stays in the bottom bar.
  { to: '/referrals/new', label: 'New referral', icon: 'plus', permission: 'referral.create', group: 'Work', bottom: true, sidebar: false, match: 'exact' },
  { to: '/inbox', label: 'Inbox', icon: 'inbox', permission: 'sms.review', group: 'Work', bottom: true, match: 'prefix' },
  { to: '/notices', label: 'Referrer notices', icon: 'mail', permission: 'notice.manage', group: 'Work', match: 'prefix' },
  { to: '/dashboard', label: 'Dashboard', icon: 'dashboard', permission: 'dashboard.view', group: 'Insights', match: 'prefix' },
  { to: '/referrers', label: 'Referrers', icon: 'referrers', permission: 'referrer.view', group: 'Insights', match: 'prefix' },
  { to: '/do-not-contact', label: 'Do not contact', icon: 'ban', permission: 'referral.view', group: 'Insights', match: 'prefix' },
  { to: '/import', label: 'Import', icon: 'upload', permission: 'import.run', group: 'Admin', match: 'prefix' },
  { to: '/settings', label: 'Settings', icon: 'settings', permission: SETTINGS_PERMISSIONS, group: 'Admin', match: 'prefix' },
];

export const NAV_GROUPS: NavGroup[] = ['Work', 'Insights', 'Admin'];

/** The pages this person may open, from the permission list the server sent. */
export function navForUser(subject: PermissionSubject): NavItem[] {
  return NAV_ITEMS.filter((item) => !item.permission || canDoAny(subject, item.permission));
}
