import { useMemo, useRef, useState, useEffect } from 'react';
import { useNavigate, useParams } from 'react-router-dom';
import type { ColumnDef } from '@tanstack/react-table';
import { SOURCE_META, canDo, STATUS_META, REFERRAL_SOURCES, REFERRAL_STATUSES, formatMonth, isOpenStatus, monthOfRange, monthRange, nextAction, type ReferralSource, type ReferralStatus } from '@/domain';
import { Button } from '@/components/ui/button';
import { Checkbox, Field, Input } from '@/components/ui/forms';
import { MonthPicker } from '@/components/ui/month-picker';
import { DataTable, sortOptions } from '@/components/ui/data-table';
import { MobileListControls, type ActiveFilterChip, type FilterGroup } from '@/components/ui/list-controls';
import { EmptyState } from '@/components/ui/surfaces';
import { PageHeader } from '@/components/ui/page-header';
import { ViewCards, type ViewCardItem } from '@/components/ui/view-cards';
import { StatusBadge, statusRowClass } from '@/components/ui/badges';
import { notifyError, notifySuccess } from '@/components/ui/toast';
import { ICONS } from '@/components/ui/icons';
import { useLookups, useNow, useReferrals, useSettings } from '@/data/hooks';
import { useDebouncedValue, useServerList } from '@/data/use-server-list';
import { BATCH_MAX_ROWS, type BatchResult, type BatchSelection, type ReferralRow, type ReferralSortField } from '@/data/repository';
import { BatchBar, PageSelectCheckbox, RowSelectCheckbox, SelectionProvider, useRowSelection } from '@/components/ui/batch-selection';
import { BatchDialog, SkippedDialog, notifyBatchResult, type BatchDialogKind } from './BatchDialog';
import { SendMessagesDialog } from './SendMessagesDialog';
import { BatchMoreMenu } from './BatchMenu';
import { useNames, useSessionUser, isTyping, useReferralSummary, exportReferralsCsv } from './queue-hooks';
import { NO_PHONE_REASON, AGE_OPTIONS, canText, clinicDay, receivedDate, sourceLabel } from './queue-model';
import { NextActionText, NextCell, OwnerBadge, PatientCell, ReferrerLink, StatusCell } from './parts';
import { ReferralDrawer } from './ReferralDrawer';
import { Link } from 'react-router-dom';
import { MultiSelect } from '@/components/ui/multi-select';
import { PillFilter } from '@/components/ui/pill-filter';
import { OwnerPills, pillClass } from './OwnerPills';

export interface Filters {
  search: string;
  /** Each list is the ticked values. Empty means all, with no filter applied. */
  statuses: ReferralStatus[];
  clinicIds: string[];
  orthodontistIds: string[];
  sources: ReferralSource[];
  ageGroups: Array<'A' | 'Y' | 'C' | 'none'>;
  /** A staff id, or null for everyone. */
  ownerId: string | null;
  receivedFrom: string | null;
  receivedTo: string | null;
  /** Only referrals flagged urgent. */
  urgentOnly: boolean;
  /** The selected summary card (DESIGN.md 10.2). */
  view: RefView;
}

export const EMPTY_FILTERS: Filters = {
  search: '',
  statuses: [],
  clinicIds: [],
  orthodontistIds: [],
  sources: [],
  ageGroups: [],
  ownerId: null,
  receivedFrom: null,
  receivedTo: null,
  urgentOnly: false,
  view: 'all',
};

/** Default order: most recently received first. */
const DEFAULT_SORT = [{ id: 'received', desc: true }];

/**
 * Column ids and the server sort field for each sortable column. Every page is sorted on the server, so a
 * column can only sort when it declares a sortField. The table columns below declare the same fields.
 */
const SORT_FIELDS: ColumnDef<ReferralRow, unknown>[] = [
  { id: 'received', header: 'Received', meta: { sortField: 'receivedAt' } },
  { id: 'patient', header: 'Patient', meta: { sortField: 'patient' } },
  { id: 'age', header: 'Age', meta: { sortField: 'ageGroup' } },
  { id: 'clinic', header: 'Clinic', meta: { sortField: 'clinic' } },
  { id: 'ortho', header: 'Orthodontist', meta: { sortField: 'orthodontist' } },
  { id: 'referrer', header: 'Referrer', meta: { sortField: 'referrer' } },
  { id: 'source', header: 'Source', meta: { sortField: 'source' } },
  { id: 'next', header: 'Action', meta: { sortField: 'nextActionAt' } },
  { id: 'status', header: 'Status', meta: { sortField: 'status' } },
  { id: 'assigned', header: 'Owner', meta: { sortField: 'assignedTo' } },
];

