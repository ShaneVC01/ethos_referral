import { useEffect, useRef, useState } from 'react';
import { Link, useNavigate } from 'react-router-dom';
import {
  CLOSED_REASON_LABELS,
  DEFAULT_CADENCE,
  NOTICE_KIND_LABELS,
  OUTCOME_META,
  SOURCE_META,
  formatDate,
  formatDateTime,
  nextAction,
  type ReferralFlags,
} from '@/domain';
import type { TodayItem } from './queue-model';
import { cn } from '@/lib/utils';
import { Button, IconButton } from '@/components/ui/button';
import { Checkbox, Field, Textarea } from '@/components/ui/forms';
import { Badge, SmsStatusBadge, StatusBadge } from '@/components/ui/badges';
import { Dialog } from '@/components/ui/overlays';
import { BROWSER_TAB_PANEL, BROWSER_TAB_STRIP, BROWSER_TAB_TRIGGER, Tabs, TabsContent, TabsList, TabsTrigger } from '@/components/ui/tabs';
import { Panel, EmptyState, Skeleton } from '@/components/ui/surfaces';
import { Timeline, type TimelineItem } from '@/components/ui/timeline';
import { notifyError, notifySuccess, showUndoToast } from '@/components/ui/toast';
import { ICONS } from '@/components/ui/icons';
import {
  useAddAttachment,
  useAttachmentLink,
  useAttachments,
  useAudit,
  useChangeStatus,
  useContacts,
  useDeleteReferral,
  useNow,
  useReferral,
  useReferralNotices,
  useRemoveAttachment,
  useSettings,
  useMarkSmsRead,
  useSmsMessages,
  useUpdateReferral,
} from '@/data/hooks';
import { useNames, useReferralDuplicates, useSessionUser, isTyping } from './queue-hooks';
import { canText, isOpenReferral, ageGroupLabel, sourceLabel, receivedDate, clinicDay } from './queue-model';
import { LogOutcomeSheet } from './LogOutcomeSheet';
import { ContactStepper } from './ContactStepper';
import { SmsComposerDialog } from './SmsComposerDialog';
import { BookedDialog, ReasonDialog, type ReasonKind } from './StatusDialogs';
import { LanguageDialog } from './LanguageDialog';
import { UrgentDialog } from './UrgentDialog';
import { PatientDetailsPanel } from './PatientDetailsPanel';
import { OwnerControl } from './OwnerControl';
import { ReferrerPanel } from './ReferrerPanel';
import { MAX_FILE_BYTES } from '../intake/intakeFiles';

type DialogKind = 'log' | 'sms' | 'booked' | 'reopen' | 'urgent' | 'language' | 'delete' | ReasonKind | null;

const FLAG_LABELS: Array<{ key: keyof ReferralFlags; label: string }> = [
  { key: 'urgent', label: 'Urgent' },
  { key: 'existingPatient', label: 'Existing patient' },
  { key: 'sibling', label: 'Sibling' },
  { key: 'hcf', label: 'HCF, do not call' },
  { key: 'languageSupport', label: 'Language support' },
  { key: 'femaleOrthoRequested', label: 'Female orthodontist requested' },
];

export interface ReferralDetailViewProps {
  id: string;
  /** Phone or drawer use: shows a back link to the list. */
  backTo?: string;
  /** Today items are shown on the same screen when this is set, so the header can say why it is here. */
  focusItem?: TodayItem | null;
  /** page: header, then a two-column body at desktop widths. drawer: everything in one column. */
  variant?: 'page' | 'drawer';
  /** Opens an inline editor on load: 'phone' from the row menu. */
  editField?: string | null;
  /** Called after the referral is deleted. Without it the view goes back to backTo. */
  onDeleted?: () => void;
}

/**
 * The referral record. Used by the full page and by the drawer on the work screens.
 * Patient identity is in the header on every screen, so every action is taken against a confirmed patient.
 */
