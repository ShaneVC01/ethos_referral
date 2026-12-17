/**
 * Supabase adapter: referrers, practices, Edge history and referrer notices.
 * Each method is one call to a function in the `api` schema (supabase/migrations/0007). The database checks the
 * permission, filters, sorts and pages, and returns finished rows, so nothing here filters or counts.
 * Results are parsed with these schemas, so a shape that drifts fails loudly here.
 *
 *  actorId arguments stay in the repository interface. Supabase ignores them: the actor is
 * always the signed in user's own token.
 *
 * `referrals` lives in ./referrals.ts and `matchNames` in ./imports.ts.
 */
import { z } from 'zod';
import type { NoticeRow, Page, ReferrerRepository, ReferrerRow } from '@/data/repository';
import { PracticeSchema, ReferrerHistorySchema, ReferrerNotificationSchema, ReferrerSchema } from '@/domain';
import { rpc } from '@/lib/supabase';

export type RawPage = { items: unknown[]; total: number; offset?: number; limit?: number };

export function parsePage<T>(schema: z.ZodType<T, z.ZodTypeDef, unknown>, res: RawPage): Page<T> {
  return { items: res.items.map((i) => schema.parse(i)), total: res.total, offset: res.offset, limit: res.limit };
}

const ReferrerRowSchema = ReferrerSchema.extend({
  practiceName: z.string().nullable(),
  suburb: z.string().nullable(),
  conversionRate: z.number().nullable(),
});

const NoticeRowSchema = ReferrerNotificationSchema.extend({
  referrerName: z.string().nullable(),
  referrerEmail: z.string().nullable(),
  practiceName: z.string().nullable(),
  patientName: z.string().nullable(),
  referenceNumber: z.string().nullable(),
  createdByName: z.string().nullable(),
});

const FyCountSchema = z.object({ referrals: z.number(), booked: z.number() });
const HistoryStatsSchema = z.object({ fy25: FyCountSchema, fy26: FyCountSchema });

const ReferrerListSchema = z.array(ReferrerSchema);
const PracticeListSchema = z.array(PracticeSchema);
const NoticeListSchema = z.array(ReferrerNotificationSchema);
const StringListSchema = z.array(z.string());

export const referrers: Omit<ReferrerRepository, 'referrals' | 'matchNames'> = {
  search: async (q, limit) => ReferrerListSchema.parse(await rpc('referrers_search', { p_q: q, p_limit: limit })),

  list: async (query) =>
    parsePage<ReferrerRow>(
      ReferrerRowSchema,
      await rpc<RawPage>('referrers_list', {
        p_query: {
          search: query.search,
          segment: query.segment,
          professionalType: query.professionalType,
          clinicId: query.clinicId,
          activeOnly: query.activeOnly,
          sort: query.orderBy?.field,
          desc: query.orderBy?.desc,
          offset: query.offset,
          limit: query.limit,
        },
      }),
    ),

  get: async (id) => {
    const res = await rpc<unknown>('referrer_get', { p_id: id });
    return res ? ReferrerSchema.parse(res) : null;
  },


  historyPage: async (referrerId, query) =>
    parsePage(
      ReferrerHistorySchema,
      await rpc<RawPage>('referrer_history_page', {
        p_referrer: referrerId,
        p_query: { sort: query.orderBy?.field, desc: query.orderBy?.desc, offset: query.offset, limit: query.limit },
      }),
    ),

  historyStats: async (referrerId) => HistoryStatsSchema.parse(await rpc('referrer_history_stats', { p_referrer: referrerId })),

  noticesPage: async (query) =>
    parsePage<NoticeRow>(
      NoticeRowSchema,
      await rpc<RawPage>('notices_page', {
        p_query: {
          referrerId: query.referrerId,
          referralId: query.referralId,
          status: query.status,
          kind: query.kind,
          search: query.search,
          sort: query.orderBy?.field,
          desc: query.orderBy?.desc,
          offset: query.offset,
          limit: query.limit,
        },
      }),
    ),

  types: async () => StringListSchema.parse(await rpc('referrer_types')),

  existingIds: async (ids) => StringListSchema.parse(await rpc('referrer_existing_ids', { p_ids: ids })),

  listNotifications: async (query) => NoticeListSchema.parse(await rpc('notices_list', { p_query: query })),

  createNotification: async (input) => ReferrerNotificationSchema.parse(await rpc('notice_create', { p_input: input })),

  updateNotification: async (id, status, _actorId, email) =>
    ReferrerNotificationSchema.parse(await rpc('notice_update', { p_id: id, p_status: status, p_email: email ?? null })),

  create: async (input) => ReferrerSchema.parse(await rpc('referrer_create', { p_input: input })),

  update: async (id, patch) => ReferrerSchema.parse(await rpc('referrer_update', { p_id: id, p_patch: patch })),

  createPractice: async (input) => PracticeSchema.parse(await rpc('practice_create', { p_input: input })),

  updatePractice: async (id, patch) => PracticeSchema.parse(await rpc('practice_update', { p_id: id, p_patch: patch })),

  searchPractices: async (q, limit) => PracticeListSchema.parse(await rpc('practices_search', { p_q: q, p_limit: limit })),

  practice: async (practiceId) => {
    const res = await rpc<unknown>('practice_get', { p_id: practiceId });
    return res ? PracticeSchema.parse(res) : null;
  },

};
