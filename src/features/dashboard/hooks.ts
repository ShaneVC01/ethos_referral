import { keepPreviousData, useQuery } from '@tanstack/react-query';
import { data } from '@/data';
import { useNow } from '@/data/hooks';

/**
 * One year of dashboard numbers, counted by the server over the full data set (data.dashboard.overview).
 * The clinic calendar day is part of the key so the numbers refresh when the day changes.
 */
export function useDashboardOverview(year: number | undefined) {
  const asOf = useNow().toISOString().slice(0, 10);
  return useQuery({
    queryKey: ['dashboard', 'overview', asOf, year ?? 'current'] as const,
    queryFn: () => data.dashboard.overview({ year }),
    placeholderData: keepPreviousData,
  });
}
