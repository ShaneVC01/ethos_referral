import { Link, Navigate } from 'react-router-dom';
import { Panel } from '@/components/ui/surfaces';
import { AuthLayout, AuthLoading } from './AuthLayout';
import { useLinkSession } from './useLinkSession';

/** Where the email confirmation link lands. A good link signs the person in and moves on to the app. */
export function AuthCallbackPage() {
  const session = useLinkSession();
  if (session === 'checking') return <AuthLoading />;
  if (session === 'yes') return <Navigate to="/" replace />;
  return (
    <AuthLayout>
      <Panel title="We could not sign you in from that link">
        <div className="flex flex-col gap-4 text-base text-ink-muted">
          <p>The link may have expired or been used already. If you opened it in a different browser from the one you registered in, your email may still be confirmed.</p>
          <p>
            <Link to="/login" className="text-accent underline underline-offset-4">
              Try signing in
            </Link>
            . If that does not work, you can{' '}
            <Link to="/forgot-password" className="text-accent underline underline-offset-4">
              reset your password
            </Link>
            .
          </p>
        </div>
      </Panel>
    </AuthLayout>
  );
}
