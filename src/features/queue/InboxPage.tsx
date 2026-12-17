import { useState } from 'react';
import { Link } from 'react-router-dom';
import type { ColumnDef } from '@tanstack/react-table';
import { digitsOnly, formatAuMobile, formatDateTime, isAuMobile, type SmsMessage } from '@/domain';
import type { SmsRow, SmsSortField } from '@/data/repository';
import { Button } from '@/components/ui/button';
import { Combobox, type ComboboxOption } from '@/components/ui/combobox';
import { Badge, SmsStatusBadge } from '@/components/ui/badges';
import { Dialog } from '@/components/ui/overlays';
import { Checkbox, Field, Input } from '@/components/ui/forms';
import { PageHeader } from '@/components/ui/page-header';
import { DataTable, sortOptions } from '@/components/ui/data-table';
import { MobileListControls } from '@/components/ui/list-controls';
import { EmptyState, Skeleton } from '@/components/ui/surfaces';
import { notifyError, notifySuccess } from '@/components/ui/toast';
import { ICONS } from '@/components/ui/icons';
import { useLinkInbound, useMarkSmsRead, useReferrals, useResendSms, useResolveSmsReview, useSmsMessages } from '@/data/hooks';
import { useServerList } from '@/data/use-server-list';
import { useSessionUser } from './queue-hooks';
import { BROWSER_TAB_STRIP, BROWSER_TAB_TRIGGER, Tabs, TabsList, TabsTrigger } from '@/components/ui/tabs';

type InboxTab = 'book' | 'other' | 'failed';

const EMPTY: Record<InboxTab, { icon: 'reply' | 'check'; title: string; description: string }> = {
  book: { icon: 'reply', title: 'No replies asking to book', description: 'Patient replies appear here. Replies asking to book are marked.' },
  other: { icon: 'reply', title: 'No other replies', description: 'Patient replies appear here. Replies asking to book are marked.' },
  failed: { icon: 'check', title: 'No failed texts', description: 'Texts that do not deliver appear here with the cause, so you can fix the number and resend.' },
};

/** Stops a click inside a row from also opening the row. Wraps every control that sits in a clickable row. */
const stop = (e: { stopPropagation: () => void }) => e.stopPropagation();

/** The referral number as the link to the referral. Following it marks the reply read, because the person is about to read it there. */
function ReferenceLink({ row }: { row: SmsRow }) {
  const markRead = useMarkSmsRead();
  if (!row.referralId || !row.referenceNumber) return <span className="text-ink-muted">Not linked</span>;
  return (
    <Link
      to={`/referrals/${row.referralId}`}
      className="tabular text-accent underline underline-offset-4"
      onClick={(e) => {
        e.stopPropagation();
        if (!row.readAt && row.direction === 'inbound') markRead.mutate([row.id]);
      }}
    >
      {row.referenceNumber}
    </Link>
  );
}

/** A reply's referral: the number as a link, or a button to link an unmatched reply. */
function ReplyReference({ row }: { row: SmsRow }) {
  const [linking, setLinking] = useState(false);
  if (row.referralId) return <ReferenceLink row={row} />;
  return (
    <span onClick={stop} onKeyDown={stop}>
      <Button variant="secondary" size="sm" icon="globe" onClick={() => setLinking(true)}>
        Link to referral
      </Button>
      <LinkReply message={row} open={linking} onOpenChange={setLinking} />
    </span>
  );
}

/** Marks a reply nobody has read yet: a dot before the name, and the name in bold. */
function UnreadName({ row }: { row: SmsRow }) {
  const name = row.patientName ?? null;
  return (
    <span className="flex min-w-0 items-center gap-2">
      {row.readAt ? null : <span role="img" aria-label="Unread" className="size-2 shrink-0 rounded-pill bg-accent" />}
      {name ? <span className={`truncate text-ink ${row.readAt ? '' : 'font-semibold'}`}>{name}</span> : <span className="truncate text-ink-muted">Not linked to a referral</span>}
    </span>
  );
}

