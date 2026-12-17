import { useEffect, useMemo, useState } from 'react';
import { useNavigate, useSearchParams } from 'react-router-dom';
import type { ColumnDef } from '@tanstack/react-table';
import { AGE_GROUP_LABELS, CLINIC_TZ, REFERRAL_SOURCES, SOURCE_META, formatDate, formatMonth, maskPhone, type Referral, type ReferralSource } from '@/domain';
import { cn } from '@/lib/utils';
import { Button } from '@/components/ui/button';
import { BatchBar, PageSelectCheckbox, RowSelectCheckbox, SelectionProvider, useRowSelection } from '@/components/ui/batch-selection';
import { BatchDialog, SkippedDialog, notifyBatchResult, type BatchDialogKind } from './BatchDialog';
import { DataTable, sortOptions } from '@/components/ui/data-table';
import { MobileListControls, type ActiveFilterChip } from '@/components/ui/list-controls';
import { EmptyState } from '@/components/ui/surfaces';
import { ViewCards, type ViewCardItem } from '@/components/ui/view-cards';
import { Checkbox, Field, Input } from '@/components/ui/forms';
import { MultiSelect } from '@/components/ui/multi-select';
import { MonthPicker } from '@/components/ui/month-picker';
import { PillFilter } from '@/components/ui/pill-filter';
import { ICONS, type UiIconName } from '@/components/ui/icons';
import { useNow, useLookups, useSettings } from '@/data/hooks';
import { SmsComposerDialog } from './SmsComposerDialog';
import { SendMessagesDialog } from './SendMessagesDialog';
import { BatchMoreMenu } from './BatchMenu';
import { useDebouncedValue, useServerList } from '@/data/use-server-list';
import { BATCH_MAX_ROWS, type BatchResult, type BatchSelection, type QueueCounts, type QueueGroup, type QueueRow, type QueueSortField } from '@/data/repository';
import { useNames, useQueuePage, useSessionUser } from './queue-hooks';
import { OwnerBadge } from './parts';
import { OwnerPills, pillClass } from './OwnerPills';
import { NO_PHONE_REASON, STAGE_NAMES, AGE_OPTIONS, ageGroupLabel, canText, clinicDay, defaultCutoverDay, shortDate, sourceLabel, type TodayItem } from './queue-model';
import { ReferralDrawer } from './ReferralDrawer';
import { LogOutcomeSheet } from './LogOutcomeSheet';


/** Underline tabs. Counts come from the server. */
/** The work queue views, shown as the card row (DESIGN.md 10.2). The first card is "All". */
const TABS: Array<{ key: QueueGroup; label: string; hint: string }> = [
  { key: 'all', label: 'All in queue', hint: 'Due now and not due yet' },
  { key: 'urgent', label: 'Urgent', hint: 'Flagged urgent' },
  { key: 'overdue', label: 'Overdue', hint: 'Past due' },
  { key: 'today', label: 'Due today', hint: 'SMS and calls' },
  { key: 'replies', label: 'Replies', hint: 'Patient replied' },
  { key: 'sms_failed', label: 'SMS failed', hint: 'Check numbers' },
  { key: 'upcoming', label: 'Not due yet', hint: 'Due later' },
  { key: 'backlog', label: 'Backlog', hint: 'From spreadsheet' },
];

const CLOSE_REASONS = ['No response after the cadence', 'Patient not interested', 'Booked elsewhere', 'Other, see referral'] as const;

/** Action pills. The step index matches the cadence. Null means "All actions". */
const STAGES: Array<{ key: string; label: string; step: number | null }> = [
  { key: 'all', label: 'All actions', step: null },
  { key: 'sms', label: 'SMS', step: 0 },
  { key: 'first', label: '1st call', step: 1 },
  { key: 'second', label: '2nd call', step: 2 },
  { key: 'third', label: '3rd call', step: 3 },
];

const EMPTY_COUNTS: QueueCounts = { all: 0, urgent: 0, overdue: 0, today: 0, replies: 0, sms_failed: 0, to_call: 0, upcoming: 0, backlog: 0, open: 0 };

/**
 * Column ids and the server sort field for each sortable column. The server sorts every page (100 rows),
 * so only columns with a sortField can be sorted. The table columns below declare the same fields.
 */
