/**
 * The clinics and orthodontists the form offers, read from the database through the same Edge Function the form posts to
 * (a GET). Only active clinics and orthodontists who have started are returned. The request is never cached, so switching a
 * branch or orthodontist on or off in Settings shows on the next page load.
 */
import { useEffect, useState } from 'react';
import { submitUrl } from './submitPublicReferral';

export interface Choice {
  id: string;
  name: string;
}
export interface Choices {
  clinics: Choice[];
  orthodontists: Choice[];
}

const EMPTY: Choices = { clinics: [], orthodontists: [] };

export function useChoices(): Choices {
  const [choices, setChoices] = useState<Choices>(EMPTY);
  useEffect(() => {
    const url = submitUrl();
    if (!url) return;
    const controller = new AbortController();
    fetch(url, { signal: controller.signal, cache: 'no-store' })
      .then((res) => (res.ok ? (res.json() as Promise<Choices>) : EMPTY))
      .then((data) => setChoices({ clinics: data.clinics ?? [], orthodontists: data.orthodontists ?? [] }))
      .catch(() => undefined);
    return () => controller.abort();
  }, []);
  return choices;
}