function InboxCount({ n, tone }: { n: number; tone?: 'danger' }) {
  return <span className={`tabular ml-1 rounded-full px-2 text-xs font-semibold ${tone === 'danger' ? 'bg-danger-bg text-danger' : 'bg-panel text-ink'}`}>{n}</span>;
}

/* ---------- columns (module level: they hold no state, the actions call their own hooks) ---------- */

// Every data column declares its server sortField (DESIGN.md 10.3). The actions column is not data and does not sort.
const REPLY_COLUMNS: ColumnDef<SmsRow, unknown>[] = [
  {
    id: 'patient',
    header: 'Patient',
    size: 200,
    meta: { sortField: 'patient' satisfies SmsSortField },
    cell: ({ row }) => <UnreadName row={row.original} />,
  },
  {
    id: 'reply',
    header: 'Reply',
    meta: { sortField: 'body' satisfies SmsSortField },
    cell: ({ row }) => <span className={`block truncate text-ink ${row.original.readAt ? '' : 'font-semibold'}`}>&ldquo;{row.original.body}&rdquo;</span>,
  },
  {
    id: 'received',
    header: 'Received',
    size: 160,
    meta: { sortField: 'createdAt' satisfies SmsSortField },
    cell: ({ row }) => <span className="tabular whitespace-nowrap text-ink-muted">{formatDateTime(row.original.createdAt)}</span>,
  },
  {
    id: 'reference',
    header: 'Referral',
    size: 140,
    meta: { sortField: 'reference' satisfies SmsSortField },
    cell: ({ row }) => <ReplyReference row={row.original} />,
  },
  {
    id: 'status',
    header: 'Status',
    size: 130,
    // Every reply has the same message status, so there is nothing for the server to sort on. The link state is shown only.
    enableSorting: false,
    cell: ({ row }) => (row.original.referenceNumber ? <Badge tone="success" icon="check">Linked</Badge> : <Badge tone="neutral" icon="dot">Not linked</Badge>),
  },
  {
    id: 'actions',
    header: 'Actions',
    size: 150,
    enableSorting: false,
    cell: ({ row }) => <ReplyActions row={row.original} />,
  },
];

const FAILURE_COLUMNS: ColumnDef<SmsRow, unknown>[] = [
  {
    id: 'patient',
    header: 'Patient',
    size: 200,
    meta: { sortField: 'patient' satisfies SmsSortField },
    cell: ({ row }) => <span className="block truncate text-ink">{row.original.patientName ?? 'Not linked to a referral'}</span>,
  },
  {
    id: 'cause',
    header: 'Failure cause',
    // The server has no sort field for the failure text, so this column is not sortable.
    enableSorting: false,
    cell: ({ row }) => (
      <span className="flex min-w-0 items-center gap-1.5 text-danger">
        <ICONS.alert size={16} strokeWidth={1.5} aria-hidden="true" className="shrink-0" />
        <span className="truncate">{row.original.error ?? 'Not delivered'}</span>
      </span>
    ),
  },
  {
    id: 'sent',
    header: 'Sent',
    size: 160,
    meta: { sortField: 'createdAt' satisfies SmsSortField },
    cell: ({ row }) => <span className="tabular whitespace-nowrap text-ink-muted">{formatDateTime(row.original.createdAt)}</span>,
  },
  {
    id: 'reference',
    header: 'Referral',
    size: 140,
    meta: { sortField: 'reference' satisfies SmsSortField },
    cell: ({ row }) => <ReferenceLink row={row.original} />,
  },
  {
    id: 'status',
    header: 'Status',
    size: 130,
    meta: { sortField: 'status' satisfies SmsSortField },
    cell: () => <SmsStatusBadge status="failed" />,
  },
  {
    id: 'actions',
    header: 'Actions',
    size: 270,
    enableSorting: false,
    cell: ({ row }) => <FailureActions row={row.original} />,
  },
];

