import { useEffect, useRef } from 'react';

/**
 * The Cloudflare Turnstile widget. The token it hands back is single use and is checked by the Edge Function.
 * The site key is public (VITE_TURNSTILE_SITE_KEY). It is optional: with no key the form shows no check and sends no token,
 * and the Edge Function skips the check while it has no TURNSTILE_SECRET_KEY. Set both to switch the captcha on.
 */
declare global {
  interface Window {
    turnstile?: {
      render: (el: HTMLElement, options: Record<string, unknown>) => string;
      remove: (id: string) => void;
    };
  }
}

const SCRIPT_SRC = 'https://challenges.cloudflare.com/turnstile/v0/api.js?render=explicit';
let scriptPromise: Promise<void> | null = null;

function loadScript(): Promise<void> {
  if (window.turnstile) return Promise.resolve();
  scriptPromise ??= new Promise<void>((resolve, reject) => {
    const el = document.createElement('script');
    el.src = SCRIPT_SRC;
    el.async = true;
    el.onload = () => resolve();
    el.onerror = () => {
      scriptPromise = null;
      reject(new Error('The security check could not load.'));
    };
    document.head.appendChild(el);
  });
  return scriptPromise;
}

export const TURNSTILE_SITE_KEY = import.meta.env.VITE_TURNSTILE_SITE_KEY;

export function Turnstile({ onToken, onProblem }: { onToken: (token: string | null) => void; onProblem: (message: string) => void }) {
  const ref = useRef<HTMLDivElement>(null);
  const callbacks = useRef({ onToken, onProblem });
  callbacks.current = { onToken, onProblem };

  useEffect(() => {
    if (!TURNSTILE_SITE_KEY || !ref.current) return;
    let widgetId: string | null = null;
    let cancelled = false;
    loadScript()
      .then(() => {
        if (cancelled || !ref.current || !window.turnstile) return;
        widgetId = window.turnstile.render(ref.current, {
          sitekey: TURNSTILE_SITE_KEY,
          callback: (token: string) => callbacks.current.onToken(token),
          'expired-callback': () => callbacks.current.onToken(null),
          'error-callback': () => {
            callbacks.current.onToken(null);
            callbacks.current.onProblem('The security check did not work. Refresh the page and try again.');
          },
        });
      })
      .catch((err: Error) => callbacks.current.onProblem(err.message));
    return () => {
      cancelled = true;
      if (widgetId && window.turnstile) window.turnstile.remove(widgetId);
    };
  }, []);

  return <div ref={ref} id="security-check" tabIndex={-1} />;
}