const EMPTY_SUMMARY = { total: 0, active: 0, booked: 0, toCall: 0, overdue: 0, dnc: 0, statuses: {} as Record<string, number>, owners: {} as Record<string, number> };

type RefView = 'all' | 'active' | 'overdue' | 'to_call_us' | 'booked' | 'do_not_contact';
const VIEW_LABELS: Record<RefView, string> = {
  all: 'All',
  active: 'Active',
  overdue: 'Overdue',
  to_call_us: 'To call us',
  booked: 'Booked',
  do_not_contact: 'Do not contact',
};
const OPEN_STATUSES = REFERRAL_STATUSES.filter((s) => isOpenStatus(s));
/** Status filter meaning "nothing matches" (the card and the Status select disagree). */
const NO_STATUS = ['__none__' as ReferralStatus];

/** Adds the selected card to the filter bar's query. The summary counts use the query WITHOUT this. */
function withView<Q extends { statuses?: ReferralStatus[]; dueBefore?: string }>(q: Q, view: RefView, nowIso: string): Q {
  if (view === 'all') return q;
  if (view === 'overdue') return { ...q, dueBefore: nowIso };
  const wanted: ReferralStatus[] = view === 'active' ? OPEN_STATUSES : [view];
  const statuses = q.statuses ? q.statuses.filter((s) => wanted.includes(s)) : wanted;
  return { ...q, statuses: statuses.length ? statuses : NO_STATUS };
}

const ACTIVE_FILTER_COUNT = (f: Filters) =>
  [f.search, f.statuses.length, f.clinicIds.length, f.orthodontistIds.length, f.sources.length, f.ageGroups.length, f.ownerId, f.receivedFrom, f.receivedTo, f.urgentOnly, f.view !== 'all' ? 'x' : ''].filter(Boolean).length;

/**
 * Referrals list with search, filters and CSV export. On 1280px and wider the list
 * sits beside the open referral. Used by both /referrals and /referrals/:id, so the list keeps its place.
 * Every filter, search, sort and page is a server query. Phone: search stays above; every other filter
 * lives in the grouped Filter sheet, and sorting in the Sort sheet.
 */