/**
 * Inbox: texts that need a person. Failed sends can be fixed and resent. Replies can be linked to a referral.
 * Each tab is its own server query (paged, sorted and filtered on the server). Its total is the tab count.
 * Every action is written to the audit log and shows in the referral timeline.
 */
export function InboxPage() {
  const [tab, setTab] = useState<InboxTab>('book');
  const [unreadOnly, setUnreadOnly] = useState(false);
  const [viewing, setViewing] = useState<SmsRow | null>(null);
  const markRead = useMarkSmsRead();

  const bookList = useServerList<SmsSortField, SmsRow>({ columns: REPLY_COLUMNS, initialSorting: [{ id: 'received', desc: true }], resetOn: [unreadOnly] });
  const otherList = useServerList<SmsSortField, SmsRow>({ columns: REPLY_COLUMNS, initialSorting: [{ id: 'received', desc: true }], resetOn: [unreadOnly] });
  const failedList = useServerList<SmsSortField, SmsRow>({ columns: FAILURE_COLUMNS, initialSorting: [{ id: 'sent', desc: true }] });

  const bookQ = useSmsMessages({ direction: 'inbound', needsReview: true, bookingRequest: true, unreadOnly: unreadOnly || undefined, orderBy: bookList.orderBy, offset: bookList.offset, limit: bookList.limit });
  const otherQ = useSmsMessages({ direction: 'inbound', needsReview: true, bookingRequest: false, unreadOnly: unreadOnly || undefined, orderBy: otherList.orderBy, offset: otherList.offset, limit: otherList.limit });
  const failedQ = useSmsMessages({ direction: 'outbound', statuses: ['failed'], needsReview: true, orderBy: failedList.orderBy, offset: failedList.offset, limit: failedList.limit });

  const counts = { book: bookQ.data?.total ?? 0, other: otherQ.data?.total ?? 0, failed: failedQ.data?.total ?? 0 };
  const replyCount = counts.book + counts.other;
  const loading = bookQ.isPending || otherQ.isPending || failedQ.isPending;
  const failed = bookQ.isError || otherQ.isError || failedQ.isError;
  // With the unread filter on, keep the tabs and the filter visible even when no unread reply is left.
  const anything = counts.book + counts.other + counts.failed > 0 || unreadOnly;

  const current = tab === 'book' ? bookList : tab === 'other' ? otherList : failedList;
  const activeQ = tab === 'book' ? bookQ : tab === 'other' ? otherQ : failedQ;
  const columns = tab === 'failed' ? FAILURE_COLUMNS : REPLY_COLUMNS;
  // Selecting a reply opens it and flags it read for everyone. The live row wins so a link made in the dialog shows at once.
  const openReply = (row: SmsRow) => {
    setViewing(row);
    if (!row.readAt) markRead.mutate([row.id]);
  };
  const shown = viewing ? ([...(bookQ.data?.items ?? []), ...(otherQ.data?.items ?? [])].find((r) => r.id === viewing.id) ?? viewing) : null;
  const options = sortOptions(columns);

  return (
    <div className="flex min-w-0 flex-col gap-5 pb-4">
      <PageHeader
        title="Inbox"
        description={
          !anything && !loading
            ? 'Nothing needs a person right now.'
            : `${counts.failed} ${counts.failed === 1 ? 'text' : 'texts'} not delivered, ${replyCount} ${replyCount === 1 ? 'reply' : 'replies'} to review.`
        }
      />

      {loading ? (
        <div className="flex flex-col gap-3" aria-busy="true" aria-label="Loading inbox">
          <Skeleton className="h-28 w-full" />
          <Skeleton className="h-28 w-full" />
        </div>
      ) : failed ? (
        <EmptyState
          icon="alert"
          title="The inbox could not be loaded"
          description="Check the connection, then try again."
          action={
            <Button
              variant="secondary"
              onClick={() => {
                void bookQ.refetch();
                void otherQ.refetch();
                void failedQ.refetch();
              }}
            >
              Try again
            </Button>
          }
        />
      ) : !anything ? (
        <EmptyState icon="inbox" title="The inbox is clear" description="Texts that fail to deliver and replies from patients land here." />
      ) : (
        <>
          {/* Phone: sort only. Unread only sits on the tab row, so the Filter button is not shown. */}
          <MobileListControls
            itemNoun={activeQ.data?.total === 1 ? 'item' : 'items'}
            resultCount={activeQ.data?.total ?? 0}
            groups={[]}
            sortOptions={options}
            sorting={current.sorting}
            onSortingChange={current.setSorting}
          />

          {/* Browser style tabs, with Unread only on the same row. Tabs stay visible on phones: they are navigation. */}
          <Tabs value={tab} onValueChange={(v) => setTab(v as InboxTab)} className="-mb-5 flex flex-col">
            <div className="flex items-end gap-3 shadow-[inset_0_-1px_0_var(--color-line)]">
              <TabsList aria-label="Inbox sections" className={`${BROWSER_TAB_STRIP} min-w-0 flex-1 shadow-none`}>
                <TabsTrigger value="book" className={BROWSER_TAB_TRIGGER}>
                  Replies to book <InboxCount n={counts.book} />
                </TabsTrigger>
                <TabsTrigger value="other" className={BROWSER_TAB_TRIGGER}>
                  Other replies <InboxCount n={counts.other} />
                </TabsTrigger>
                <TabsTrigger value="failed" className={BROWSER_TAB_TRIGGER}>
                  Failed texts <InboxCount n={counts.failed} tone="danger" />
                </TabsTrigger>
              </TabsList>
              {tab !== 'failed' ? (
                <div className="shrink-0 pb-2 pr-1">
                  <Checkbox checked={unreadOnly} onCheckedChange={setUnreadOnly} label="Unread only" />
                </div>
              ) : null}
            </div>
          </Tabs>

          <div className="flex min-h-[18rem] flex-col overflow-hidden rounded-b-panel border border-t-0 border-line bg-surface shadow-card">
            <DataTable<SmsRow>
              key={tab}
              caption={tab === 'failed' ? 'Failed texts' : tab === 'book' ? 'Replies to book' : 'Other replies'}
              data={activeQ.data?.items ?? []}
              columns={columns}
              getRowId={(row) => row.id}
              loading={activeQ.isPending}
              sorting={current.sorting}
              onSortingChange={current.setSorting}
              pagination={current.pagination(activeQ.data?.total ?? 0)}
              itemNoun={tab === 'failed' ? 'texts' : 'replies'}
              emptyState={<EmptyState icon={EMPTY[tab].icon} title={EMPTY[tab].title} description={EMPTY[tab].description} />}
              onRowActivate={tab === 'failed' ? undefined : openReply}
              renderCard={(row) => (tab === 'failed' ? <FailureCard row={row} /> : <ReplyCard row={row} />)}
              className="min-h-[18rem]"
            />
          </div>
          <ReplyDialog row={shown} onClose={() => setViewing(null)} />
        </>
      )}
    </div>
  );
}

