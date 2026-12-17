import type { ReactNode } from 'react';
import { createBrowserRouter, Link } from 'react-router-dom';
import {
  DashboardPage,
  ImportPage,
  InboxPage,
  NewReferralPage,
  NoticesPage,
  ReferralDetailPage,
  ReferralFullPage,
  DoNotContactPage,
  ReferralsPage,
  ReferrerDetailPage,
  ReferrersPage,
  SettingsPage,
  TodayPage,
} from '@/features';
import { EmptyState } from '@/components/ui/surfaces';
import { SETTINGS_PERMISSIONS, type PermissionNeed } from '@/domain';
import { AppShell } from './AppShell';
import { AuthCallbackPage } from './AuthCallbackPage';
import { ForgotPasswordPage } from './ForgotPasswordPage';
import { RequireAuth, RequirePermission } from './guards';
import { LoginPage } from './LoginPage';
import { RegisterPage } from './RegisterPage';
import { ResetPasswordPage } from './ResetPasswordPage';

/**
 * Route table. Paths are opaque: no patient data in URLs or titles.
 * Every page is wrapped in RequirePermission with the same permission that shows it in the menu (nav.ts), so a role
 * chosen in Settings, Roles and permissions controls the page itself and not only the link. The shell is wrapped in
 * RequireAuth.
 */
const page = (permission: PermissionNeed, element: ReactNode) => <RequirePermission permission={permission}>{element}</RequirePermission>;

export const router = createBrowserRouter([
  { path: '/login', element: <LoginPage /> },
  { path: '/register', element: <RegisterPage /> },
  { path: '/forgot-password', element: <ForgotPasswordPage /> },
  { path: '/reset-password', element: <ResetPasswordPage /> },
  { path: '/auth/callback', element: <AuthCallbackPage /> },
  // The anonymous referral form: no sign in, outside RequireAuth, and loaded on demand so staff screens do not carry it.
  {
    path: '/referral-form',
    lazy: async () => ({ Component: (await import('@/public/ReferralFormPage')).default }),
  },
  {
    element: (
      <RequireAuth>
        <AppShell />
      </RequireAuth>
    ),
    children: [
      { index: true, element: page('referral.view', <TodayPage />) },
      { path: 'referrals', element: page('referral.view', <ReferralsPage />) },
      { path: 'referrals/new', element: page('referral.create', <NewReferralPage />) },
      { path: 'referrals/:id', element: page('referral.view', <ReferralDetailPage />) },
      { path: 'referrals/:id/full', element: page('referral.view', <ReferralFullPage />) },
      { path: 'do-not-contact', element: page('referral.view', <DoNotContactPage />) },
      { path: 'inbox', element: page('sms.review', <InboxPage />) },
      { path: 'notices', element: page('notice.manage', <NoticesPage />) },
      { path: 'referrers', element: page('referrer.view', <ReferrersPage />) },
      { path: 'referrers/:id', element: page('referrer.view', <ReferrerDetailPage />) },
      { path: 'dashboard', element: page('dashboard.view', <DashboardPage />) },
      { path: 'import', element: page('import.run', <ImportPage />) },
      { path: 'settings', element: page(SETTINGS_PERMISSIONS, <SettingsPage />) },
    ],
  },
  {
    path: '*',
    element: (
      <div className="flex min-h-dvh items-center justify-center bg-canvas p-4">
        <EmptyState
          icon="file"
          title="This page could not be found"
          description={<Link to="/" className="text-accent underline underline-offset-4">Go to Today</Link>}
        />
      </div>
    ),
  },
]);
