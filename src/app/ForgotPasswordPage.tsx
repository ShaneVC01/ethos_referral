import { useState, type FormEvent } from 'react';
import { Link } from 'react-router-dom';
import { Button } from '@/components/ui/button';
import { Field, Input } from '@/components/ui/forms';
import { Panel } from '@/components/ui/surfaces';
import { requestPasswordReset } from '@/lib/auth-api';
import { AuthLayout } from './AuthLayout';

/** Asks for a reset link. The answer is the same whether or not the address has an account. */
export function ForgotPasswordPage() {
  const [email, setEmail] = useState('');
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const [sentTo, setSentTo] = useState<string | null>(null);

  const submit = async (e: FormEvent<HTMLFormElement>) => {
    e.preventDefault();
    if (!/^\S+@\S+\.\S+$/.test(email.trim())) {
      setError('Enter a valid email address.');
      return;
    }
    setBusy(true);
    setError(null);
    try {
      await requestPasswordReset(email);
      setSentTo(email.trim());
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Could not send the email. Please try again.');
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
              If <span className="font-medium text-ink">{sentTo}</span> has an account, we have sent a link to choose a new password. Open it in this browser.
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
      <Panel title="Reset your password" description="Enter your email address and we will send you a link.">
        <form onSubmit={submit} className="flex flex-col gap-5" noValidate>
          <Field label="Email" required error={error ?? undefined}>
            <Input type="email" name="email" autoComplete="username" value={email} onChange={(e) => setEmail(e.target.value)} autoFocus />
          </Field>
          <Button type="submit" size="lg" className="w-full" disabled={busy}>
            {busy ? 'Sending' : 'Send reset link'}
          </Button>
          <Link to="/login" className="text-center text-sm text-accent underline underline-offset-4">
            Back to sign in
          </Link>
        </form>
      </Panel>
    </AuthLayout>
  );
}