/* ---------- row actions: shared by the table cell and the phone card, so the primary action stays reachable ---------- */

function useDealtWith(messageId: string, onDone?: () => void) {
  const user = useSessionUser();
  const resolve = useResolveSmsReview();
  return () => {
    if (!user) return;
    resolve.mutate(
      { messageId, actorId: user.id },
      {
        onSuccess: () => {
          notifySuccess('Marked as completed');
          onDone?.();
        },
        onError: (e) => notifyError(e.message),
      },
    );
  };
}

function FailureActions({ row }: { row: SmsRow }) {
  const [open, setOpen] = useState(false);
  const dealtWith = useDealtWith(row.id);
  return (
    <div className="flex flex-wrap gap-2">
      <Button variant="primary" size="sm" icon="send" onClick={() => setOpen(true)}>
        Fix number and resend
      </Button>
      <Button variant="ghost" size="sm" onClick={dealtWith}>
        Mark completed
      </Button>
      <FixAndResend message={row} open={open} onOpenChange={setOpen} />
    </div>
  );
}

/** The one action on a reply. The reply itself and its referral are read from the row, so nothing else is needed here. */
function ReplyActions({ row }: { row: SmsRow }) {
  const dealtWith = useDealtWith(row.id);
  return (
    <span onClick={stop} onKeyDown={stop}>
      <Button variant="secondary" size="sm" icon="check" onClick={dealtWith}>
        Mark completed
      </Button>
    </span>
  );
}

