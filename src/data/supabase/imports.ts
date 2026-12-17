/**
 * Supabase adapter: the tracker import and referrer name matching.
 *
 * The browser reads the workbook (a Web Worker) and sends the parsed rows. The server checks every row again, decides
 * new, updated, unchanged, conflict or error, and writes the referrals. Nothing here decides any of that.
 * Big files go in small chunks so no request runs long, and every chunk is safe to send again:
 *   stage    150 rows per call, then a finish call that counts them
 *   commit   100 rows per call until the server says done (it carries on where it stopped if a call fails)
 *   rollback 200 referrals per call until done
 *   master   300 rows per call (practices, referrers, other sources and patient referrers, then history), every call an upsert,
 *            then a finish call
 * See supabase/migrations/0015_import.sql and 0016_referrer_master.sql for the rules.
 */
import { z } from 'zod';
import type { ImportRepository, MasterLoad, MasterLoadCounts, ReferrerRepository, StageImportRow } from '@/data/repository';
import { ImportBatchSchema, ImportRowSchema, LinkReferrersResultSchema } from '@/domain';
import { ReferrerMatcher } from '@/import/referrer-match';
import { rpc } from '@/lib/supabase';
import { parsePage, referrers, type RawPage } from './referrers';

const STAGE_CHUNK = 150;
const COMMIT_CHUNK = 100;
const ROLLBACK_CHUNK = 200;
const MASTER_CHUNK = 300;
/** A hard stop so a server that never says done cannot loop the browser forever (2,000 calls is 200,000 rows). */
const MAX_CALLS = 2000;

const ChunkSchema = z.object({ done: z.boolean(), remaining: z.number(), batch: ImportBatchSchema });
const MasterChunkSchema = z.object({ received: z.number(), added: z.number(), updated: z.number() });
const MasterFinishSchema = z.object({ referrers: z.number(), practices: z.number(), history: z.number() });

/** One more try after a short pause. Safe because the server treats a repeated chunk as already done. */
async function retry<T>(call: () => Promise<T>): Promise<T> {
  try {
    return await call();
  } catch {
    await new Promise((resolve) => setTimeout(resolve, 600));
    return call();
  }
}

/** The server works out the match key itself, so only what it needs is sent. */
function toWire(row: StageImportRow) {
  return {
    sheet: row.sheet,
    rowNumber: row.rowNumber,
    rowHash: row.rowHash,
    candidate: row.candidate,
    message: row.message,
    currentStep: row.currentStep,
    contacts: row.contacts,
    closedAt: row.closedAt,
  };
}

/** Calls a chunk function until it reports done. A failure after the first chunk says the import is part way. */
async function runChunks(fn: string, batchId: string, limit: number, partWay: string) {
  let started = false;
  for (let n = 0; n < MAX_CALLS; n++) {
    let res: z.infer<typeof ChunkSchema>;
    try {
      res = ChunkSchema.parse(await retry(() => rpc(fn, { p_batch: batchId, p_limit: limit })));
    } catch (error) {
      throw started ? new Error(partWay) : error;
    }
    started = true;
    if (res.done) return res.batch;
  }
  throw new Error(partWay);
}

/** Sends rows in chunks to one master_load function and adds up what the server reports. Each call is an upsert, so it is safe to repeat. */
async function loadMasterPart(
  fn: string,
  rows: Record<string, unknown>[],
  report: (done: number) => void,
): Promise<MasterLoadCounts> {
  const counts: MasterLoadCounts = { added: 0, updated: 0, skipped: 0 };
  report(0);
  for (let i = 0; i < rows.length; i += MASTER_CHUNK) {
    const chunk = rows.slice(i, i + MASTER_CHUNK);
    const res = MasterChunkSchema.parse(await retry(() => rpc(fn, { p_rows: chunk })));
    counts.added += res.added;
    counts.updated += res.updated;
    counts.skipped += chunk.length - res.added - res.updated;
    report(Math.min(i + chunk.length, rows.length));
  }
  return counts;
}

const PART_WAY = 'The Referrer Master load stopped part way. Load the same file again to finish it: every row is matched, so nothing is added twice.';

