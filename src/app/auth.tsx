import { createContext, useCallback, useContext, useEffect, useMemo, useRef, useState, type ReactNode } from 'react';
import { useQueryClient } from '@tanstack/react-query';
import type { Session } from '@supabase/supabase-js';
import { PERMISSIONS, STAFF_ROLES, type Permission, type SessionUser, type StaffRole } from '@/domain';
import { signOutLocal } from '@/lib/auth-api';
import { getSupabase, rpc } from '@/lib/supabase';

/**
 * Who is signed in. Real accounts only: the session lives in Supabase Auth. Role and permissions come from the server in
 * one request (api.app_bootstrap) and are only used to hide controls. The database decides what each request may do.
 */
export type AuthStatus = 'loading' | 'signedOut' | 'signedIn' | 'noAccess';
/** Why a signed in person has no access: switched off, no profile row, or the check itself failed. */
export type NoAccessReason = 'deactivated' | 'no_profile' | 'error';

interface AuthContextValue {
  status: AuthStatus;
  user: SessionUser | null;
  noAccess: NoAccessReason | null;
  signOut: () => Promise<void>;
  /** Asks the server again who this is. Used by "Check again" after an administrator changes the account. */
  refresh: () => Promise<void>;
}

const AuthContext = createContext<AuthContextValue | null>(null);

interface AuthState {
  status: AuthStatus;
  user: SessionUser | null;
  noAccess: NoAccessReason | null;
}

const SIGNED_OUT: AuthState = { status: 'signedOut', user: null, noAccess: null };

interface Bootstrap {
  state: 'active' | 'deactivated' | 'no_profile';
  user?: { id: string; email: string };
  role?: { key: StaffRole; label: string };
  staff?: { id: string; initials: string; name: string; firstName?: string } | null;
  permissions?: string[];
}

const KNOWN_PERMISSIONS = new Set<string>(PERMISSIONS);

function toSessionUser(b: Bootstrap): SessionUser | null {
  if (!b.user || !b.role || !STAFF_ROLES.includes(b.role.key)) return null;
  const email = b.user.email;
  const fallbackName = email.split('@')[0] ?? email;
  return {
    // The staff record id is the actor on every write. Without one, fall back to the login id.
    id: b.staff?.id ?? b.user.id,
    name: b.staff?.name ?? fallbackName,
    firstName: b.staff?.firstName ?? b.staff?.name?.split(' ')[0] ?? fallbackName,
    initials: b.staff?.initials ?? fallbackName.slice(0, 2).toUpperCase(),
    role: b.role.key,
    email,
    // A permission this build does not know about is ignored. It cannot unlock anything in this app.
    permissions: (b.permissions ?? []).filter((p): p is Permission => KNOWN_PERMISSIONS.has(p)),
  };
}

function SupabaseAuthProvider({ children }: { children: ReactNode }) {
  const qc = useQueryClient();
  const [state, setState] = useState<AuthState>({ status: 'loading', user: null, noAccess: null });
  // Newest request wins, so a slow answer for an earlier session cannot overwrite a later one.
  const seq = useRef(0);
  // The login whose details are on screen. Same login again (a token refresh) needs no new request.
  const loadedFor = useRef<string | null>(null);

  const apply = useCallback(
    async (session: Session | null, force: boolean) => {
      const mine = ++seq.current;
      if (!session) {
        // Cached rows belong to the person who left. Never show them to the next person at this desk.
        if (loadedFor.current !== null) qc.clear();
        loadedFor.current = null;
        setState(SIGNED_OUT);
        return;
      }
      if (!force && loadedFor.current === session.user.id) return;
      try {
        const boot = await rpc<Bootstrap>('app_bootstrap');
        if (mine !== seq.current) return;
        if (loadedFor.current !== null && loadedFor.current !== session.user.id) qc.clear();
        loadedFor.current = session.user.id;
        if (boot.state !== 'active') {
          setState({ status: 'noAccess', user: null, noAccess: boot.state });
          return;
        }
        const user = toSessionUser(boot);
        setState(user ? { status: 'signedIn', user, noAccess: null } : { status: 'noAccess', user: null, noAccess: 'no_profile' });
      } catch {
        if (mine !== seq.current) return;
        setState({ status: 'noAccess', user: null, noAccess: 'error' });
      }
    },
    [qc],
  );

  useEffect(() => {
    const { data } = getSupabase().auth.onAuthStateChange((event, session) => {
      // Do not call Supabase from inside this callback: it can deadlock the auth lock. Hand off to the next tick.
      setTimeout(() => void apply(session, event === 'USER_UPDATED'), 0);
    });
    return () => data.subscription.unsubscribe();
  }, [apply]);

  const signOut = useCallback(async () => {
    await signOutLocal().catch(() => undefined);
    await apply(null, true);
  }, [apply]);

  const refresh = useCallback(async () => {
    const { data } = await getSupabase().auth.getSession();
    await apply(data.session, true);
  }, [apply]);

  const value = useMemo<AuthContextValue>(
    () => ({
      ...state,
      signOut,
      refresh,
    }),
    [state, signOut, refresh],
  );
  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>;
}

export function AuthProvider({ children }: { children: ReactNode }) {
  return <SupabaseAuthProvider>{children}</SupabaseAuthProvider>;
}

export function useAuth(): AuthContextValue {
  const ctx = useContext(AuthContext);
  if (!ctx) throw new Error('useAuth must be used inside AuthProvider');
  return ctx;
}

export const ROLE_LABELS: Record<StaffRole, string> = {
  admin: 'Administrator',
  manager: 'Manager',
  agent: 'Agent',
};
