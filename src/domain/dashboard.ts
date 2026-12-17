import { z } from 'zod';

/**
 * What api.dashboard_overview returns (migration 0056): one year of referrals as aggregates. The server counts everything;
 * the page only formats. A month's booked percentage is booked divided by received, worked out here (null when nothing arrived).
 */

const count = z.number();
const split = z.object({ key: z.string().nullable().optional(), label: z.string(), received: count, booked: count });

export const DashboardOverviewSchema = z.object({
  year: z.number().int(),
  previousYear: z.number().int(),
  /** Years that can be chosen, newest first. */
  years: z.array(z.number().int()),
  /** Twelve rows, January first. The previous fields are the same month a year earlier. */
  months: z.array(
    z.object({
      month: z.number().int().min(1).max(12),
      received: count,
      booked: count,
      previousReceived: count,
      previousBooked: count,
    }),
  ),
  /** The selected year's referrals by received month and current status. Months with none are left out. */
  statusByMonth: z.array(z.object({ month: z.number().int().min(1).max(12), status: z.string(), count })),
  byClinic: z.array(split),
  byOrtho: z.array(split),
  /** The 15 professional referrers with the most referrals in the year. Patient referrers are never named. */
  topReferrers: z.array(split),
});
export type DashboardOverview = z.infer<typeof DashboardOverviewSchema>;
