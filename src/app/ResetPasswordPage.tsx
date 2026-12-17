import { useState, type FormEvent } from 'react';
import { Link, useNavigate } from 'react-router-dom';
import { Button } from '@/components/ui/button';
import { Field, Input } from '@/components/ui/forms';
import { Panel } from '@/components/ui/surfaces';
import { MIN_PASSWORD_LENGTH, passwordProblem, updatePassword } from '@/lib/auth-api';
import { AuthLayout, AuthLoading } from './AuthLayout';
import { useLinkSession } from './useLinkSession';

/** Where the password reset link lands. The link signs the person in just enough to choose a new password. */
export function ResetPasswordPage() {
  const session = useLinkSession();
  const navigate = useNavigate();
  const [password, setPassword] = useState('');
  const [confirm, setConfirm] = useState('');
  const [errors, setErrors] = useState<{ password?: string; confirm?: string }>({});
  const [formError, setFormError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const [done, setDone] = useState(false);

  if (session === 'checking') return <AuthLoading />;

  if (session === 'no') {
    return (
      <AuthLayout>
        <Panel title="That link cannot be used">
          <div className="flex flex-col gap-4 text-base text-ink-muted">
            <p>The link has expired, was used already, or was opened in a different browser from the one you asked from.</p>
            <Link to="/forgot-password" className="text-accent underline underline-offset-4">
              Send a new reset link
            </Link>
          </div>
        </Panel>
      </AuthLayout>
    );
  }

  if (done) {
    return (
      <AuthLayout>
        <Panel title="Password changed">
          <div className="flex flex-col gap-5 text-base text-ink-muted">
            <p>Your new password is set and you are signed in.</p>
            <Button size="lg" className="w-full" onClick={() => navigate('/', { replace: true })}>
              Continue
            </Button>
          </div>
        </Panel>
      </AuthLayout>
    );
  }

  const submit = async (e: FormEvent<HTMLFormElement>) => {
    e.preventDefault();
    const problem = passwordProblem(password);
    const next = problem ? { password: problem } : confirm !== password ? { confirm: 'The two passwords do not match.' } : {};
    setErrors(next);
    setFormError(null);
    if (Object.keys(next).length > 0) return;

    setBusy(true);
    try {
      await updatePassword(password);
      setDone(true);
    } catch (err) {
      setFormError(err instanceof Error ? err.message : 'Could not change the password. Please try again.');
    } finally {
      setBusy(false);
    }
  };

  return (
    <AuthLayout>
      <Panel title="Choose a new password">
        <form onSubmit={submit} className="flex flex-col gap-5" noValidate>
          <Field label="New password" required hint={`At least ${MIN_PASSWORD_LENGTH} characters, with letters and numbers.`} error={errors.password}>
            <Input type="password" name="new-password" autoComplete="new-password" value={password} onChange={(e) => setPassword(e.target.value)} autoFocus />
          </Field>
          <Field label="Confirm new password" required error={errors.confirm ?? formError ?? undefined}>
            <Input type="password" name="confirm-password" autoComplete="new-password" value={confirm} onChange={(e) => setConfirm(e.target.value)} />
          </Field>
          <Button type="submit" size="lg" className="w-full" disabled={busy}>
            {busy ? 'Saving' : 'Save password'}
          </Button>
        </form>
      </Panel>
    </AuthLayout>
  );
}
