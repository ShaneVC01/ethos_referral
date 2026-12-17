import { useMemo, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import type { ColumnDef } from '@tanstack/react-table';
import { REFERRAL_SOURCES, SOURCE_META, formatMonth, monthOfRange, monthRange, type ReferralSource } from '@/domain';
import { Button } from '@/components/ui/button';
import { Combobox, type ComboboxOption } from '@/components/ui/combobox';
import { DataTable, sortOptions } from '@/components/ui/data-table';
import { DatePicker } from '@/components/ui/date-picker';
import { Field, Input, Select } from '@/components/ui/forms';
import { ICONS } from '@/components/ui/icons';
import { MobileListControls, type ActiveFilterChip, type FilterGroup } from '@/components/ui/list-controls';
import { MonthPicker } from '@/components/ui/month-picker';
import { Popover } from '@/components/ui/overlays';
import { EmptyState } from '@/components/ui/surfaces';
import { PageHeader } from '@/components/ui/page-header';
import { StatusBadge } from '@/components/ui/badges';
import { useNow, useReferrals, useReferrerSearch } from '@/data/hooks';
import type { ReferralRow, ReferralSortField } from '@/data/repository';
import { useDebouncedValue, useServerList } from '@/data/use-server-list';
import { PatientCell } from './parts';
import { useNames } from './queue-hooks';
import { clinicDay, shortDate } from './queue-model';

// Every data column declares its server sortField (DESIGN.md 10.3). Status is shared by every row, but it still sorts.
const COLUMNS: ColumnDef<ReferralRow, unknown>[] = [
  {
    id: 'patient',
    header: 'Patient',
    size: 280,
    meta: { sortField: 'patient' satisfies ReferralSortField },
    cell: ({ row }) => <PatientCell r={row.original} />,
  },
  {
    id: 'ref',
    header: 'Reference',
    size: 150,
    meta: { sortField: 'reference' satisfies ReferralSortField },
    cell: ({ row }) => <span className="tabular">{row.original.referenceNumber}</span>,
  },
  {
    id: 'clinic',
    header: 'Clinic',
    size: 160,
    meta: { sortField: 'clinic' satisfies ReferralSortField },
    cell: ({ row }) => row.original.clinicName ?? '-',
  },
  {
    id: 'referrer',
    header: 'Referrer',
    size: 200,
    meta: { sortField: 'referrer' satisfies ReferralSortField },
    cell: ({ row }) => row.original.referrerName ?? 'Not set',
  },
  {
    id: 'closed',
    header: 'Closed',
    size: 120,
    meta: { sortField: 'closedAt' satisfies ReferralSortField },
    cell: ({ row }) => (row.original.closedAt ? <span className="tabular">{shortDate(row.original.closedAt)}</span> : '-'),
  },
  {
    id: 'status',
    header: 'Status',
    size: 150,
    meta: { sortField: 'status' satisfies ReferralSortField },
    cell: () => <StatusBadge status="do_not_contact" />,
  },
];

interface Filters {
  search: string;
  clinicId: string;
  orthodontistId: string;
  source: '' | ReferralSource;
  referrerId: string | null;
  referrerLabel: string;
  closedFrom: string | null;
  closedTo: string | null;
}

const EMPTY_FILTERS: Filters = { search: '', clinicId: '', orthodontistId: '', source: '', referrerId: null, referrerLabel: '', closedFrom: null, closedTo: null };

/**
 * Do not contact. Every referral marked do not contact, with the date it was closed. Read only here: the reason and
 * any change are recorded on the referral timeline. Nothing on this list is ever texted or called.
 * Filters use the same controls and layout as the Referrals page. The month and dates are the day it was closed.
 * Every filter, sort and page is a server query.
 */
export function DoNotContactPage() {
  const navigate = useNavigate();
  const now = useNow();
  const names = useNames();
  const [filters, setFilters] = useState<Filters>(EMPTY_FILTERS);
  const [referrerQuery, setReferrerQuery] = useState('');
  const [moreOpen, setMoreOpen] = useState(false);
  const debouncedSearch = useDebouncedValue(filters.search.trim());
  const today = clinicDay(now);

  // Newest closure first by default. The server sorts, pages and counts.
  const list = useServerList<ReferralSortField, ReferralRow>({
    columns: COLUMNS,
    initialSorting: [{ id: 'closed', desc: true }],
    resetOn: [debouncedSearch, filters.clinicId, filters.orthodontistId, filters.source, filters.referrerId, filters.closedFrom, filters.closedTo],
  });
  const query = useReferrals({
    statuses: ['do_not_contact'],
    search: debouncedSearch || undefined,
    clinicId: filters.clinicId || undefined,
    orthodontistId: filters.orthodontistId || undefined,
    source: filters.source || undefined,
    referrerId: filters.referrerId ?? undefined,
    closedFrom: filters.closedFrom ?? undefined,
    closedTo: filters.closedTo ?? undefined,
    orderBy: list.orderBy,
    offset: list.offset,
    limit: list.limit,
  });
  const rows = query.data?.items ?? [];
  const total = query.data?.total ?? 0;
  const referrerOptions: ComboboxOption<string>[] = (useReferrerSearch(referrerQuery).data ?? []).map((r) => ({
    value: r.id,
    label: `${r.firstName} ${r.lastName}`.trim(),
    description: r.id,
  }));

  // The month filter and the date range share closedFrom and closedTo: a range that is exactly one month is the month.
  const month = monthOfRange(filters.closedFrom, filters.closedTo);
  const customRange = !month && !!(filters.closedFrom || filters.closedTo);
  const filtered = !!(debouncedSearch || filters.clinicId || filters.orthodontistId || filters.source || filters.referrerId || filters.closedFrom || filters.closedTo);

  const set = (patch: Partial<Filters>) => setFilters((f) => ({ ...f, ...patch }));

  const monthSelect = (
    <MonthPicker
      label="Closed month"
      value={month}
      max={today.slice(0, 7)}
      onChange={(m) => set({ closedFrom: m ? monthRange(m).from : null, closedTo: m ? monthRange(m).to : null })}
    />
  );
  const clinicSelect = (
    <Select aria-label="Clinic" className="h-11 md:h-9" value={filters.clinicId} onChange={(e) => set({ clinicId: e.target.value })}>
      <option value="">All clinics</option>
      {names.clinicList.map((c) => (
        <option key={c.id} value={c.id}>
          {c.active ? c.name : `${c.name} (inactive)`}
        </option>
      ))}
    </Select>
  );
  const orthoSelect = (
    <Select aria-label="Orthodontist" className="h-11 md:h-9" value={filters.orthodontistId} onChange={(e) => set({ orthodontistId: e.target.value })}>
      <option value="">All orthodontists</option>
      {names.orthoList.map((o) => (
        <option key={o.id} value={o.id}>
          {o.active ? o.fullName : `${o.fullName} (inactive)`}
        </option>
      ))}
    </Select>
  );
  const sourceSelect = (
    <Select aria-label="Source" className="h-11 md:h-9" value={filters.source} onChange={(e) => set({ source: e.target.value as '' | ReferralSource })}>
      <option value="">All sources</option>
      {REFERRAL_SOURCES.map((s) => (
        <option key={s} value={s}>
          {SOURCE_META[s].label}
        </option>
      ))}
    </Select>
  );
  const referrerCombo = (
    <Combobox<string>
      label="Referrer"
      value={filters.referrerId}
      selectedLabel={filters.referrerLabel}
      placeholder="Type two letters"
      options={referrerOptions}
      loading={false}
      onInputChange={setReferrerQuery}
      onChange={(value, option) => {
        set({ referrerId: value, referrerLabel: option?.label ?? '' });
        if (!value) setReferrerQuery('');
      }}
    />
  );
  const dateFilters = (
    <div className="grid grid-cols-2 gap-3">
      <DatePicker id="dnc-from" label="Closed from" value={filters.closedFrom} max={filters.closedTo ?? today} onChange={(v) => set({ closedFrom: v })} />
      <DatePicker id="dnc-to" label="Closed to" value={filters.closedTo} min={filters.closedFrom ?? undefined} max={today} onChange={(v) => set({ closedTo: v })} />
    </div>
  );

  const chips: Array<{ key: string; label: string; clear: () => void }> = [];
  if (filters.search.trim()) chips.push({ key: 'search', label: `Search: ${filters.search.trim()}`, clear: () => set({ search: '' }) });
  if (month) chips.push({ key: 'month', label: `Closed: ${formatMonth(month)}`, clear: () => set({ closedFrom: null, closedTo: null }) });
  if (customRange) chips.push({ key: 'dates', label: `Closed: ${filters.closedFrom ?? 'start'} to ${filters.closedTo ?? 'today'}`, clear: () => set({ closedFrom: null, closedTo: null }) });
  if (filters.clinicId) chips.push({ key: 'clinic', label: `Clinic: ${names.clinic(filters.clinicId)}`, clear: () => set({ clinicId: '' }) });
  if (filters.orthodontistId) chips.push({ key: 'ortho', label: `Orthodontist: ${names.ortho(filters.orthodontistId)}`, clear: () => set({ orthodontistId: '' }) });
  if (filters.source) chips.push({ key: 'source', label: `Source: ${SOURCE_META[filters.source].label}`, clear: () => set({ source: '' }) });
  if (filters.referrerId) chips.push({ key: 'referrer', label: `Referrer: ${filters.referrerLabel || filters.referrerId}`, clear: () => set({ referrerId: null, referrerLabel: '' }) });

  const moreCount = [filters.orthodontistId, filters.source, filters.referrerId, customRange ? filters.closedFrom : null, customRange ? filters.closedTo : null].filter(Boolean).length;
  const filterGroups: FilterGroup[] = [
    { id: 'month', label: 'Closed month', activeCount: month ? 1 : 0, content: monthSelect },
    { id: 'clinic', label: 'Clinic', activeCount: filters.clinicId ? 1 : 0, content: clinicSelect },
    { id: 'ortho', label: 'Orthodontist', activeCount: filters.orthodontistId ? 1 : 0, content: orthoSelect },
    { id: 'source', label: 'Source', activeCount: filters.source ? 1 : 0, content: sourceSelect },
    { id: 'referrer', label: 'Referrer', activeCount: filters.referrerId ? 1 : 0, content: referrerCombo },
    { id: 'closed', label: 'Closed date', activeCount: customRange ? 1 : 0, content: dateFilters },
  ];
  const mobileChips: ActiveFilterChip[] = chips.filter((c) => c.key !== 'search').map((c) => ({ id: c.key, label: c.label, onRemove: c.clear }));
  const noun = total === 1 ? 'patient' : 'patients';
  const sortOpts = useMemo(() => sortOptions(COLUMNS), []);

  return (
    <div className="flex min-h-0 min-w-0 flex-1 flex-col gap-5">
      <PageHeader
        title="Do not contact"
        description={`${total.toLocaleString('en-AU')} ${noun} ${filtered ? 'match these filters' : 'marked do not contact'}. No texts or calls go to them.`}
      />

      <div className="flex flex-col gap-3 rounded-panel border border-line bg-surface p-3 shadow-card">
        <div className="flex flex-wrap items-end gap-3">
          <Field label="Search" className="w-full md:w-auto">
            <div className="relative">
              <ICONS.search size={16} strokeWidth={1.5} aria-hidden="true" className="pointer-events-none absolute left-3 top-1/2 -translate-y-1/2 text-ink-subtle" />
              <Input
                type="search"
                placeholder="Name, reference, phone or referrer"
                className="h-11 w-full pl-9 md:h-9 md:w-72"
                value={filters.search}
                onChange={(e) => set({ search: e.target.value })}
              />
            </div>
          </Field>
          <div className="hidden md:block">
            <Field label="Closed month">{monthSelect}</Field>
          </div>
          <div className="hidden md:block">
            <Field label="Clinic">{clinicSelect}</Field>
          </div>
          <div className="hidden md:block">
            <Popover
              open={moreOpen}
              onOpenChange={setMoreOpen}
              align="end"
              className="w-[22rem] p-4"
              trigger={
                <Button variant="secondary" icon="settings" className="md:h-9" aria-expanded={moreOpen}>
                  More filters{moreCount > 0 ? ` (${moreCount})` : ''}
                </Button>
              }
            >
              <div className="flex flex-col gap-4">
                <Field label="Orthodontist">{orthoSelect}</Field>
                <Field label="Source">{sourceSelect}</Field>
                {referrerCombo}
                {dateFilters}
              </div>
            </Popover>
          </div>
        </div>

        {chips.length > 0 ? (
          <div className="hidden flex-wrap items-center gap-2 border-t border-line-subtle pt-3 md:flex" aria-label="Active filters">
            {chips.map((chip) => (
              <button
                key={chip.key}
                type="button"
                onClick={chip.clear}
                aria-label={`Remove filter ${chip.label}`}
                className="inline-flex h-8 items-center gap-1.5 rounded-pill border border-accent bg-accent-subtle px-3 text-sm text-ink hover:bg-surface"
              >
                {chip.label}
                <ICONS.close size={16} strokeWidth={1.5} aria-hidden="true" />
              </button>
            ))}
            <Button variant="ghost" size="sm" onClick={() => setFilters(EMPTY_FILTERS)}>
              Clear all
            </Button>
          </div>
        ) : null}
      </div>

      {/* Phone: search stays above; every other filter is in the Filter sheet, sorting in the Sort sheet. */}
      <MobileListControls
        itemNoun={noun}
        resultCount={total}
        groups={filterGroups}
        activeChips={mobileChips}
        onClearFilters={() => setFilters(EMPTY_FILTERS)}
        sortOptions={sortOpts}
        sorting={list.sorting}
        onSortingChange={list.setSorting}
      />

      <div className="flex min-h-0 flex-1 flex-col overflow-hidden rounded-panel border border-line bg-surface shadow-card">
        <DataTable
          caption="Do not contact"
          data={rows}
          columns={COLUMNS}
          getRowId={(r) => r.id}
          loading={query.isPending}
          sorting={list.sorting}
          onSortingChange={list.setSorting}
          pagination={list.pagination(total)}
          itemNoun="patients"
          onRowActivate={(r) => navigate(`/referrals/${r.id}`)}
          renderCard={(r) => (
            <div className="flex min-w-0 flex-col gap-2 p-4">
              <PatientCell r={r} />
              <StatusBadge status="do_not_contact" />
            </div>
          )}
          emptyState={
            query.isError ? (
              <EmptyState icon="alert" title="The list could not be loaded" description="Check the connection, then try again." action={<Button variant="secondary" onClick={() => void query.refetch()}>Try again</Button>} />
            ) : filtered ? (
              <EmptyState icon="ban" title="No one matches these filters" description="Clear a filter to see more." action={<Button variant="secondary" onClick={() => setFilters(EMPTY_FILTERS)}>Clear all</Button>} />
            ) : (
              <EmptyState icon="ban" title="Nobody on the list" description="Patients marked do not contact appear here. Mark one from the work queue or a referral." />
            )
          }
          className="min-h-0"
        />
      </div>
    </div>
  );
}
