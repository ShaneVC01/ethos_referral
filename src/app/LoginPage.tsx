import { useState, type FormEvent } from 'react';
import { Link, Navigate, useLocation } from 'react-router-dom';
import { Button } from '@/components/ui/button';
import { Field, Input } from '@/components/ui/forms';
import { Panel } from '@/components/ui/surfaces';
import { signInWithPassword } from '@/lib/auth-api';
import { useAuth } from './auth';
import { AuthLayout, AuthLoading } from './AuthLayout';

/** Staff sign in with their Ethos email and password. */
export function LoginPage() {
  const { status } = useAuth();
  const location = useLocation();
  const from = (location.state as { from?: string } | null)?.from ?? '/';

  if (status === 'loading') return <AuthLoading />;
  // Signed in (or signed in without access, which the guard explains): go where the person was headed.
  if (status === 'signedIn' || status === 'noAccess') return <Navigate to={from} replace />;

  return <AuthLayout><PasswordLogin /></AuthLayout>;
}

function PasswordLogin() {
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  const submit = async (e: FormEvent<HTMLFormElement>) => {
    e.preventDefault();
    if (!email.trim() || !password) {
      setError('Enter your email and password.');
      return;
    }
    setBusy(true);
    setError(null);
    try {
      await signInWithPassword(email, password);
      // Stay busy: the session change moves this page on to the app.
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Could not sign in. Please try again.');
      setBusy(false);
    }
  };

  return (
    <Panel title="Sign in" description="Use your Ethos email address.">
      <form onSubmit={submit} className="flex flex-col gap-5" noValidate>
        <Field label="Email" required>
          <Input type="email" name="email" autoComplete="username" value={email} onChange={(e) => setEmail(e.target.value)} autoFocus />
        </Field>
        <Field label="Password" required error={error ?? undefined}>
          <Input type="password" name="password" autoComplete="current-password" value={password} onChange={(e) => setPassword(e.target.value)} />
        </Field>
        <Button type="submit" size="lg" className="w-full" disabled={busy}>
          {busy ? 'Signing in' : 'Sign in'}
        </Button>
        <div className="flex flex-col items-center gap-1 text-sm">
          <Link to="/forgot-password" className="text-accent underline underline-offset-4">
            Forgot your password?
          </Link>
          <span className="text-ink-muted">
            New to Ethos Referrals?{' '}
            <Link to="/register" className="text-accent underline underline-offset-4">
              Create an account
            </Link>
          </span>
        </div>
      </form>
    </Panel>
  );
}
