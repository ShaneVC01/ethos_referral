import type { ReactNode } from 'react';
import { Navigate, useLocation } from 'react-router-dom';
import { canDoAny, type PermissionNeed } from '@/domain';
import { useAuth } from './auth';
import { AuthLoading } from './AuthLayout';
import { NoAccessPage } from './NoAccessPage';

/**
 * Waits for the session check, then sends signed out visitors to /login (remembering where they were going).
 * A signed in person whose account is switched off sees the "not active" screen, never the app.
 */
export function RequireAuth({ children }: { children: ReactNode }) {
  const { status } = useAuth();
  const location = useLocation();
  if (status === 'loading') return <AuthLoading />;
  if (status === 'noAccess') return <NoAccessPage />;
  if (status === 'signedOut') {
    return <Navigate to="/login" replace state={{ from: location.pathname }} />;
  }
  return <>{children}</>;
}

/**
 * Shows the page only to people holding the permission (or any one of a list). Others see a plain message, never a flash of content.
 * This is a courtesy: the database refuses the same requests whatever the screen shows.
 */
export function RequirePermission({ permission, children }: { permission: PermissionNeed; children: ReactNode }) {
  const { user } = useAuth();
  if (!canDoAny(user, permission)) {
    return (
      <div className="flex flex-1 flex-col items-center justify-center gap-2 p-8 text-center">
        <p className="text-lg font-semibold text-ink">You do not have access to this page</p>
        <p className="text-base text-ink-muted">Ask an administrator if you need access to this area.</p>
      </div>
    );
  }
  return <>{children}</>;
}