export function ReferralsWorkspace() {
  const { id } = useParams();
  const navigate = useNavigate();
  const now = useNow();
  const settings = useSettings();
  const names = useNames();
  const user = useSessionUser();
  const lookups = useLookups();
  const [filters, setFilters] = useState<Filters>(EMPTY_FILTERS);
  const searchRef = useRef<HTMLInputElement>(null);
  const openId = id ?? null;

  // "/" moves to search, unless the user is already typing.
  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if (e.key === '/' && !isTyping(e.target) && !e.ctrlKey && !e.metaKey) {
        e.preventDefault();
        searchRef.current?.focus();
      }
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, []);

  // Search is debounced, then re-queried on the server. Every other filter is re-queried as it changes.
  const debouncedSearch = useDebouncedValue(filters.search.trim());
  const list = useServerList<ReferralSortField, ReferralRow>({
    columns: SORT_FIELDS,
    initialSorting: DEFAULT_SORT,
    resetOn: [debouncedSearch, filters.statuses, filters.clinicIds, filters.orthodontistIds, filters.sources, filters.ageGroups, filters.ownerId, filters.receivedFrom, filters.receivedTo, filters.urgentOnly, filters.view],
  });

  const filterQuery = useMemo(
    () => ({
      search: debouncedSearch || undefined,
      statuses: filters.statuses.length ? filters.statuses : undefined,
      clinicIds: filters.clinicIds.length ? filters.clinicIds : undefined,
      orthodontistIds: filters.orthodontistIds.length ? filters.orthodontistIds : undefined,
      sources: filters.sources.length ? filters.sources : undefined,
      ageGroups: filters.ageGroups.length ? filters.ageGroups : undefined,
      ownerId: filters.ownerId ?? undefined,
      receivedFrom: filters.receivedFrom ?? undefined,
      receivedTo: filters.receivedTo ?? undefined,
      flag: filters.urgentOnly ? ('urgent' as const) : undefined,
    }),
    // The filter bar only. The card (filters.view) is added by withView, so the card counts never move when a card is picked.
    [debouncedSearch, filters.statuses, filters.clinicIds, filters.orthodontistIds, filters.sources, filters.ageGroups, filters.ownerId, filters.receivedFrom, filters.receivedTo, filters.urgentOnly],
  );
  const listQuery = useMemo(() => withView(filterQuery, filters.view, now.toISOString()), [filterQuery, filters.view, now]);
  const rowsQuery = useReferrals({ ...listQuery, orderBy: list.orderBy, offset: list.offset, limit: list.limit });
  const rows = rowsQuery.data?.items ?? [];
  const total = rowsQuery.data?.total ?? 0;
  // Row selection for batch actions. Selecting every match runs the same filters on the server.
  const pageIds = useMemo(() => (rowsQuery.data?.items ?? []).filter(canText).map((r) => r.id), [rowsQuery.data]);
  const selection = useRowSelection({ pageIds, matchingCount: total, resetKey: `${debouncedSearch}|${JSON.stringify(filters)}` });
  const [batch, setBatch] = useState<{ kind: BatchDialogKind } | null>(null);
  const [sendOpen, setSendOpen] = useState(false);
  const [skippedResult, setSkippedResult] = useState<BatchResult | null>(null);
  const [skippedOpen, setSkippedOpen] = useState(false);
  const batchSelection: BatchSelection = selection.allMatching
    ? { kind: 'referrals', query: { ...listQuery, asOf: now.toISOString() } }
    : { kind: 'ids', ids: [...selection.selected] };
  const summaryQuery = useReferralSummary({ ...filterQuery, asOf: now.toISOString() });
  const summary = summaryQuery.data ?? EMPTY_SUMMARY;
  // The status and owner buttons count inside the selected card, so a card and the buttons narrow the list together. The cards keep
  // the bar only counts above. With the All card this is the same query as above, so it costs no extra request.
  const viewSummary = useReferralSummary({ ...listQuery, asOf: now.toISOString() }).data ?? EMPTY_SUMMARY;
  // Card counts come from the filter bar's query only, so picking a card never changes them (DESIGN.md 10.2).
  const viewCards: ViewCardItem<RefView>[] = [
    { id: 'all', label: 'All referrals', count: summary.total, tone: 'neutral', hint: 'Matching the filters' },
    { id: 'active', label: 'Active', count: summary.active, tone: 'accent', hint: 'Still being contacted' },
    { id: 'overdue', label: 'Overdue', count: summary.overdue, tone: 'danger', hint: 'Past due contact' },
    { id: 'to_call_us', label: 'To call us', count: summary.toCall, tone: STATUS_META.to_call_us.tone, hint: 'Patient to call' },
    { id: 'booked', label: 'Booked', count: summary.booked, tone: STATUS_META.booked.tone, hint: 'Booked in Edge' },
    { id: 'do_not_contact', label: 'Do not contact', count: summary.dnc, tone: STATUS_META.do_not_contact.tone, hint: 'Closed, do not contact' },
  ];

  const columns = useMemo<ColumnDef<ReferralRow, unknown>[]>(() => {
    const clinicCode = (id: string | null) => names.clinicList.find((c) => c.id === id)?.code ?? '';
    const nextFor = (r: ReferralRow) => (settings.data?.cadence ? nextAction(r, settings.data.cadence, now) : null);
    return [
      {
        id: 'select',
        header: () => <PageSelectCheckbox label="Select all on this page" />,
        size: 36,
        enableSorting: false,
        cell: ({ row }) => <RowSelectCheckbox id={row.original.id} label={`Select ${row.original.referenceNumber}`} selectable={canText(row.original)} reason={NO_PHONE_REASON} />,
      },
      { id: 'received', header: 'Received', size: 110, meta: { sortField: 'receivedAt' }, cell: ({ row }) => <span className="tabular">{receivedDate(row.original)}</span> },
      { id: 'patient', header: 'Patient', size: 260, meta: { sortField: 'patient' }, cell: ({ row }) => <PatientCell r={row.original} /> },
      { id: 'age', header: 'Age', size: 56, meta: { sortField: 'ageGroup' }, cell: ({ row }) => <span className="tabular">{row.original.ageGroup ?? '-'}</span> },
      { id: 'clinic', header: 'Clinic', size: 72, meta: { sortField: 'clinic' }, cell: ({ row }) => clinicCode(row.original.preferredClinicId) || '-' },
      { id: 'ortho', header: 'Orthodontist', size: 140, meta: { sortField: 'orthodontist' }, cell: ({ row }) => row.original.orthodontistName || '-' },
      {
        id: 'referrer',
        header: 'Referrer',
        size: 170,
        meta: { sortField: 'referrer' },
        cell: ({ row }) => <ReferrerLink referrerId={row.original.referrerId} name={row.original.referrerName ?? row.original.referrerText?.name ?? ''} />,
      },
      { id: 'source', header: 'Source', size: 130, meta: { sortField: 'source' }, cell: ({ row }) => sourceLabel(row.original.source) },
      {
        id: 'next',
        header: 'Action',
        size: 100,
        meta: { sortField: 'nextActionAt' },
        cell: ({ row }) => <NextCell next={nextFor(row.original)} closedText={row.original.closedReason ? 'Closed' : '-'} />,
      },
      { id: 'status', header: 'Status', size: 130, meta: { sortField: 'status' }, cell: ({ row }) => <StatusCell r={row.original} /> },
      { id: 'assigned', header: 'Owner', size: 72, meta: { sortField: 'assignedTo' }, cell: ({ row }) => <OwnerBadge initials={row.original.ownerInitials ?? ''} name={names.staff(row.original.ownerId)} /> },
    ];
  }, [settings.data, now, names]);

  const exportCsv = async () => {
    if (total === 0) {
      notifyError('There is nothing to export in this view.');
      return;
    }
    try {
      // The server builds the CSV for every matching row in the current sort order, not just this page.
      const csv = await exportReferralsCsv({ ...listQuery, orderBy: list.orderBy, asOf: now.toISOString() });
      const blob = new Blob([`\uFEFF${csv}`], { type: 'text/csv;charset=utf-8' });
      const url = URL.createObjectURL(blob);
      const a = document.createElement('a');
      a.href = url;
      a.download = `referrals-${clinicDay(now)}.csv`;
      document.body.appendChild(a);
      a.click();
      a.remove();
      URL.revokeObjectURL(url);
      notifySuccess(`Exported ${total} referrals`);
    } catch (error) {
      notifyError(error instanceof Error ? error.message : 'The export could not be made.');
    }
  };

  const open = (r: ReferralRow) => navigate(`/referrals/${r.id}`);
  const closeDrawer = () => navigate('/referrals', { replace: true });

  const activeChips: Array<{ key: string; label: string; clear: () => void }> = [];
  if (filters.search.trim()) activeChips.push({ key: 'search', label: `Search: ${filters.search.trim()}`, clear: () => setFilters((f) => ({ ...f, search: '' })) });
  const listLabel = (values: string[], label: (v: string) => string) => values.map(label).join(', ');
  if (filters.statuses.length) activeChips.push({ key: 'status', label: `Status: ${listLabel(filters.statuses, (v) => STATUS_META[v as ReferralStatus].label)}`, clear: () => setFilters((f) => ({ ...f, statuses: [] })) });
  if (filters.clinicIds.length) activeChips.push({ key: 'clinic', label: `Clinic: ${listLabel(filters.clinicIds, (v) => names.clinic(v))}`, clear: () => setFilters((f) => ({ ...f, clinicIds: [] })) });
  if (filters.orthodontistIds.length) activeChips.push({ key: 'ortho', label: `Orthodontist: ${listLabel(filters.orthodontistIds, (v) => names.ortho(v))}`, clear: () => setFilters((f) => ({ ...f, orthodontistIds: [] })) });
  if (filters.ageGroups.length) activeChips.push({ key: 'age', label: `Age: ${listLabel(filters.ageGroups, (v) => AGE_OPTIONS.find((o) => o.value === v)?.label ?? v)}`, clear: () => setFilters((f) => ({ ...f, ageGroups: [] })) });
  if (filters.ownerId) activeChips.push({ key: 'owner', label: filters.ownerId === user?.id ? 'My queue' : `Owner: ${names.staff(filters.ownerId)}`, clear: () => setFilters((f) => ({ ...f, ownerId: null })) });
  if (filters.sources.length) activeChips.push({ key: 'source', label: `Source: ${listLabel(filters.sources, (v) => SOURCE_META[v as ReferralSource].label)}`, clear: () => setFilters((f) => ({ ...f, sources: [] })) });
  if (filters.urgentOnly) activeChips.push({ key: 'urgent-only', label: 'Urgent only', clear: () => setFilters((f) => ({ ...f, urgentOnly: false })) });
  // The month filter sets receivedFrom and receivedTo to the first and last day of the month.
  const month = monthOfRange(filters.receivedFrom, filters.receivedTo);
  if (month) activeChips.push({ key: 'month', label: `Received: ${formatMonth(month)}`, clear: () => setFilters((f) => ({ ...f, receivedFrom: null, receivedTo: null })) });
  if (filters.view !== 'all') activeChips.unshift({ key: 'view', label: VIEW_LABELS[filters.view], clear: () => setFilters((f) => ({ ...f, view: 'all' })) });

  const clinicList = names.clinicList;
  const today = clinicDay(now);

  /* ---------- filter controls. Each is built once and used inline on desktop and inside the phone sheet. ---------- */

  const ageSelect = (
    <MultiSelect
      label="Age"
      allLabel="All ages"
      className="md:w-40"
      options={AGE_OPTIONS.map((o) => ({ value: o.value, label: o.label }))}
      values={filters.ageGroups}
      onChange={(v) => setFilters((f) => ({ ...f, ageGroups: v as Filters['ageGroups'] }))}
    />
  );
  // Status buttons with counts under the other filters. One status at a time, like the work queue's stages. All statuses clears the filter.
  // The server counts every status. Keep the ones the selected card covers (Overdue is already narrowed by its due date).
  const inView = (st: ReferralStatus) => filters.view === 'all' || (filters.view === 'active' || filters.view === 'overdue' ? isOpenStatus(st) : st === filters.view);
  const statusCounts = Object.fromEntries(REFERRAL_STATUSES.filter(inView).map((st) => [st, viewSummary.statuses[st] ?? 0])) as Record<string, number>;
  const statusTotal = Object.values(statusCounts).reduce((n, c) => n + c, 0);
  const statusPills = (wrap: string) => {
    const only = filters.statuses.length === 1 ? filters.statuses[0] : null;
    return (
      <div role="group" aria-label="Status" className={wrap}>
        <PillFilter label="All statuses" count={statusTotal} active={filters.statuses.length === 0} onClick={() => setFilters((f) => ({ ...f, statuses: [] }))} className={pillClass(filters.statuses.length === 0)} />
        {REFERRAL_STATUSES.map((st) => (
          <PillFilter key={st} label={STATUS_META[st].label} count={statusCounts[st] ?? 0} active={only === st} onClick={() => setFilters((f) => ({ ...f, statuses: [st] }))} className={pillClass(only === st)} />
        ))}
      </div>
    );
  };
  const staffList = (lookups.data?.staff ?? []).filter((s) => s.active);
  const ownerPills = (wrap: string) => <OwnerPills className={wrap} value={filters.ownerId} onChange={(id) => setFilters((f) => ({ ...f, ownerId: id }))} staff={staffList} meId={user?.id} counts={viewSummary.owners} />;
  const clinicSelect = (
    <MultiSelect
      label="Clinic"
      allLabel="All clinics"
      className="md:w-56"
      options={clinicList.map((c) => ({ value: c.id, label: c.active ? c.name : `${c.name} (inactive)` }))}
      values={filters.clinicIds}
      onChange={(v) => setFilters((f) => ({ ...f, clinicIds: v }))}
    />
  );
  const orthoSelect = (
    <MultiSelect
      label="Orthodontist"
      allLabel="All orthodontists"
      className="md:w-56"
      options={names.orthoList.map((o) => ({ value: o.id, label: o.active ? o.fullName : `${o.fullName} (inactive)` }))}
      values={filters.orthodontistIds}
      onChange={(v) => setFilters((f) => ({ ...f, orthodontistIds: v }))}
    />
  );
  const sourceSelect = (
    <MultiSelect
      label="Source"
      allLabel="All sources"
      className="md:w-44"
      options={REFERRAL_SOURCES.map((s) => ({ value: s, label: SOURCE_META[s].label }))}
      values={filters.sources}
      onChange={(v) => setFilters((f) => ({ ...f, sources: v as ReferralSource[] }))}
    />
  );
  const urgentToggle = <Checkbox id="referrals-urgent-only" label="Show urgent" checked={filters.urgentOnly} onCheckedChange={(v) => setFilters((f) => ({ ...f, urgentOnly: v }))} />;
  const monthSelect = (
    <MonthPicker
      label="Month"
      value={month}
      max={today.slice(0, 7)}
      onChange={(m) => setFilters((f) => ({ ...f, receivedFrom: m ? monthRange(m).from : null, receivedTo: m ? monthRange(m).to : null }))}
    />
  );
  // Phone Filter sheet groups. Search is not a group: it stays visible above the toolbar.
  const filterGroups: FilterGroup[] = [
    { id: 'status', label: 'Status', activeCount: filters.statuses.length ? 1 : 0, content: statusPills('flex flex-wrap gap-2') },
    { id: 'age', label: 'Age', activeCount: filters.ageGroups.length ? 1 : 0, content: ageSelect },
    { id: 'owner', label: 'Owner', activeCount: filters.ownerId ? 1 : 0, content: ownerPills('flex flex-wrap gap-2') },
    { id: 'clinic', label: 'Clinic', activeCount: filters.clinicIds.length ? 1 : 0, content: clinicSelect },
    { id: 'ortho', label: 'Orthodontist', activeCount: filters.orthodontistIds.length ? 1 : 0, content: orthoSelect },
    { id: 'source', label: 'Source', activeCount: filters.sources.length ? 1 : 0, content: sourceSelect },
    { id: 'month', label: 'Month', activeCount: month ? 1 : 0, content: monthSelect },
    { id: 'urgent', label: 'Urgent', activeCount: filters.urgentOnly ? 1 : 0, content: urgentToggle },
  ];
  const mobileChips: ActiveFilterChip[] = activeChips.filter((c) => c.key !== 'search').map((c) => ({ id: c.key, label: c.label, onRemove: c.clear }));

  return (
    <div className="flex min-h-0 flex-1 gap-0">
      <div className="flex min-h-0 min-w-0 flex-1 flex-col gap-5">
        <PageHeader
          title="Referrals"
          description={`${total} ${total === 1 ? 'referral' : 'referrals'} in this view. Press j and k to move, Enter to open, / to search.`}
          actions={
            canDo(user, 'referral.export') ? (
              <Button variant="secondary" icon="download" onClick={() => void exportCsv()}>
                Export CSV
              </Button>
            ) : undefined
          }
        />

        <ViewCards label="Referral views" items={viewCards} value={filters.view} onChange={(v) => setFilters((f) => ({ ...f, view: v }))} />

        <div className="flex flex-col gap-3 rounded-panel border border-line bg-surface p-3 shadow-card">
          <div className="flex flex-wrap items-end gap-3">
            <Field label="Search" className="w-full md:min-w-64 md:flex-1">
              <div className="relative">
                <ICONS.search size={16} strokeWidth={1.5} aria-hidden="true" className="pointer-events-none absolute left-3 top-1/2 -translate-y-1/2 text-ink-subtle" />
                <Input
                  ref={searchRef}
                  type="search"
                  placeholder="Name, reference, phone or referrer"
                  className="h-11 w-full pl-9 md:h-9"
                  value={filters.search}
                  onChange={(e) => setFilters((f) => ({ ...f, search: e.target.value }))}
                />
              </div>
            </Field>
            <div className="hidden md:block">
              <Field label="Month">{monthSelect}</Field>
            </div>
            <div className="hidden md:block">
              <Field label="Age">{ageSelect}</Field>
            </div>
            <div className="hidden md:block">
              <Field label="Clinic">{clinicSelect}</Field>
            </div>
            <div className="hidden md:block">
              <Field label="Orthodontist">{orthoSelect}</Field>
            </div>
            <div className="hidden md:block">
              <Field label="Source">{sourceSelect}</Field>
            </div>
            <div className="hidden md:ml-auto md:flex md:h-9 md:items-center">{urgentToggle}</div>
          </div>

          {/* Desktop: inline buttons. Phone: these live in the Filter sheet. */}
          <div className="hidden border-t border-line-subtle pt-3 md:flex md:flex-row md:items-center md:justify-between">
            {statusPills('flex flex-wrap gap-2')}
            {ownerPills('flex flex-wrap justify-end gap-2')}
          </div>

          {activeChips.length > 0 ? (
            <div className="hidden flex-wrap items-center gap-2 border-t border-line-subtle pt-3 md:flex" aria-label="Active filters">
              {activeChips.map((chip) => (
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

        <MobileListControls
          itemNoun={total === 1 ? 'referral' : 'referrals'}
          resultCount={total}
          groups={filterGroups}
          activeChips={mobileChips}
          onClearFilters={() => setFilters(EMPTY_FILTERS)}
          sortOptions={sortOptions(columns)}
          sorting={list.sorting}
          onSortingChange={list.setSorting}
        />

        <SelectionProvider value={selection}>
        {selection.count > 0 ? (
          <BatchBar api={selection} pageSize={list.limit} maxRows={BATCH_MAX_ROWS}>
            <Button variant="primary" icon="send" onClick={() => setSendOpen(true)}>
              Send messages
            </Button>
            <Button variant="secondary" icon="phone" onClick={() => setBatch({ kind: 'log_outcome' })}>
              Log outcome
            </Button>
            <BatchMoreMenu onPick={(kind) => setBatch({ kind })} />
          </BatchBar>
        ) : null}
        <div className="flex min-h-0 flex-1 flex-col overflow-hidden rounded-panel border border-line bg-surface shadow-card">
          <DataTable<ReferralRow>
            caption="Referrals"
            data={rows}
            columns={columns}
            getRowId={(r) => r.id}
            rowClassName={(r) => statusRowClass(r.status)}
            selectedId={openId ?? null}
            loading={rowsQuery.isPending}
            sorting={list.sorting}
            onSortingChange={list.setSorting}
            pagination={list.pagination(total)}
            itemNoun="referrals"
            onRowActivate={open}
            renderCard={(r) => {
              const next = settings.data?.cadence ? nextAction(r, settings.data.cadence, now) : null;
              return (
                <div className="flex items-start gap-2">
                <RowSelectCheckbox id={r.id} label={`Select ${r.referenceNumber}`} selectable={canText(r)} reason={NO_PHONE_REASON} />
                <div className="flex min-w-0 flex-1 flex-col gap-2 p-4">
                  <div className="flex items-start justify-between gap-2">
                    <PatientCell r={r} />
                    <StatusBadge status={r.status} />
                  </div>
                  <NextActionText next={next} closedText={r.closedReason ? 'Closed' : 'No action due'} />
                  <p className="text-sm text-ink-muted">
                    {r.clinicName || 'No clinic'} · {sourceLabel(r.source)}
                  </p>
                </div>
                </div>
              );
            }}
            emptyState={
              rowsQuery.isError ? (
                <EmptyState icon="alert" title="The referrals could not be loaded" description="Check the connection, then try again." action={<Button variant="secondary" onClick={() => void rowsQuery.refetch()}>Try again</Button>} />
              ) : rowsQuery.isPending ? (
                <EmptyState icon="referrals" title="Loading referrals" description="This takes a moment on the first load." />
              ) : (
                <EmptyState
                  icon="referrals"
                  title="No referrals match these filters"
                  description="Change or clear a filter."
                  action={
                    ACTIVE_FILTER_COUNT(filters) > 0 ? (
                      <Button variant="secondary" onClick={() => setFilters(EMPTY_FILTERS)}>
                        Clear filters
                      </Button>
                    ) : (
                      <Link to="/referrals/new" className="text-accent underline underline-offset-4">
                        Add a referral
                      </Link>
                    )
                  }
                />
              )
            }
            className="min-h-0"
          />
        </div>
        </SelectionProvider>
      </div>

      <ReferralDrawer id={openId} onClose={closeDrawer} />
      {sendOpen ? (
        <SendMessagesDialog
          selection={batchSelection}
          onClose={() => {
            setSendOpen(false);
            selection.clear();
          }}
        />
      ) : null}
      {batch ? (
        <BatchDialog
          kind={batch.kind}
          selection={batchSelection}
          count={selection.count}
          open
          onOpenChange={(o) => !o && setBatch(null)}
          onDone={(result, kind) => {
            selection.clear();
            notifyBatchResult(kind, result, () => {
              setSkippedResult(result);
              setSkippedOpen(true);
            });
          }}
        />
      ) : null}
      <SkippedDialog result={skippedResult} open={skippedOpen} onOpenChange={setSkippedOpen} />
    </div>
  );
}
