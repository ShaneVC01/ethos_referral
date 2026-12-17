import { useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { Button } from '@/components/ui/button';
import { Panel } from '@/components/ui/surfaces';
import { useAuth, type NoAccessReason } from './auth';
import { AuthLayout } from './AuthLayout';

const COPY: Record<NoAccessReason, { title: string; body: string }> = {
  deactivated: {
    title: 'Your account is not active',
    body: 'An administrator has switched this account off. Ask them to reactivate it, then choose Check again.',
  },
  no_profile: {
    title: 'Your account is not set up',
    body: 'You are signed in, but there is no staff profile for this account. Ask an administrator to check it.',
  },
  error: {
    title: 'We could not load your account',
    body: 'The check failed, which is usually a connection problem. Check your connection and try again.',
  },
};

/** Shown instead of the app when a signed in person has no access. Nothing from the app loads behind it. */
export function NoAccessPage() {
  const { noAccess, refresh, signOut } = useAuth();
  const navigate = useNavigate();
  const [busy, setBusy] = useState(false);
  const copy = COPY[noAccess ?? 'error'];

  const check = async () => {
    setBusy(true);
    await refresh();
    setBusy(false);
  };
  const leave = async () => {
    await signOut();
    navigate('/login', { replace: true });
  };

  return (
    <AuthLayout>
      <Panel title={copy.title}>
        <div className="flex flex-col gap-5">
          <p className="text-base text-ink-muted">{copy.body}</p>
          <div className="flex flex-col gap-2">
            <Button onClick={check} disabled={busy} className="w-full">
              {busy ? 'Checking' : 'Check again'}
            </Button>
            <Button variant="ghost" onClick={leave} className="w-full">
              Sign out
            </Button>
          </div>
        </div>
      </Panel>
    </AuthLayout>
  );
}
