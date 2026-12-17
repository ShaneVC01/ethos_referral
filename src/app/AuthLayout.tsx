import type { ReactNode } from 'react';

/** The frame for every signed out screen: logo, product name and a narrow centred column. */
export function AuthLayout({ children }: { children: ReactNode }) {
  return (
    <div className="flex min-h-dvh flex-col items-center justify-center bg-canvas p-4 safe-top safe-bottom">
      <div className="flex w-full max-w-sm flex-col gap-6">
        <div className="flex flex-col items-center gap-3">
          <span className="flex h-12 items-center rounded-control bg-white px-3 shadow-card">
            <img src="/brand/ethos-logo.png" alt="Ethos Orthodontics" className="h-8 w-auto" />
          </span>
          <h1 className="text-xl font-semibold text-ink">Ethos Referrals</h1>
        </div>
        {children}
      </div>
    </div>
  );
}

/** Shown while the session check runs, so a signed in person never sees a flash of the sign in screen. */
export function AuthLoading() {
  return (
    <div role="status" className="flex min-h-dvh items-center justify-center bg-canvas p-4 text-base text-ink-muted">
      Loading
    </div>
  );
}
