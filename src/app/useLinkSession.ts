import { useEffect, useState } from 'react';
import { getSupabase } from '@/lib/supabase';

/**
 * The confirmation and password reset emails link back here with a one time code. The Supabase client exchanges
 * that code for a session as it starts (PKCE), and getSession waits for the exchange. So after this resolves,
 * 'yes' means the link worked and the person is signed in, and 'no' means it expired, was used already or was
 * opened in a different browser from the one that asked for it.
 */
export function useLinkSession(): 'checking' | 'yes' | 'no' {
  const [state, setState] = useState<'checking' | 'yes' | 'no'>('checking');
  useEffect(() => {
    let live = true;
    getSupabase()
      .auth.getSession()
      .then(({ data }) => live && setState(data.session ? 'yes' : 'no'))
      .catch(() => live && setState('no'));
    return () => {
      live = false;
    };
  }, []);
  return state;
}
