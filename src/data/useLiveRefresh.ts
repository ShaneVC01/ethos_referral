import { useEffect } from 'react';
import { useQueryClient } from '@tanstack/react-query';
import { getSupabase } from '@/lib/supabase';

/** The tables whose changes mean the queue, the lists or the Inbox may be out of date. */
const WATCHED = ['referrals', 'contact_attempts', 'sms_messages'] as const;
/** A burst of changes (a batch action, an import) reloads once, this long after the last change. */
const QUIET_MS = 1500;

/**
 * Live refresh. Listens to Supabase Realtime for changes to referrals, contacts and texts and reloads the queue, the
 * referral lists, the counts and the Inbox. The row in the notice is ignored: the reload goes through the api functions,
 * so every permission rule still applies. Realtime only delivers rows the signed in person may read.
 * If the connection drops and comes back, it reloads too, because changes during the gap were missed. The 30 second
 * refresh on the live lists stays as a backstop. Mount it once, inside the signed in app.
 */
export function useLiveRefresh(enabled: boolean): void {
  const qc = useQueryClient();
  useEffect(() => {
    if (!enabled) return;
    const supabase = getSupabase();
    let timer: ReturnType<typeof setTimeout> | undefined;
    const refresh = () => {
      clearTimeout(timer);
      timer = setTimeout(() => {
        void qc.invalidateQueries({ queryKey: ['referrals'] });
        void qc.invalidateQueries({ queryKey: ['sms'] });
        void qc.invalidateQueries({ queryKey: ['contacts'] });
      }, QUIET_MS);
    };
    let channel = supabase.channel('live-referrals');
    for (const table of WATCHED) channel = channel.on('postgres_changes', { event: '*', schema: 'public', table }, refresh);
    let connectedBefore = false;
    channel.subscribe((status) => {
      if (status !== 'SUBSCRIBED') return;
      if (connectedBefore) refresh();
      connectedBefore = true;
    });
    return () => {
      clearTimeout(timer);
      void supabase.removeChannel(channel);
    };
  }, [enabled, qc]);
}
