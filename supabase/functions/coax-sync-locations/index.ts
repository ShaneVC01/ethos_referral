/**
 * coax-sync-locations (internal)
 *
 * Daily, read only towards Coax: GET /api/v2/business/locations, stored in coax_locations. Each location gets a suggested clinic
 * (shared/coax.ts), but nothing is confirmed here: a person confirms the clinic in Settings, Lookups, Coax locations. A location
 * Coax stops listing becomes inactive. Called by pg_cron through pg_net with the service role bearer.
 */
import { isServiceCaller, json, serviceClient } from '../_shared/client.ts';
import { type ClinicForMatch, coaxCall, suggestClinic } from '../_shared/coax.ts';

const str = (v: unknown): string | null => (typeof v === 'string' && v.trim() !== '' ? v.trim() : null);

Deno.serve(async (req) => {
  if (req.method !== 'POST') return json({ error: 'Method not allowed.' }, 405);
  if (!isServiceCaller(req)) return json({ error: 'Not allowed.' }, 401);

  let res;
  try {
    res = await coaxCall('GET', '/api/v2/business/locations');
  } catch (err) {
    console.error('coax locations unreachable', err instanceof Error ? err.name : 'error');
    return json({ error: 'Coax could not be reached.' }, 502);
  }
  const items = res.status === 200 ? (res.body as { body?: unknown } | null)?.body : undefined;
  if (!Array.isArray(items)) return json({ error: `Coax returned ${res.status} with no location list.` }, 502);

  const client = serviceClient();
  const { data: clinics, error: clinicError } = await client.rpc('coax_clinics_for_match');
  if (clinicError) {
    console.error('coax_clinics_for_match failed', clinicError.message);
    return json({ error: 'Clinics could not be read.' }, 500);
  }
  const list = (clinics ?? []) as ClinicForMatch[];

  const rows = items
    .map((raw) => {
      const l = (raw ?? {}) as Record<string, unknown>;
      const id = str(l.id);
      const suggested = suggestClinic({ name: str(l.name) ?? '', address: str(l.address), number: str(l.number) }, list);
      return { id, name: str(l.name), address: str(l.address), phone: str(l.number), raw: l, suggestedClinicId: suggested };
    })
    .filter((r) => r.id !== null);

  const { data: count, error } = await client.rpc('coax_locations_upsert', { p_locations: rows });
  if (error) {
    console.error('coax_locations_upsert failed', error.message);
    return json({ error: 'Locations could not be saved.' }, 500);
  }
  return json({ locations: count, suggested: rows.filter((r) => r.suggestedClinicId !== null).length });
});
