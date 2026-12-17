/**
 * Supabase adapter: the dashboard. One call, api.dashboard_overview (migration 0056), which counts everything on the server
 * and returns aggregates only. Nothing is calculated here: the response is parsed so a wrong shape fails loudly.
 */
import type { DashboardRepository } from '@/data/repository';
import { DashboardOverviewSchema } from '@/domain';
import { rpc } from '@/lib/supabase';

export const dashboard: DashboardRepository = {
  overview: async (query) => DashboardOverviewSchema.parse(await rpc('dashboard_overview', { p_query: { year: query.year } })),
};
