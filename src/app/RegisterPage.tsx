import { useState, type FormEvent } from 'react';
import { Link, Navigate } from 'react-router-dom';
import { Button } from '@/components/ui/button';
import { Field, Input } from '@/components/ui/forms';
import { Panel } from '@/components/ui/surfaces';
import { MIN_PASSWORD_LENGTH, passwordProblem, signUp } from '@/lib/auth-api';
import { useAuth } from './auth';
import { AuthLayout, AuthLoading } from './AuthLayout';

interface FieldErrors {
  name?: string;
  email?: string;
  password?: string;
  confirm?: string;
  form?: string;
}

/**
 * Create an account. Who may register is decided by the database: the very first account becomes the
 * Administrator, after that only the Ethos email domain. This screen just collects the details.
 */
export function RegisterPage() {
  const { status } = useAuth();
  const [name, setName] = useState('');
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [confirm, setConfirm] = useState('');
  const [errors, setErrors] = useState<FieldErrors>({});
  const [busy, setBusy] = useState(false);
  const [sentTo, setSentTo] = useState<string | null>(null);

  if (status === 'loading') return <AuthLoading />;
  if (status === 'signedIn' || status === 'noAccess') return <Navigate to="/" replace />;

  const submit = async (e: FormEvent<HTMLFormElement>) => {
    e.preventDefault();
    const next: FieldErrors = {};
    if (!name.trim()) next.name = 'Enter your full name.';
    if (!/^\S+@\S+\.\S+$/.test(email.trim())) next.email = 'Enter a valid email address.';
    const problem = passwordProblem(password);
    if (problem) next.password = problem;
    else if (confirm !== password) next.confirm = 'The two passwords do not match.';
    setErrors(next);
    if (Object.keys(next).length > 0) return;

    setBusy(true);
    try {
      await signUp({ name, email, password });
      setSentTo(email.trim());
    } catch (err) {
      setErrors({ form: err instanceof Error ? err.message : 'Could not create the account. Please try again.' });
    } finally {
      setBusy(false);
    }
  };

  if (sentTo) {
    return (
      <AuthLayout>
        <Panel title="Check your email">
          <div className="flex flex-col gap-4 text-base text-ink-muted">
            <p>
              We sent a link to <span className="font-medium text-ink">{sentTo}</span>. Open it in this browser to confirm your address and finish creating your account.
            </p>
            <p>It can take a few minutes to arrive. Check your junk folder if you cannot see it.</p>
            <Link to="/login" className="text-accent underline underline-offset-4">
              Back to sign in
            </Link>
          </div>
        </Panel>
      </AuthLayout>
    );
  }

  return (
    <AuthLayout>
      <Panel title="Create your account" description="Registration is limited to Ethos staff. Use your Ethos email address.">
        <form onSubmit={submit} className="flex flex-col gap-5" noValidate>
          <Field label="Full name" required error={errors.name}>
            <Input name="name" autoComplete="name" value={name} onChange={(e) => setName(e.target.value)} autoFocus />
          </Field>
          <Field label="Email" required error={errors.email}>
            <Input type="email" name="email" autoComplete="username" value={email} onChange={(e) => setEmail(e.target.value)} />
          </Field>
          <Field label="Password" required hint={`At least ${MIN_PASSWORD_LENGTH} characters, with letters and numbers.`} error={errors.password}>
            <Input type="password" name="new-password" autoComplete="new-password" value={password} onChange={(e) => setPassword(e.target.value)} />
          </Field>
          <Field label="Confirm password" required error={errors.confirm ?? errors.form}>
            <Input type="password" name="confirm-password" autoComplete="new-password" value={confirm} onChange={(e) => setConfirm(e.target.value)} />
          </Field>
          <Button type="submit" size="lg" className="w-full" disabled={busy}>
            {busy ? 'Creating account' : 'Create account'}
          </Button>
          <p className="text-center text-sm text-ink-muted">
            Already have an account?{' '}
            <Link to="/login" className="text-accent underline underline-offset-4">
              Sign in
            </Link>
          </p>
        </form>
      </Panel>
    </AuthLayout>
  );
}