export function ReferralDetailView({ id, backTo = '/referrals', variant = 'page', editField = null, onDeleted }: ReferralDetailViewProps) {
  const navigate = useNavigate();
  const user = useSessionUser();
  const now = useNow();
  const referral = useReferral(id);
  const contacts = useContacts(id);
  const texts = useSmsMessages({ referralId: id, limit: 200 });
  const markRead = useMarkSmsRead();
  const auditAll = useAudit();
  const attachments = useAttachments(id);
  const notices = useReferralNotices(id);
  const settings = useSettings();
  // Possible duplicates come from the server, for this patient only (not from a list of all referrals).
  const duplicates = useReferralDuplicates(id);
  const names = useNames();
  const updateReferral = useUpdateReferral();
  const changeStatus = useChangeStatus();
  const deleteReferral = useDeleteReferral();
  const addAttachment = useAddAttachment();
  const attachmentLink = useAttachmentLink();
  const removeAttachment = useRemoveAttachment();
  const fileInput = useRef<HTMLInputElement>(null);
  const [dialog, setDialog] = useState<DialogKind>(null);
  const [logStep, setLogStep] = useState<number | undefined>();
  const openSms = () => setDialog('sms');
  const openLog = (step?: number) => {
    setLogStep(step);
    setDialog('log');
  };
  const [tab, setTab] = useState<string>('overview');
  const [reopenReason, setReopenReason] = useState('');
  const [reopenError, setReopenError] = useState<string | undefined>();
  // Counts phone edit requests. Bumping it opens the phone editor (the "e" key, or the row menu's Edit phone).
  const [phoneSignal, setPhoneSignal] = useState(0);

  const r = referral.data;
  const cadence = settings.data?.cadence ?? DEFAULT_CADENCE;
  const open = r ? isOpenReferral(r) : false;
  const canLog = !!r && open;
  const dups = r ? (duplicates.data ?? []) : [];
  // A booked referral is a record of a real booking, so it can never be deleted.
  const canDelete = !!r && r.status !== 'booked' && r.closedReason !== 'booked';

  // A phone edit request from the row menu (or a URL with edit=phone) opens the phone editor once per request.
  useEffect(() => {
    if (editField === 'phone') setPhoneSignal((n) => n + 1);
  }, [editField]);

  // "e" opens the phone editor from anywhere on the record, unless the user is typing or a dialog is open.
  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if (e.key !== 'e' || e.ctrlKey || e.metaKey || e.altKey || isTyping(e.target) || dialog) return;
      e.preventDefault();
      setPhoneSignal((n) => n + 1);
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [dialog]);

  // "l" opens the log outcome sheet from anywhere on the record, unless the user is typing or a dialog is open.
  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if (e.key !== 'l' || e.ctrlKey || e.metaKey || e.altKey || isTyping(e.target) || dialog) return;
      // The shortcut logs the next call. When the next action is the SMS there is no call to log.
      const na = canLog && r ? nextAction(r, cadence, new Date()) : null;
      if (na && na.step >= 1) {
        e.preventDefault();
        setLogStep(na.step);
        setDialog('log');
      }
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [canLog, dialog, r, cadence]);

  // Opening the Messages tab reads this referral's replies. The first reader flags them read for everyone.
  const unreadIds = (texts.data?.items ?? []).filter((m) => m.direction === 'inbound' && !m.readAt).map((m) => m.id);
  const unreadKey = unreadIds.join(',');
  const markReadMutate = markRead.mutate;
  useEffect(() => {
    if (tab === 'messages' && unreadKey) markReadMutate(unreadKey.split(','));
  }, [tab, unreadKey, markReadMutate]);

  if (referral.isPending) {
    return (
      <div className="flex flex-col gap-4" aria-busy="true" aria-label="Loading referral">
        <Skeleton className="h-8 w-64" />
        <Skeleton className="h-12 w-full" />
        <Skeleton className="h-40 w-full" />
      </div>
    );
  }
  if (referral.isError) {
    return <EmptyState icon="alert" title="This referral could not be loaded" description="Check the connection, then try again." action={<Button variant="secondary" onClick={() => void referral.refetch()}>Try again</Button>} />;
  }
  if (!r) {
    return <EmptyState icon="file" title="This referral could not be found" description="It may have been removed by an import rollback." action={<Link to={backTo} className="text-accent underline underline-offset-4">Back to referrals</Link>} />;
  }

  const next = nextAction(r, cadence, now);
  const timeline = buildTimeline(r.id, contacts.data ?? [], texts.data?.items ?? [], auditAll.data ?? [], cadence.steps, names.staff);
  const messageItems = timeline.filter((i) => String(i.id).startsWith('sms-'));
  const clinicName = names.clinic(r.preferredClinicId);
  const closeEntry = (auditAll.data ?? []).find((a) => a.entityId === r.id && a.entityType === 'referral' && a.action === 'status_change');
  const closedBy = closeEntry?.actorName ?? '';
  const dob = r.dob ? formatDate(r.dob) : 'Not set';

  const toCallUs = async () => {
    if (!user) return;
    const previous = r.status;
    try {
      await changeStatus.mutateAsync({ id: r.id, input: { status: 'to_call_us' }, actorId: user.id });
      showUndoToast('Marked to call us', () => changeStatus.mutateAsync({ id: r.id, input: { status: previous }, actorId: user.id }).then(() => undefined));
    } catch (error) {
      notifyError(error instanceof Error ? error.message : 'The status could not be changed.');
    }
  };

  const reopen = async () => {
    if (!user) return;
    if (!reopenReason.trim()) {
      setReopenError('Add a reason for reopening this referral.');
      return;
    }
    try {
      await changeStatus.mutateAsync({ id: r.id, input: { status: 'contacting', reason: reopenReason.trim() }, actorId: user.id });
      notifySuccess('Referral reopened');
      setDialog(null);
      setReopenReason('');
      setReopenError(undefined);
    } catch (error) {
      notifyError(error instanceof Error ? error.message : 'The referral could not be reopened.');
    }
  };

  const remove = async () => {
    if (!user) return;
    try {
      await deleteReferral.mutateAsync({ id: r.id, actorId: user.id });
      notifySuccess(`Referral ${r.referenceNumber} deleted`);
      setDialog(null);
      if (onDeleted) onDeleted();
      else navigate(backTo || '/referrals');
    } catch (error) {
      notifyError(error instanceof Error ? error.message : 'The referral could not be deleted.');
    }
  };

  const toggleFlag = (key: keyof ReferralFlags, value: boolean) => {
    if (!user) return;
    // The urgent flag always needs a reason, so it opens a dialog instead of toggling here.
    if (key === 'urgent') return setDialog('urgent');
    // Language support always records the language, so it opens a dialog too.
    if (key === 'languageSupport') return setDialog('language');
    updateReferral.mutate({ id: r.id, patch: { flags: { ...r.flags, [key]: value } }, actorId: user.id });
  };

  const onPickFile = (file: File | undefined) => {
    if (!file || !user) return;
    if (file.size > MAX_FILE_BYTES) {
      notifyError('This file is over 50 MB. Choose a smaller file.');
      return;
    }
    addAttachment.mutate(
      { referralId: r.id, file: { fileName: file.name, sizeBytes: file.size, mimeType: file.type || 'application/octet-stream', storagePath: `attachments/${r.id}/${file.name}`, file }, actorId: user.id },
      { onSuccess: () => notifySuccess('Attachment added'), onError: (e) => notifyError(e.message) },
    );
  };

  const isPage = variant === 'page';
  const flagsContent = (
    <div className="grid gap-x-6 gap-y-3 md:grid-cols-2">
      {FLAG_LABELS.map((flag) => (
        <div key={flag.key} className="flex flex-col gap-1">
          <Checkbox id={`flag-${flag.key}`} checked={r.flags[flag.key]} onCheckedChange={(v) => toggleFlag(flag.key, v)} label={flag.label} disabled={updateReferral.isPending} />
          {flag.key === 'urgent' && r.flags.urgent && r.urgentReason ? <p className="pl-7 text-sm text-ink-muted">Reason: {r.urgentReason}</p> : null}
          {flag.key === 'languageSupport' && r.flags.languageSupport ? (
            <p className="pl-7 text-sm text-ink-muted">
              Language: {r.languageNote || 'not recorded'}{' '}
              <button type="button" className="ml-1 text-ink underline underline-offset-2" onClick={() => setDialog('language')}>
                Change
              </button>
            </p>
          ) : null}
        </div>
      ))}
    </div>
  );

  const detailsCard = (
    <PatientDetailsPanel referral={r} flagsSlot={flagsContent} phoneSignal={phoneSignal} />
  );

  const deleteButton = canDelete ? (
    <Button size="sm" variant="danger" icon="trash" onClick={() => setDialog('delete')}>
      Delete referral
    </Button>
  ) : null;

  // The outcome buttons. The drawer and the other tabs pin them to the bottom. The full page Overview tab shows them
  // in the right column above the referrer, where they stay in reach.
  const outcomeButtons = (stacked: boolean) => {
    const btn = stacked ? 'w-full justify-start' : undefined;
    return (
      <div className={cn(stacked ? 'flex flex-col gap-2' : 'flex flex-wrap items-center gap-2')}>
        {stacked ? null : <span className="text-sm text-ink-muted">Outcome:</span>}
        <Button size="sm" variant="secondary" icon="check" className={btn} onClick={() => setDialog('booked')}>
          Appointment booked
        </Button>
        <Button size="sm" variant="secondary" icon="phone" className={btn} loading={changeStatus.isPending} onClick={() => void toCallUs()}>
          To call us
        </Button>
        <Button size="sm" variant="secondary" icon="x" className={btn} onClick={() => setDialog('declined')}>
          Declined
        </Button>
        <Button size="sm" variant="secondary" icon="reply" className={btn} onClick={() => setDialog('return')}>
          Return to referrer
        </Button>
        <Button size="sm" variant="secondary" icon="ban" className={cn('border-danger text-danger hover:bg-danger-bg', btn)} onClick={() => setDialog('do_not_contact')}>
          Do not contact
        </Button>
        {deleteButton ? <div className={stacked ? 'mt-1 border-t border-line-subtle pt-3' : undefined}>{deleteButton}</div> : null}
      </div>
    );
  };

  const outcomePanel = open ? (
    <Panel title="Referral outcome" description="Close this referral or hand the patient back.">
      <div role="group" aria-label="Referral outcomes">
        {outcomeButtons(true)}
      </div>
    </Panel>
  ) : null;

  const actionBar =
    open && !(isPage && tab === 'overview') ? (
      <div
        role="group"
        aria-label="Referral outcomes"
        className={cn(
          'sticky bottom-0 z-10 flex flex-col gap-2 border-line bg-surface py-3',
          isPage ? 'rounded-panel border px-4 shadow-card' : '-mx-5 -mb-4 border-t px-5',
        )}
      >
        {outcomeButtons(false)}
      </div>
    ) : null;

  return (
    <div className="flex min-w-0 flex-col gap-5 pb-4">
      {backTo && !isPage ? (
        <Link to={backTo} className="inline-flex w-fit items-center gap-1 text-sm text-ink-muted hover:text-ink">
          <ICONS.back size={16} strokeWidth={1.5} aria-hidden="true" />
          Back to referrals
        </Link>
      ) : null}

      {/* Header: name as the title, sub-line, status pills, and the actions on the right. */}
      <header className={cn('flex min-w-0 flex-col gap-3', isPage && 'lg:flex-row lg:items-start lg:justify-between')}>
        <div className="flex min-w-0 flex-col gap-2">
          <div className="flex flex-wrap items-center gap-x-3 gap-y-1">
            <h1 className={cn('font-semibold text-ink', isPage ? 'text-xl' : 'text-lg')}>
              {r.patientFirstName} {r.patientLastName}
            </h1>
            {open && !canText(r) ? (
              <Badge tone="danger" icon="alert">
                No phone number to receive SMS specified
              </Badge>
            ) : null}
          </div>
          <p className="text-base text-ink-muted">
            <span className="tabular">{r.referenceNumber}</span> · {r.ageGroup ? ageGroupLabel(r.ageGroup) : 'Age not set'} · {clinicName || 'Clinic not set'} · DOB <span className="tabular">{dob}</span>
          </p>
          <div className="flex flex-wrap items-center gap-2">
            <StatusBadge status={r.status} />
            {open && next ? (
              <Badge tone={next.overdue ? 'danger' : 'neutral'} icon={next.overdue ? 'alert' : 'clock'}>
                {next.label}
              </Badge>
            ) : null}
            <Badge tone="neutral" icon={SOURCE_META[r.source].icon}>
              {sourceLabel(r.source)}
            </Badge>
            {dups.length > 0 ? (
              <Badge tone="warning" icon="alert">
                Possible duplicate or sibling
              </Badge>
            ) : null}
            <span className="text-sm text-ink-muted">Received {receivedDate(r)}</span>
          </div>
          {isPage ? null : <OwnerControl referralId={r.id} ownerId={r.ownerId} editable={open} variant="inline" />}
        </div>

      </header>

      {/* Closed banner: says what happened, by whom, and offers one action. Action buttons that no longer apply are not shown. */}
      {r.closedReason ? (
        <div role="status" className="flex flex-col gap-3 rounded-panel border border-line bg-panel p-4 sm:flex-row sm:items-center sm:justify-between">
          <div className="flex items-start gap-3">
            <ICONS.info size={20} strokeWidth={1.5} aria-hidden="true" className="mt-0.5 shrink-0 text-ink-muted" />
            <p className="text-base text-ink">
              <span className="font-semibold">Closed: {CLOSED_REASON_LABELS[r.closedReason]}</span>
              {r.closedAt ? ` on ${formatDate(clinicDay(r.closedAt))}` : ''}
              {closedBy ? ` by ${closedBy}` : ''}
              {r.closedReason === 'booked' && r.edgePatientId ? `, Edge ID ${r.edgePatientId}` : ''}
            </p>
          </div>
          <div className="flex flex-wrap items-center gap-2">
            <Button variant="secondary" icon="reply" onClick={() => setDialog('reopen')}>
              Reopen
            </Button>
            {deleteButton}
          </div>
        </div>
      ) : null}


      <Tabs value={tab} onValueChange={setTab} className="flex min-w-0 flex-col">
        <TabsList aria-label="Referral sections" className={BROWSER_TAB_STRIP}>
          <TabsTrigger value="overview" className={BROWSER_TAB_TRIGGER}>Overview</TabsTrigger>
          <TabsTrigger value="messages" className={BROWSER_TAB_TRIGGER}>Messages</TabsTrigger>
          <TabsTrigger value="referrer" className={BROWSER_TAB_TRIGGER}>Referrer notices</TabsTrigger>
          <TabsTrigger value="attachments" className={BROWSER_TAB_TRIGGER}>Attachments</TabsTrigger>
          <TabsTrigger value="timeline" className={BROWSER_TAB_TRIGGER}>Audit</TabsTrigger>
        </TabsList>

        <TabsContent value="overview" className={BROWSER_TAB_PANEL}>
          <div className={cn('grid min-w-0 gap-5', isPage && 'lg:grid-cols-[minmax(0,2fr)_minmax(0,1fr)]')}>
            <div className="flex min-w-0 flex-col gap-5">
              <ContactStepper
                referral={r}
                cadence={cadence}
                contacts={contacts.data ?? []}
                texts={texts.data?.items ?? []}
                staffName={names.staff}
                canLog={canLog}
                next={next}
                now={now}
                onLog={openLog}
                onSend={openSms}
              />
              {detailsCard}
            </div>
            <div className="flex min-w-0 flex-col gap-5">
              {isPage ? outcomePanel : null}
              <ReferrerPanel referral={r} />
              {isPage ? <OwnerControl referralId={r.id} ownerId={r.ownerId} editable={open} variant="panel" /> : null}
            </div>
          </div>
        </TabsContent>

        <TabsContent value="timeline" className={BROWSER_TAB_PANEL}>
          <Panel title="Audit trail" description="Newest first. Every entry shows who and when.">
            <Timeline items={timeline} emptyText="Nothing logged yet. Texts and calls appear here as they happen." />
          </Panel>
        </TabsContent>

        <TabsContent value="messages" className={BROWSER_TAB_PANEL}>
          <Panel title="Texts" description="Texts out and replies in, newest first.">
            <Timeline items={messageItems} emptyText="No texts yet. Send a Coax text to start the conversation." />
          </Panel>
        </TabsContent>

        <TabsContent value="referrer" className={cn(BROWSER_TAB_PANEL, 'flex flex-col gap-5')}>
          <Panel title="Referrer notices" description="Letters and emails to the referrer for this referral. Send them from Referrer notices.">
            {notices.isPending ? (
              <Skeleton className="h-10 w-full" />
            ) : (notices.data ?? []).length === 0 ? (
              <p className="text-base text-ink-muted">No notices for this referral yet.</p>
            ) : (
              <ul className="flex flex-col gap-3">
                {(notices.data ?? []).map((n) => (
                  <li key={n.id} className="flex flex-col gap-0.5 text-base">
                    <span className="text-ink">
                      {NOTICE_KIND_LABELS[n.kind]} · <span className="text-ink-muted">{n.status === 'sent' ? 'Sent' : n.status === 'dismissed' ? 'Dismissed' : 'Not sent yet'}</span>
                    </span>
                    <span className="text-sm text-ink-muted">
                      Created {formatDateTime(n.createdAt)}
                      {n.sentAt ? `, sent ${formatDateTime(n.sentAt)} by ${names.staff(n.sentBy ?? null) || 'staff'}` : ''}
                    </span>
                  </li>
                ))}
              </ul>
            )}
          </Panel>
          {dups.length > 0 ? (
            <Panel title="Possible duplicate or sibling" description="Shares a phone number, or a surname and address, with another referral. Check before acting.">
              <ul className="flex flex-col gap-2">
                {dups.map((d) => (
                  <li key={d.id} className="flex items-center justify-between gap-2 text-base">
                    <Link to={`/referrals/${d.id}`} className="tabular text-accent underline underline-offset-4">
                      {d.referenceNumber}
                    </Link>
                    <StatusBadge status={d.status} />
                  </li>
                ))}
              </ul>
            </Panel>
          ) : null}
        </TabsContent>

        <TabsContent value="attachments" className={cn(BROWSER_TAB_PANEL, 'flex flex-col gap-5')}>
          <Panel
            title="Attachments"
            actions={
              <>
                <input
                  ref={fileInput}
                  type="file"
                  className="sr-only"
                  tabIndex={-1}
                  aria-hidden="true"
                  onChange={(e) => {
                    onPickFile(e.target.files?.[0]);
                    e.target.value = '';
                  }}
                />
                <Button variant="secondary" size="sm" icon="upload" loading={addAttachment.isPending} onClick={() => fileInput.current?.click()}>
                  Add file
                </Button>
              </>
            }
          >
            {attachments.isPending ? (
              <Skeleton className="h-10 w-full" />
            ) : (attachments.data ?? []).length === 0 ? (
              <p className="text-base text-ink-muted">No files yet. Files up to 50 MB can be added.</p>
            ) : (
              <ul className="flex flex-col gap-2">
                {(attachments.data ?? []).map((a) => (
                  <li key={a.id} className="flex items-center justify-between gap-2 text-base">
                    <button
                      type="button"
                      className="min-w-0 truncate text-left text-ink underline-offset-2 hover:underline focus-visible:underline"
                      onClick={() =>
                        attachmentLink.mutate(a, {
                          onSuccess: (url) => (url ? window.open(url, '_blank', 'noopener,noreferrer') : notifyError('There is no file to open.')),
                          onError: (e) => notifyError(e.message),
                        })
                      }
                    >
                      {a.fileName}
                    </button>
                    <IconButton icon="trash" aria-label={`Remove ${a.fileName}`} size="sm" onClick={() => removeAttachment.mutate({ attachmentId: a.id, referralId: r.id, actorId: user?.id ?? '' })} />
                  </li>
                ))}
              </ul>
            )}
          </Panel>
        </TabsContent>
      </Tabs>

      {actionBar}

      {dialog === 'log' && canLog ? <LogOutcomeSheet referral={r} step={logStep} cadence={cadence} open onOpenChange={(o) => setDialog(o ? 'log' : null)} /> : null}
      {dialog === 'sms' ? <SmsComposerDialog referral={r} open onOpenChange={(o) => setDialog(o ? 'sms' : null)} /> : null}
      {dialog === 'booked' ? <BookedDialog referral={r} open onOpenChange={(o) => setDialog(o ? 'booked' : null)} /> : null}
      {dialog === 'do_not_contact' || dialog === 'declined' || dialog === 'return' || dialog === 'unsuccessful' ? (
        <ReasonDialog referral={r} kind={dialog} open onOpenChange={(o) => setDialog(o ? dialog : null)} />
      ) : null}
      {dialog === 'urgent' ? <UrgentDialog referral={r} open onOpenChange={(o) => setDialog(o ? 'urgent' : null)} /> : null}
      {dialog === 'language' ? <LanguageDialog referral={r} open onOpenChange={(o) => setDialog(o ? 'language' : null)} /> : null}
      {dialog === 'delete' ? (
        <Dialog
          open
          onOpenChange={(o) => !o && setDialog(null)}
          title="Delete referral?"
          description={`This permanently deletes ${r.referenceNumber} for ${r.patientFirstName} ${r.patientLastName}, with its contacts, texts, attachments and notices. It cannot be undone.`}
          footer={
            <>
              <Button variant="secondary" onClick={() => setDialog(null)}>
                Cancel
              </Button>
              <Button variant="danger" icon="trash" loading={deleteReferral.isPending} onClick={() => void remove()}>
                Delete referral
              </Button>
            </>
          }
        >
          <p className="text-base text-ink-muted">Deleting is only possible while the referral is not booked.</p>
        </Dialog>
      ) : null}
      {dialog === 'reopen' ? (
        <Dialog
          open
          onOpenChange={(o) => !o && setDialog(null)}
          title="Reopen referral?"
          description="The referral goes back to contacting, and the cadence resumes from its current action. Record why."
          footer={
            <>
              <Button variant="secondary" onClick={() => setDialog(null)}>
                Cancel
              </Button>
              <Button variant="primary" icon="reply" loading={changeStatus.isPending} onClick={() => void reopen()}>
                Reopen referral
              </Button>
            </>
          }
        >
          <Field label="Reason for reopening" required error={reopenError} hint="Recorded on the audit trail.">
            <Textarea rows={3} value={reopenReason} onChange={(e) => setReopenReason(e.target.value)} />
          </Field>
        </Dialog>
      ) : null}
    </div>
  );
}

