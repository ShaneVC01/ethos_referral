import { registerSW } from 'virtual:pwa-register';
import { toast } from 'sonner';

/**
 * Service worker registration for staff. A visitor who opens the anonymous form (/referral-form) never gets one: the form has
 * nowhere to show the Update prompt, so a cached copy could stay out of date. registerType is 'prompt', so a new version
 * waits until the user chooses Update.
 */
let updateFn: ((reload?: boolean) => Promise<void>) | null = null;

export function registerAppServiceWorker(): void {
  if (!('serviceWorker' in navigator)) return;
  if (location.pathname.startsWith('/referral-form')) return;
  updateFn = registerSW({
    immediate: true,
    onNeedRefresh() {
      toast('A new version of Referrals is ready.', {
        duration: Infinity,
        action: { label: 'Update', onClick: () => void updateFn?.(true) },
      });
    },
    onOfflineReady() {
      toast('Referrals is ready to use offline for the app shell.', { duration: 5000 });
    },
  });
}