/** The full reply in a dialog. Opening it marks the reply read (the page does that when the row is selected). */
function ReplyDialog({ row, onClose }: { row: SmsRow | null; onClose: () => void }) {
  const dealtWith = useDealtWith(row?.id ?? '', onClose);
  return (
    <Dialog
      open={!!row}
      onOpenChange={(o) => !o && onClose()}
      title={row?.patientName ?? 'Reply from an unlinked number'}
      description={row ? `Received ${formatDateTime(row.createdAt)}${row.fromPhone ? ` from ${formatAuMobile(row.fromPhone)}` : ''}` : undefined}
      footer={
        <>
          <Button variant="secondary" onClick={onClose}>
            Close
          </Button>
          <Button variant="primary" icon="check" onClick={dealtWith}>
            Mark completed
          </Button>
        </>
      }
    >
      {row ? (
        <div className="flex flex-col gap-3">
          <div className="flex flex-wrap items-center gap-3 text-base text-ink-muted">
            <span className="flex items-center gap-2">
              Referral <ReplyReference row={row} />
            </span>
            {row.bookingRequest ? <Badge tone="accent" icon="reply">Asks to book</Badge> : null}
          </div>
          <p className="whitespace-pre-line rounded-control bg-canvas p-3 text-base text-ink">&ldquo;{row.body}&rdquo;</p>
        </div>
      ) : null}
    </Dialog>
  );
}

function FailureCard({ row }: { row: SmsRow }) {
  return (
    <div className="flex min-w-0 flex-col gap-3 p-4">
      <div className="flex min-w-0 items-start justify-between gap-3">
        <span className="min-w-0 truncate font-semibold text-ink">{row.patientName ?? 'Not linked to a referral'}</span>
        <SmsStatusBadge status="failed" />
      </div>
      <p className="flex items-center gap-1.5 text-base text-danger">
        <ICONS.alert size={16} strokeWidth={1.5} aria-hidden="true" />
        {row.error ?? 'Not delivered'}
      </p>
      <p className="text-sm text-ink-muted">
        To <span className="tabular">{row.toPhone ? formatAuMobile(row.toPhone) : 'no number'}</span> · {formatDateTime(row.createdAt)}
      </p>
      <p className="whitespace-pre-line rounded-control bg-canvas p-3 text-base text-ink-muted">{row.body}</p>
      <FailureActions row={row} />
    </div>
  );
}

function ReplyCard({ row }: { row: SmsRow }) {
  return (
    <div className="flex min-w-0 flex-col gap-3 p-4">
      <div className="flex min-w-0 items-start justify-between gap-2">
        <UnreadName row={row} />
        {row.bookingRequest ? <Badge tone="accent" icon="reply">Asks to book</Badge> : null}
      </div>
      <p className="text-sm text-ink-muted">Received {formatDateTime(row.createdAt)}</p>
      <p className="whitespace-pre-line rounded-control bg-canvas p-3 text-base text-ink">&ldquo;{row.body}&rdquo;</p>
      <div className="flex flex-wrap items-center justify-between gap-2">
        <ReplyReference row={row} />
        <ReplyActions row={row} />
      </div>
    </div>
  );
}