const SORT_FIELDS: ColumnDef<QueueRow, unknown>[] = [
  { id: 'received', header: 'Received', meta: { sortField: 'received' } },
  { id: 'patient', header: 'Patient', meta: { sortField: 'patient' } },
  { id: 'type', header: 'Age', meta: { sortField: 'type' } },
  { id: 'loc', header: 'Clinic', meta: { sortField: 'loc' } },
  { id: 'referrer', header: 'Referrer', meta: { sortField: 'referrer' } },
  { id: 'source', header: 'Source', meta: { sortField: 'source' } },
  { id: 'progress', header: 'Progress', meta: { sortField: 'progress' } },
  { id: 'next', header: 'Action', meta: { sortField: 'next' } },
  { id: 'due', header: 'Due', meta: { sortField: 'due' } },
  { id: 'owner', header: 'Owner', meta: { sortField: 'owner' } },
];

type Dialogs =
  | { kind: 'log'; referral: Referral; step?: number }
  | { kind: 'coax'; referral: Referral; step: number }
  | null;

/**
 * Work queue. Summary cards and underline tabs narrow the work, stage and owner pills narrow it further.
 * Every list, count and sort is a server query (100 rows a page). A row opens the referral in a drawer
 * beside the list. Coax rows can be sent in bulk, and backlog rows closed in bulk with a reason.
 */