/** Wire shapes: the server matches practices by name and postcode, so a referrer carries those, not the browser's practice id. */
function masterWire(load: MasterLoad) {
  const practice = new Map(load.practices.map((p) => [p.id, p]));
  return {
    practices: load.practices.map((p) => ({ name: p.name, segment: p.segment, suburb: p.suburb, state: p.state, postcode: p.postcode, phone: p.phone, email: p.email, address: p.address })),
    referrers: load.referrers.map((r) => ({
      id: r.id,
      segment: r.segment,
      type: r.type,
      practiceName: r.practiceId ? practice.get(r.practiceId)?.name ?? null : null,
      practicePostcode: r.practiceId ? practice.get(r.practiceId)?.postcode ?? null : null,
      title: r.title,
      firstName: r.firstName,
      lastName: r.lastName,
      phone: r.phone,
      email: r.email,
      address: r.address,
      primaryClinicId: r.primaryClinicId,
      primaryOrthodontistId: r.primaryOrthodontistId,
      fyReferrals: r.fyReferrals,
      totalReferrals: r.totalReferrals,
      totalStarted: r.totalStarted,
      lastReferralAt: r.lastReferralAt,
      active: r.active,
    })),
    sources: load.sources.map((r) => ({
      edgeName: r.edgeName,
      kind: r.kind,
      firstName: r.firstName,
      lastName: r.lastName,
      segment: r.segment,
      fyReferrals: r.fyReferrals,
      totalReferrals: r.totalReferrals,
      totalStarted: r.totalStarted,
      lastReferralAt: r.lastReferralAt,
      primaryClinicId: r.primaryClinicId,
    })),
    // Professionals' history names the referrer by id. History for an other source or a patient referrer names it by Edge name.
    history: [
      ...load.history.map((h) => ({
        referrerId: h.referrerId,
        receivedOn: h.receivedOn,
        edgePatientRef: h.edgePatientRef,
        clinicId: h.clinicId,
        orthodontistId: h.orthodontistId,
        booked: h.booked,
        notes: h.notes,
      })),
      ...load.sourceHistory.map((h) => ({
        referrerEdgeName: h.edgeName,
        receivedOn: h.receivedOn,
        edgePatientRef: h.edgePatientRef,
        clinicId: h.clinicId,
        orthodontistId: h.orthodontistId,
        booked: h.booked,
        notes: h.notes,
      })),
    ],
  };
}

export const imports: ImportRepository = {
  stage: async (fileName, rows) => {
    const begun = ImportBatchSchema.parse(await rpc('import_stage_begin', { p_file_name: fileName }));
    for (let i = 0; i < rows.length; i += STAGE_CHUNK) {
      const chunk = rows.slice(i, i + STAGE_CHUNK).map(toWire);
      await retry(() => rpc('import_stage_rows', { p_batch: begun.id, p_rows: chunk }));
    }
    return ImportBatchSchema.parse(await rpc('import_stage_finish', { p_batch: begun.id }));
  },

  listBatches: async () => z.array(ImportBatchSchema).parse(await rpc('import_batches_list')),

  listRows: async (query) =>
    parsePage(
      ImportRowSchema,
      await rpc<RawPage>('import_rows_page', {
        p_query: {
          batchId: query.batchId,
          result: query.result,
          search: query.search,
          needsReview: query.needsReview,
          sort: query.orderBy?.field,
          desc: query.orderBy?.desc,
          offset: query.offset,
          limit: query.limit,
        },
      }),
    ),

  commit: (batchId) =>
    runChunks('import_commit_chunk', batchId, COMMIT_CHUNK, 'The import stopped part way. Press Commit again to finish it, or roll it back from Import history.'),

  rollback: (batchId) =>
    runChunks('import_rollback_chunk', batchId, ROLLBACK_CHUNK, 'The roll back stopped part way. Press Roll back again to finish it.'),

  commitMaster: async (load, onProgress) => {
    const wire = masterWire(load);
    let started = false; // true once the server has taken a first chunk, so a later failure means the load is part way
    const part = (name: 'practices' | 'referrers' | 'sources' | 'history') => (done: number) => {
      if (done > 0) started = true;
      onProgress?.({ part: name, done, total: wire[name].length });
    };
    try {
      const practices = await loadMasterPart('master_load_practices', wire.practices, part('practices'));
      const referrers = await loadMasterPart('master_load_referrers', wire.referrers, part('referrers'));
      const sources = await loadMasterPart('master_load_sources', wire.sources, part('sources'));
      const history = await loadMasterPart('master_load_history', wire.history, part('history'));
      const held = MasterFinishSchema.parse(await rpc('master_load_finish'));
      return { practices, referrers, sources, history, held };
    } catch (error) {
      throw started ? new Error(PART_WAY) : error;
    }
  },

  linkReferrers: async () => LinkReferrersResultSchema.parse(await rpc('referrals_link_referrers')),
};

/**
 * Links free text referrer names to the Referrer Master. The whole master is read in pages of 1,000 and matched with the
 * the tracker matcher, but only an exact first and last name match is accepted: a probable match could attach a
 * patient to the wrong referrer, and a name left as text can be linked later while a wrong link is easy to miss.
 */
export const matchNames: ReferrerRepository['matchNames'] = async (names) => {
  const entries: { id: string; firstName: string; lastName: string; practice: null }[] = [];
  for (let offset = 0; offset < 100_000; offset += 1000) {
    const page = await referrers.list({ orderBy: { field: 'name', desc: false }, offset, limit: 1000 });
    entries.push(...page.items.map((r) => ({ id: r.id, firstName: r.firstName, lastName: r.lastName, practice: null })));
    if (page.items.length === 0 || offset + page.items.length >= page.total) break;
  }
  const matcher = new ReferrerMatcher(entries);
  const out: Record<string, string> = {};
  for (const raw of names) {
    const match = matcher.match(raw);
    if (match?.confidence === 'exact') out[raw] = match.id;
  }
  return out;
};