function FixAndResend({ message, open, onOpenChange }: { message: SmsMessage; open: boolean; onOpenChange: (open: boolean) => void }) {
  const user = useSessionUser();
  const resend = useResendSms();
  const [phone, setPhone] = useState(message.toPhone ? formatAuMobile(message.toPhone) : '');
  const [error, setError] = useState<string | undefined>();

  const submit = async () => {
    const digits = digitsOnly(phone);
    if (!digits || !isAuMobile(digits)) {
      setError('Enter an Australian mobile number, starting 04 and 10 digits long, for example 0412 345 678.');
      document.getElementById('fix-phone')?.focus();
      return;
    }
    if (!user) return;
    try {
      const result = await resend.mutateAsync({ messageId: message.id, correctedPhone: digits, actorId: user.id });
      if (result.status === 'failed') {
        setError(result.error ?? 'The text failed again. Check the number.');
        return;
      }
      notifySuccess('Text queued again. Delivery shows in the referral timeline.');
      onOpenChange(false);
    } catch (err) {
      notifyError(err instanceof Error ? err.message : 'The text could not be resent.');
    }
  };

  return (
    <Dialog
      open={open}
      onOpenChange={onOpenChange}
      title="Fix number and resend"
      description="The corrected number is saved on this text and the same message is queued again."
      footer={
        <>
          <Button variant="secondary" onClick={() => onOpenChange(false)}>
            Cancel
          </Button>
          <Button variant="primary" icon="send" loading={resend.isPending} onClick={() => void submit()}>
            Resend text
          </Button>
        </>
      }
    >
      <div className="flex flex-col gap-4">
        <Field label="Mobile number" error={error} hint="Check it in Edge or ask the patient." required>
          <Input id="fix-phone" inputMode="tel" autoComplete="tel" value={phone} onChange={(e) => setPhone(e.target.value)} aria-invalid={!!error} />
        </Field>
        <p className="whitespace-pre-line rounded-control bg-canvas p-3 text-base text-ink-muted">{message.body}</p>
      </div>
    </Dialog>
  );
}

/**
 * Link an inbound reply to a referral. The referral search is server side and limited to 20 matches, so the dialog
 * never loads the whole referral list.
 */
function LinkReply({ message, open, onOpenChange }: { message: SmsMessage; open: boolean; onOpenChange: (open: boolean) => void }) {
  const user = useSessionUser();
  const link = useLinkInbound();
  const [search, setSearch] = useState('');
  const [chosen, setChosen] = useState<string | null>(null);
  const found = useReferrals({ search: search.trim().length >= 2 ? search.trim() : undefined, limit: 20 });
  const options: ComboboxOption<string>[] = (found.data?.items ?? []).map((r) => ({
    value: r.id,
    label: `${r.patientFirstName} ${r.patientLastName}`.trim(),
    description: r.referenceNumber,
  }));

  const confirmLink = () => {
    if (!chosen || !user) return;
    link.mutate(
      { messageId: message.id, referralId: chosen, actorId: user.id },
      {
        onSuccess: () => {
          notifySuccess('Reply linked to the referral');
          onOpenChange(false);
        },
        onError: (e) => notifyError(e.message),
      },
    );
  };

  return (
    <Dialog
      open={open}
      onOpenChange={onOpenChange}
      title="Link reply to a referral"
      description="Find the referral this reply belongs to. The link shows in the referral timeline."
      footer={
        <>
          <Button variant="secondary" onClick={() => onOpenChange(false)}>
            Cancel
          </Button>
          <Button variant="primary" icon="check" disabled={!chosen} loading={link.isPending} onClick={confirmLink}>
            Link reply
          </Button>
        </>
      }
    >
      <div className="flex flex-col gap-4">
        <Combobox<string>
          label="Find referral"
          value={chosen}
          selectedLabel={options.find((o) => o.value === chosen)?.label ?? ''}
          placeholder="Type two letters or a reference"
          options={options}
          loading={found.isFetching}
          onInputChange={setSearch}
          onChange={(v) => setChosen(v)}
        />
        <p className="whitespace-pre-line rounded-control bg-canvas p-3 text-base text-ink">&ldquo;{message.body}&rdquo;</p>
      </div>
    </Dialog>
  );
}