export function TodayPage() {
  const navigate = useNavigate();
  const [params, setParams] = useSearchParams();
  const names = useNames();
  const lookups = useLookups();
  const settings = useSettings();
  const user = useSessionUser();
  const now = useNow();

  const [group, setGroup] = useState<QueueGroup>('all');
  const [stage, setStage] = useState<string>('all');
  const [owner, setOwner] = useState<string>('all');
  // Each filter is the list of ticked values. An empty list is all, with no filter applied.
  const [ageGroups, setAgeGroups] = useState<Array<'A' | 'Y' | 'C' | 'none'>>([]);
  const [clinics, setClinics] = useState<string[]>([]);
  const [receivedMonth, setReceivedMonth] = useState<string | null>(null);
  const [orthodontists, setOrthodontists] = useState<string[]>([]);
  const [sources, setSources] = useState<ReferralSource[]>([]);
  const [urgentOnly, setUrgentOnly] = useState(false);
  const [batch, setBatch] = useState<{ kind: BatchDialogKind; backlog?: boolean } | null>(null);
  const [sendOpen, setSendOpen] = useState(false);
  const [skippedResult, setSkippedResult] = useState<BatchResult | null>(null);
  const [skippedOpen, setSkippedOpen] = useState(false);
  const [dialog, setDialog] = useState<Dialogs>(null);
  const selectedId = params.get('r');

  const stageStep = STAGES.find((s) => s.key === stage)?.step ?? null;
  // Search runs on the server once typing pauses (DESIGN.md 10.3), like every other list.
  const [search, setSearch] = useState('');
  const debouncedSearch = useDebouncedValue(search.trim());
  const list = useServerList<QueueSortField, QueueRow>({
    columns: SORT_FIELDS,
    initialSorting: [{ id: 'received', desc: true }],
    resetOn: [group, stage, owner, debouncedSearch, ageGroups, clinics, receivedMonth, orthodontists, sources, urgentOnly],
  });
  const page = useQueuePage({
    group,
    step: stageStep ?? undefined,
    ownerId: owner === 'all' ? undefined : owner,
    search: debouncedSearch || undefined,
    ageGroups: ageGroups.length ? ageGroups : undefined,
    clinicIds: clinics.length ? clinics : undefined,
    receivedMonth: receivedMonth ?? undefined,
    orthodontistIds: orthodontists.length ? orthodontists : undefined,
    sources: sources.length ? sources : undefined,
    urgentOnly: urgentOnly || undefined,
    asOf: now.toISOString(),
    orderBy: list.orderBy,
    offset: list.offset,
    limit: list.limit,
  });
  const pageItems = page.data?.items;
  const items: QueueRow[] = useMemo(() => pageItems ?? [], [pageItems]);
  const total = page.data?.total ?? 0;
  const counts = page.data?.counts ?? EMPTY_COUNTS;
  const stageCounts = page.data?.stageCounts ?? {};
  const ownerCounts = page.data?.ownerCounts ?? {};
  const nextDue = page.data?.nextDue ?? null;
  const stageCount = (key: string): number => {
    const step = STAGES.find((s) => s.key === key)?.step;
    return stageCounts[step === null || step === undefined ? 'all' : String(step)] ?? 0;
  };

  // Row selection for batch actions. Clears when the group, stage or owner changes (the server result for the old query no longer applies).
  const pageIds = useMemo(() => items.flatMap((i) => (i.referral ? [i.referral.id] : [])), [items]);
  const selection = useRowSelection({ pageIds, matchingCount: total, resetKey: `${group}|${stage}|${owner}|${debouncedSearch}|${ageGroups.join()}|${clinics.join()}|${receivedMonth}|${orthodontists.join()}|${sources.join()}|${urgentOnly}` });
  // What the batch acts on: the explicit rows, or the whole query when Select all matching is on. The server resolves it.
  const batchSelection: BatchSelection = selection.allMatching
    ? { kind: 'queue', query: { group, step: stageStep ?? undefined, ownerId: owner === 'all' ? undefined : owner, search: debouncedSearch || undefined, ageGroups: ageGroups.length ? ageGroups : undefined, clinicIds: clinics.length ? clinics : undefined, receivedMonth: receivedMonth ?? undefined, orthodontistIds: orthodontists.length ? orthodontists : undefined, sources: sources.length ? sources : undefined, urgentOnly: urgentOnly || undefined, asOf: now.toISOString() } }
    : { kind: 'ids', ids: [...selection.selected] };

  const cadence = settings.data?.cadence;
  const cutoverDay = settings.data?.queueCutoverDate ?? defaultCutoverDay(now);
  const staffList = (lookups.data?.staff ?? []).filter((s) => s.active);
  const openItem = selectedId ? (items.find((i) => i.referral?.id === selectedId) ?? null) : null;
  const firstName = user?.name.trim().split(/\s+/)[0] ?? '';

  const pickGroup = (next: QueueGroup) => {
    setGroup(next);
  };

  const open = (item: QueueRow) => {
    if (item.referral) setParams({ r: item.referral.id }, { replace: true });
    else navigate('/inbox');
  };
  const closeDrawer = () => setParams({}, { replace: true });

  // While the panel is open, focus sits inside it, so j and k are handled here. They move to the previous or next
  // row in the list and the panel updates in place (no close and reopen).
  useEffect(() => {
    if (!selectedId) return;
    const onKey = (e: KeyboardEvent) => {
      const down = e.key === 'j' || e.key === 'ArrowDown';
      const up = e.key === 'k' || e.key === 'ArrowUp';
      if (!down && !up) return;
      if (e.altKey || e.ctrlKey || e.metaKey) return;
      const target = e.target as HTMLElement;
      if (target.isContentEditable || ['INPUT', 'TEXTAREA', 'SELECT'].includes(target.tagName)) return;
      // Leave keys alone when a menu, list or another dialog (for example a log outcome sheet) is on top.
      const layer = target.closest('[role="dialog"], [role="menu"], [role="listbox"]');
      if (layer && !layer.classList.contains('sheet-side')) return;
      const index = items.findIndex((i) => i.referral?.id === selectedId);
      if (index === -1) return;
      const hasReferral = (i: TodayItem | QueueRow) => i.referral !== null;
      const candidate = down ? items.slice(index + 1).find(hasReferral) : [...items.slice(0, index)].reverse().find(hasReferral);
      if (!candidate?.referral) return;
      e.preventDefault();
      setParams({ r: candidate.referral.id }, { replace: true });
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [selectedId, items, setParams]);

  /** One action per row: Send SMS when the SMS step is due and the patient can be texted, otherwise Log call outcome. */
  const runPrimary = (item: QueueRow) => {
    const r = item.referral;
    if (!r) return navigate('/inbox');
    if (item.step === 0 && canText(r)) return setDialog({ kind: 'coax', referral: r, step: 0 });
    setDialog({ kind: 'log', referral: r, step: item.step ?? undefined });
  };

  const clinicCode = (id: string | null) => lookups.data?.clinics.find((c) => c.id === id)?.code ?? '';

  const columns: ColumnDef<QueueRow, unknown>[] = [
    {
      id: 'select',
      header: () => <PageSelectCheckbox label="Select all on this page" />,
      size: 36,
      enableSorting: false,
      cell: ({ row }) => {
        const r = row.original.referral;
        return <RowSelectCheckbox id={r?.id ?? ''} label={`Select ${r?.referenceNumber ?? 'referral'}`} selectable={!!r} />;
      },
    },
    {
      id: 'received',
      header: 'Received',
      size: 96,
      meta: { sortField: 'received' },
      cell: ({ row }) => (row.original.referral ? <span className="tabular whitespace-nowrap text-ink">{shortDate(row.original.referral.receivedAt)}</span> : null),
    },
    {
      id: 'patient',
      header: 'Patient',
      size: 176,
      meta: { sortField: 'patient' },
      cell: ({ row }) => {
        const r = row.original.referral;
        if (!r) return <span className="text-ink-muted">Text not linked to a referral. Open Inbox to link it.</span>;
        return (
          <div className="flex min-w-0 flex-col">
            <span className="truncate font-semibold text-ink">
              {r.patientLastName}, {r.patientFirstName}
            </span>
            <span className="tabular truncate text-sm text-ink-muted">{r.referenceNumber}</span>
          </div>
        );
      },
    },
    {
      id: 'type',
      header: 'Age',
      size: 64,
      meta: { sortField: 'type' },
      cell: ({ row }) => (row.original.referral?.ageGroup ? AGE_GROUP_LABELS[row.original.referral.ageGroup] : '-'),
    },
    {
      id: 'loc',
      header: 'Clinic',
      size: 64,
      meta: { sortField: 'loc' },
      cell: ({ row }) => clinicCode(row.original.referral?.preferredClinicId ?? null) || '-',
    },
    {
      id: 'referrer',
      header: 'Referrer',
      size: 118,
      meta: { sortField: 'referrer' },
      cell: ({ row }) => {
        const r = row.original.referral;
        if (!r) return null;
        return <span className="block truncate text-ink">{r.referrerName || r.referrerText?.name || 'Not set'}</span>;
      },
    },
    {
      id: 'source',
      header: 'Source',
      size: 112,
      meta: { sortField: 'source' },
      cell: ({ row }) => (row.original.referral ? <span className="block truncate text-ink">{sourceLabel(row.original.referral.source)}</span> : null),
    },
    {
      id: 'progress',
      header: 'Progress',
      size: 96,
      meta: { sortField: 'progress' },
      cell: ({ row }) => (row.original.referral ? <ProgressBar current={row.original.referral.currentStep} /> : null),
    },
    {
      id: 'next',
      header: 'Action',
      size: 100,
      meta: { sortField: 'next' },
      cell: ({ row }) => {
        const item = row.original;
        const label = item.bucket === 'urgent' ? 'Call today' : item.step === null ? item.action : STAGE_NAMES[item.step];
        // An SMS that cannot go out (no mobile number to text) shows in red.
        const noSms = item.step === 0 && !!item.referral && !canText(item.referral);
        return (
          <div className="flex min-w-0 flex-col">
            <span className={cn('truncate font-medium', noSms ? 'text-danger' : 'text-ink')} title={noSms ? NO_PHONE_REASON : undefined}>
              {label}
            </span>
            {item.dueAt ? <span className="tabular text-sm text-ink-muted">{shortDate(item.dueAt)}</span> : null}
          </div>
        );
      },
    },
    {
      id: 'due',
      header: 'Due',
      size: 100,
      meta: { sortField: 'due' },
      cell: ({ row }) => <DuePill item={row.original} now={now} />,
    },
    {
      id: 'owner',
      header: 'Owner',
      size: 52,
      meta: { sortField: 'owner' },
      cell: ({ row }) => <OwnerBadge initials={row.original.ownerInitials ?? ''} name={names.staff(row.original.ownerId)} emptyText="-" />,
    },
    {
      id: 'actions',
      header: 'Quick action',
      size: 120,
      enableSorting: false,
      cell: ({ row }) => (row.original.referral ? <RowAction item={row.original} onPrimary={() => runPrimary(row.original)} /> : null),
    },
  ];

  /** Count for each underline tab, from the server. */
  const tabCount = (key: QueueGroup): number => counts[key];
  const viewCards: ViewCardItem<QueueGroup>[] = TABS.map((t) => ({
    id: t.key,
    label: t.label,
    count: tabCount(t.key),
    hint: t.hint,
    tone: t.key === 'urgent' || t.key === 'overdue' || t.key === 'sms_failed' ? 'danger' : t.key === 'today' ? 'warning' : 'neutral',
  }));

  // Stage and owner filters: the same pills are shown inline on desktop and inside the phone Filter sheet.
  const stagePills = (wrap: string) => (
    <div role="group" aria-label="Action" className={wrap}>
      {STAGES.map((s) => (
        <PillFilter key={s.key} label={s.label} count={stageCount(s.key)} active={stage === s.key} onClick={() => setStage(s.key)} className={pillClass(stage === s.key)} />
      ))}
    </div>
  );
  const ownerPills = (wrap: string) => <OwnerPills className={wrap} value={owner} onChange={(id) => setOwner(id ?? 'all')} staff={staffList} meId={user?.id} counts={ownerCounts} />;
  const clinicOptions = (lookups.data?.clinics ?? []).filter((c) => c.active);
  const ageSelect = (
    <MultiSelect
      label="Age"
      allLabel="All ages"
      className="md:w-40"
      options={AGE_OPTIONS.map((o) => ({ value: o.value, label: o.label }))}
      values={ageGroups}
      onChange={(v) => setAgeGroups(v as typeof ageGroups)}
    />
  );
  const clinicSelect = (
    <MultiSelect label="Clinic" allLabel="All clinics" className="md:w-56" options={clinicOptions.map((c) => ({ value: c.id, label: c.name }))} values={clinics} onChange={setClinics} />
  );
  const sourceSelect = (
    <MultiSelect
      label="Source"
      allLabel="All sources"
      className="md:w-44"
      options={REFERRAL_SOURCES.map((v) => ({ value: v, label: SOURCE_META[v].label }))}
      values={sources}
      onChange={(v) => setSources(v as ReferralSource[])}
    />
  );
  const urgentToggle = <Checkbox id="queue-urgent-only" label="Show urgent" checked={urgentOnly} onCheckedChange={setUrgentOnly} />;
  const orthoSelect = (
    <MultiSelect
      label="Orthodontist"
      allLabel="All orthodontists"
      className="md:w-56"
      options={names.orthoList.map((o) => ({ value: o.id, label: o.active ? o.fullName : `${o.fullName} (inactive)` }))}
      values={orthodontists}
      onChange={setOrthodontists}
    />
  );
  const monthSelect = <MonthPicker label="Month" value={receivedMonth} max={clinicDay(now).slice(0, 7)} onChange={setReceivedMonth} className="h-11 md:h-9 md:w-44" />;
  const chips: ActiveFilterChip[] = [
    ...(stage !== 'all' ? [{ id: 'stage', label: STAGES.find((s) => s.key === stage)?.label ?? 'Action', onRemove: () => setStage('all') }] : []),
    ...(owner !== 'all' ? [{ id: 'owner', label: owner === user?.id ? 'My queue' : `Owner ${staffList.find((s) => s.id === owner)?.initials ?? ''}`.trim(), onRemove: () => setOwner('all') }] : []),
    ...(ageGroups.length ? [{ id: 'type', label: `Age: ${ageGroups.map((v) => AGE_OPTIONS.find((o) => o.value === v)?.label ?? '').join(', ')}`, onRemove: () => setAgeGroups([]) }] : []),
    ...(clinics.length ? [{ id: 'clinic', label: `Clinic: ${clinics.map((v) => clinicOptions.find((c) => c.id === v)?.name ?? '').join(', ')}`, onRemove: () => setClinics([]) }] : []),
    ...(orthodontists.length ? [{ id: 'orthodontist', label: `Orthodontist: ${orthodontists.map((v) => names.orthoList.find((o) => o.id === v)?.fullName ?? '').join(', ')}`, onRemove: () => setOrthodontists([]) }] : []),
    ...(sources.length ? [{ id: 'source', label: `Source: ${sources.map((v) => SOURCE_META[v].label).join(', ')}`, onRemove: () => setSources([]) }] : []),
    ...(receivedMonth ? [{ id: 'received', label: `Received: ${formatMonth(receivedMonth)}`, onRemove: () => setReceivedMonth(null) }] : []),
    ...(urgentOnly ? [{ id: 'urgent-only', label: 'Urgent only', onRemove: () => setUrgentOnly(false) }] : []),
  ];
  // The selected card shows as a chip too, so Clear all resets the view, the filters and the search.
  const allChips: ActiveFilterChip[] = [
    ...(group !== 'all' ? [{ id: 'view', label: TABS.find((t) => t.key === group)?.label ?? 'View', onRemove: () => pickGroup('all') }] : []),
    ...(debouncedSearch ? [{ id: 'search', label: `"${debouncedSearch}"`, onRemove: () => setSearch('') }] : []),
    ...chips,
  ];
  const clearListFilters = () => {
    setStage('all');
    setOwner('all');
    setAgeGroups([]);
    setClinics([]);
    setOrthodontists([]);
    setSources([]);
    setUrgentOnly(false);
    setReceivedMonth(null);
  };
  const clearAll = () => {
    clearListFilters();
    setSearch('');
    pickGroup('all');
  };

  const headline = (
    <div className="flex flex-col gap-1">
      <h1 className="text-xl font-semibold text-ink">Work queue</h1>
      <p className="text-base text-ink-muted">
        {greeting(now)}, {firstName}. Here's who to contact next.
      </p>
    </div>
  );

  const list$ = (
    <div className="flex min-h-0 min-w-0 flex-1 flex-col gap-5">
      {headline}

      <ViewCards label="Work queue views" items={viewCards} value={group} onChange={pickGroup} />

      {/* One filter panel, like All referrals: search and the filters, then the stage and owner pills, then the chips. */}
      <div className="flex flex-col gap-3 rounded-panel border border-line bg-surface p-3 shadow-card">
        <div className="flex flex-wrap items-end gap-3">
          <Field label="Search" className="w-full md:w-auto">
            <div className="relative">
              <ICONS.search size={16} strokeWidth={1.5} aria-hidden="true" className="pointer-events-none absolute left-3 top-1/2 -translate-y-1/2 text-ink-subtle" />
              <Input
                type="search"
                value={search}
                onChange={(e) => setSearch(e.target.value)}
                placeholder="Patient, phone, referrer or reference"
                autoComplete="off"
                className="h-11 w-full pl-9 md:h-9 md:w-80"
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

        {/* Desktop: inline pills. Phone: these live in the Filter sheet below. */}
        <div className="hidden border-t border-line-subtle pt-3 md:flex md:flex-row md:items-center md:justify-between">
          {stagePills('flex flex-wrap gap-2')}
          {ownerPills('flex flex-wrap justify-end gap-2')}
        </div>
        {allChips.length > 0 ? (
          <div className="hidden flex-wrap items-center gap-2 border-t border-line-subtle pt-3 md:flex" aria-label="Active filters">
            {allChips.map((c) => (
              <button
                key={c.id}
                type="button"
                onClick={c.onRemove}
                aria-label={`Remove filter ${c.label}`}
                className="inline-flex h-8 items-center gap-1.5 rounded-pill border border-accent bg-accent-subtle px-3 text-sm text-ink hover:bg-surface"
              >
                {c.label}
                <ICONS.close size={16} strokeWidth={1.5} aria-hidden="true" />
              </button>
            ))}
            <Button variant="ghost" size="sm" onClick={clearAll}>
              Clear all
            </Button>
          </div>
        ) : null}
      </div>

      <MobileListControls
        itemNoun={total === 1 ? 'item' : 'items'}
        resultCount={total}
        groups={[
          { id: 'stage', label: 'Action', activeCount: stage !== 'all' ? 1 : 0, content: stagePills('flex flex-wrap gap-2') },
          { id: 'owner', label: 'Owner', activeCount: owner !== 'all' ? 1 : 0, content: ownerPills('flex flex-wrap gap-2') },
          { id: 'type', label: 'Age', activeCount: ageGroups.length ? 1 : 0, content: ageSelect },
          { id: 'month', label: 'Month', activeCount: receivedMonth ? 1 : 0, content: monthSelect },
          { id: 'clinic', label: 'Clinic', activeCount: clinics.length ? 1 : 0, content: clinicSelect },
          { id: 'orthodontist', label: 'Orthodontist', activeCount: orthodontists.length ? 1 : 0, content: orthoSelect },
          { id: 'source', label: 'Source', activeCount: sources.length ? 1 : 0, content: sourceSelect },
          { id: 'urgent', label: 'Urgent', activeCount: urgentOnly ? 1 : 0, content: urgentToggle },
        ]}
        activeChips={allChips}
        onClearFilters={clearAll}
        sortOptions={sortOptions(columns)}
        sorting={list.sorting}
        onSortingChange={list.setSorting}
      />

      {group === 'backlog' ? (
        <p className="-mt-2 text-sm text-ink-muted">
          Imported from the spreadsheet and due before {formatDate(cutoverDay)}. Not counted in the headline. Close these in bulk, or one at a time.
        </p>
      ) : null}

      {selection.count > 0 ? (
        <BatchBar api={selection} pageSize={list.limit} maxRows={BATCH_MAX_ROWS}>
          {group === 'backlog' ? (
            <Button variant="danger" icon="x" onClick={() => setBatch({ kind: 'close_unsuccessful', backlog: true })}>
              Close as unsuccessful
            </Button>
          ) : (
            <>
              <Button variant="primary" icon="send" onClick={() => setSendOpen(true)}>
                Send messages
              </Button>
              <Button variant="secondary" icon="phone" onClick={() => setBatch({ kind: 'log_outcome' })}>
                Log outcome
              </Button>
            </>
          )}
          <BatchMoreMenu onPick={(kind) => setBatch({ kind })} />
        </BatchBar>
      ) : null}

      <div className="flex min-h-0 flex-1 flex-col overflow-hidden rounded-panel border border-line bg-surface shadow-card">
        <DataTable<QueueRow>
          caption={TABS.find((t) => t.key === group)?.label ?? 'Work queue'}
          data={items}
          columns={columns}
          getRowId={(i) => i.key}
          selectedId={openItem ? openItem.key : null}
          loading={page.isPending}
          sorting={list.sorting}
          onSortingChange={list.setSorting}
          pagination={list.pagination(total)}
          itemNoun="items"
          onRowActivate={open}
          renderCard={(item) => (
            <div className="flex items-start gap-2">
            <RowSelectCheckbox id={item.referral?.id ?? ''} label={`Select ${item.referral?.referenceNumber ?? 'referral'}`} selectable={!!item.referral} />
            <div className="min-w-0 flex-1">
            <TodayCard
              item={item}
              clinic={clinicCode(item.referral?.preferredClinicId ?? null)}
              referrer={item.referral ? (item.referral.referrerName || item.referral.referrerText?.name || '') : ''}
              onOpen={() => open(item)}
              onPrimary={() => runPrimary(item)}
              now={now}
            />
            </div>
            </div>
          )}
          emptyState={
            page.isError ? (
              <EmptyState icon="alert" title="The work queue could not be loaded" description="Check the connection, then try again." action={<Button variant="secondary" onClick={() => void page.refetch()}>Try again</Button>} />
            ) : group === 'urgent' ? (
              <EmptyState icon="check" title="No urgent referrals open" description="Urgent referrals stay here until they are booked or closed, whatever their due date." />
            ) : group === 'backlog' ? (
              <EmptyState icon="check" title="No spreadsheet backlog" description={`Imported work due before ${formatDate(cutoverDay)} shows here. Nothing is waiting.`} />
            ) : group === 'upcoming' ? (
              <EmptyState icon="calendar" title="Nothing is waiting for a later date" description={nextDue ? `Next due: ${nextDue.day}, ${nextDue.count} ${nextDue.count === 1 ? 'item' : 'items'}.` : 'New referrals appear here as they arrive.'} />
            ) : group === 'all' ? (
              <EmptyState
                icon="check"
                title="Nothing due today"
                description={nextDue ? `Next due: ${nextDue.day}, ${nextDue.count} ${nextDue.count === 1 ? 'item' : 'items'}.` : 'Nothing is scheduled. New referrals appear here as they arrive.'}
                action={
                  <Button variant="secondary" icon="plus" onClick={() => navigate('/referrals/new')}>
                    New referral
                  </Button>
                }
              />
            ) : (
              <EmptyState icon="check" title="Nothing here right now" description="Choose another tab, or clear the action and owner filters." />
            )
          }
          className="min-h-0"
        />
      </div>
    </div>
  );

  return (
    <div className="flex min-h-0 flex-1 gap-0">
      <SelectionProvider value={selection}>{list$}</SelectionProvider>
      <ReferralDrawer id={selectedId} focusItem={openItem ? toTodayItem(openItem) : null} editField={params.get('edit')} onClose={closeDrawer} />

      {dialog?.kind === 'log' && cadence ? (
        <LogOutcomeSheet referral={dialog.referral} step={dialog.step} cadence={cadence} open onOpenChange={(o) => !o && setDialog(null)} />
      ) : null}
      {dialog?.kind === 'coax' ? <SmsComposerDialog referral={dialog.referral} open onOpenChange={(o) => !o && setDialog(null)} /> : null}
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
          backlog={batch.backlog}
          reasonOptions={CLOSE_REASONS}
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

/* ---------- helpers and row pieces ---------- */

/** The drawer takes the cadence item shape. The latest text stands in for the message. */
function toTodayItem(item: QueueRow): TodayItem {
  return { ...item, message: item.latestText };
}

function greeting(now: Date): string {
  const hour = Number(new Intl.DateTimeFormat('en-AU', { hour: 'numeric', hour12: false, timeZone: CLINIC_TZ }).format(now));
  if (hour < 12) return 'Good morning';
  if (hour < 17) return 'Good afternoon';
  return 'Good evening';
}

const PILL_TONE: Record<'neutral' | 'danger' | 'ok' | 'warn' | 'accent', string> = {
  neutral: 'bg-panel text-ink',
  danger: 'bg-danger-bg text-danger',
  ok: 'bg-ok-bg text-ok',
  warn: 'bg-warn-bg text-warn-fg',
  accent: 'bg-accent-subtle text-ink',
};

function Pill({ tone, label, dot }: { tone: keyof typeof PILL_TONE; label: string; dot?: string }) {
  return (
    <span className={cn('inline-flex max-w-full items-center gap-1.5 rounded-full px-2.5 py-0.5 text-sm font-medium', PILL_TONE[tone])}>
      {dot ? <span aria-hidden="true" className={cn('size-2 shrink-0 rounded-full', dot)} /> : null}
      <span className="truncate">{label}</span>
    </span>
  );
}

/** Four segments: done is teal, the current step is amber, to do is grey. */
function ProgressBar({ current }: { current: number }) {
  const done = Math.min(current, 4);
  return (
    <span className="flex items-center gap-1" role="img" aria-label={`${done} of 4 actions done`}>
      {[0, 1, 2, 3].map((i) => (
        <span key={i} aria-hidden="true" className={cn('h-2 w-5 rounded-pill', i < done ? 'bg-accent' : i === done ? 'bg-amber' : 'bg-line')} />
      ))}
    </span>
  );
}

/** Overdue is a red tint with text. Due today is amber. Anything else shows its date. */
function DuePill({ item, now }: { item: QueueRow; now: Date }) {
  if (!item.dueAt) return <Pill tone="accent" label="Now" />;
  if (item.overdue) return <Pill tone="danger" label="Overdue" />;
  if (clinicDay(item.dueAt) === clinicDay(now)) return <Pill tone="warn" label="Today" />;
  return <Pill tone="neutral" label={shortDate(item.dueAt)} />;
}

/** Mint primary row action. Text is teal on mint, 4.5:1 or better. */
function MintButton({ label, icon, onClick }: { label: string; icon: UiIconName; onClick: () => void }) {
  const Icon = ICONS[icon];
  return (
    <button
      type="button"
      onClick={onClick}
      className="inline-flex h-9 shrink-0 items-center gap-1.5 rounded-control bg-accent-subtle px-3 text-sm font-semibold text-accent hover:bg-accent-subtle/70 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-focus"
    >
      <Icon size={16} strokeWidth={1.5} aria-hidden="true" />
      {label}
    </button>
  );
}

/** The one action on a row. It matches the next action in words. */
function rowPrimary(item: QueueRow): { label: string; icon: UiIconName } {
  const r = item.referral;
  if (item.step === 0 && r && canText(r)) return { label: 'Send SMS', icon: 'send' };
  return { label: 'Log call', icon: 'phone' };
}

function RowAction({ item, onPrimary }: { item: QueueRow; onPrimary: () => void }) {
  const primary = rowPrimary(item);
  return (
    <div className="flex items-center justify-end" onClick={(e) => e.stopPropagation()} onKeyDown={(e) => e.stopPropagation()}>
      <MintButton label={primary.label} icon={primary.icon} onClick={onPrimary} />
    </div>
  );
}

/** Phone card: the same information as the row, with the primary action full width at the bottom. */
function TodayCard({
  item,
  clinic,
  referrer,
  onOpen,
  onPrimary,
  now,
}: {
  item: QueueRow;
  clinic: string;
  referrer: string;
  onOpen: () => void;
  onPrimary: () => void;
  now: Date;
}) {
  const r = item.referral;
  const primary = rowPrimary(item);
  return (
    <div className="flex min-w-0 flex-col gap-3 p-4">
      <button type="button" onClick={onOpen} className="flex min-w-0 flex-col gap-2 text-left">
        <span className="flex items-start justify-between gap-2">
          <span className="flex min-w-0 flex-col">
            <span className="truncate font-semibold text-ink">{r ? `${r.patientLastName}, ${r.patientFirstName}` : 'Text not linked to a referral'}</span>
            {r ? (
              <span className="tabular truncate text-sm text-ink-muted">
                {r.referenceNumber} · {ageGroupLabel(r.ageGroup)} · {clinic || 'Clinic not set'}
              </span>
            ) : null}
          </span>
          <DuePill item={item} now={now} />
        </span>
        <span className="text-base text-ink">
          {item.action}
          {item.dueAt ? <span className="text-ink-muted"> · {shortDate(item.dueAt)}</span> : null}
        </span>
        <span className="flex flex-wrap items-center gap-2 text-sm text-ink-muted">
          {referrer ? <span className="truncate">{referrer}</span> : null}
          {r ? <span className="truncate">{sourceLabel(r.source)}</span> : null}
          {r ? <span className="tabular">{maskPhone(r.phone)}</span> : null}
        </span>
        <ProgressBar current={r?.currentStep ?? 0} />
      </button>
      {r && !(primary.label === 'Send SMS' && !canText(r)) ? (
        <Button variant="primary" icon={primary.icon} className="w-full" onClick={onPrimary}>
          {primary.label}
        </Button>
      ) : null}
    </div>
  );
}