/** One timeline for everything on the referral: texts out and in, calls, notes, status changes and cadence tasks. */
function buildTimeline(
  referralId: string,
  contacts: Array<{ id: string; at: string; channel: string; outcome: keyof typeof OUTCOME_META; staffId: string | null; notes: string | null; step: number }>,
  texts: Array<{ id: string; direction: string; status: string; body: string; templateKey: string | null; createdAt: string; needsReview: boolean }>,
  audit: Array<{ id: string; at: string; entityId: string | null; entityType: string; actorName: string; actorId: string | null; action: string; summary: string }>,
  steps: Array<{ label: string }>,
  staffName: (id: string | null) => string,
): TimelineItem[] {
  const actorForText = new Map<string, string>();
  for (const a of audit) {
    if (a.entityType === 'sms_message' && a.entityId) actorForText.set(a.entityId, a.actorName);
  }
  const items: TimelineItem[] = [];
  for (const c of contacts) {
    const stepName = steps[c.step]?.label ?? `action ${c.step}`;
    items.push({
      id: `contact-${c.id}`,
      at: c.at,
      icon: c.channel === 'sms' ? 'send' : c.channel === 'email' ? 'mail' : 'phone',
      tone: 'accent',
      title: (
        <span>
          {OUTCOME_META[c.outcome].label} <span className="text-ink-muted">({c.channel}, {stepName})</span>
        </span>
      ),
      body: c.notes ?? undefined,
      actor: staffName(c.staffId) || 'Unknown user',
    });
  }
  for (const m of texts) {
    if (m.direction === 'inbound') {
      items.push({
        id: `sms-${m.id}`,
        at: m.createdAt,
        icon: 'reply',
        tone: 'info',
        title: (
          <span className="flex flex-wrap items-center gap-2">
            Reply received {m.needsReview ? <Badge tone="info">Needs review</Badge> : null}
          </span>
        ),
        body: `"${m.body}"`,
        actor: 'Patient or parent',
      });
    } else {
      items.push({
        id: `sms-${m.id}`,
        at: m.createdAt,
        icon: 'send',
        tone: 'neutral',
        title: (
          <span className="flex flex-wrap items-center gap-2">
            Text {m.templateKey ? `(${m.templateKey.replace(/_/g, ' ')})` : ''}
            <SmsStatusBadge status={m.status as 'queued' | 'sending' | 'sent' | 'delivered' | 'failed' | 'unknown' | 'received'} />
          </span>
        ),
        body: m.body,
        actor: actorForText.get(m.id) ?? 'Coax',
      });
    }
  }
  for (const a of audit) {
    if (a.entityId !== referralId || a.entityType !== 'referral') continue;
    items.push({
      id: `audit-${a.id}`,
      at: a.at,
      icon: a.action === 'status_change' ? 'check' : 'file',
      tone: a.action === 'status_change' ? 'accent' : 'neutral',
      title: a.summary,
      actor: a.actorName,
    });
  }
  return items.sort((x, y) => y.at.localeCompare(x.at));
}
