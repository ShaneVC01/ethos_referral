import { useEffect, useState, type ReactNode } from 'react';
import { canDo, type Clinic, type Orthodontist, type RosterEntry } from '@/domain';
import { PAGE_SIZE, type CoaxLocation, type Lookups } from '@/data/repository';
import { Badge } from '@/components/ui/badges';
import { SaveBar } from '@/components/ui/save-bar';
import { Button } from '@/components/ui/button';
import { Field, Input, Select, Textarea } from '@/components/ui/forms';
import { Dialog } from '@/components/ui/overlays';
import { Panel, Skeleton } from '@/components/ui/surfaces';
import { notifyError, notifySuccess } from '@/components/ui/toast';
import { useCoaxLocations, useConfirmCoaxLocation, useLookups } from '@/data/hooks';
import { useAuth } from '@/app/auth';
import { useUpdateLookups } from './hooks';
import type { TabProps } from './types';

const WEEKDAYS = [
  { n: 1, label: 'Mon' },
  { n: 2, label: 'Tue' },
  { n: 3, label: 'Wed' },
  { n: 4, label: 'Thu' },
  { n: 5, label: 'Fri' },
] as const;

/** A row that opens its dialog when clicked or when Enter or Space is pressed. */
const rowClass = 'cursor-pointer border-b border-line-subtle hover:bg-panel focus-visible:bg-panel focus-visible:outline-2 focus-visible:outline-offset-[-2px] focus-visible:outline-accent';
const EMAIL_SHAPE = /^[^@\s]+@[^@\s]+\.[^@\s]+$/;

type Editing = { kind: 'clinic'; row: Clinic | null } | { kind: 'orthodontist'; row: Orthodontist | null } | null;

export function LookupsTab({ onDirtyChange }: TabProps) {
  const lookups = useLookups();
  if (!lookups.data) return <Skeleton className="h-96 w-full" />;
  return <LookupsEditor saved={lookups.data} onDirtyChange={onDirtyChange} />;
}

/**
 * Clinics and orthodontists are read only in the lists: a row opens a dialog, and the dialog and the Active tick save at once.
 * Only the weekday roster is held as a draft, because several changes are made there before one Save.
 */
function LookupsEditor({ saved, onDirtyChange }: { saved: Lookups } & TabProps) {
  const { user } = useAuth();
  const update = useUpdateLookups();
  const [roster, setRoster] = useState<RosterEntry[]>(saved.roster);
  const [editing, setEditing] = useState<Editing>(null);

  const dirty = JSON.stringify(roster) !== JSON.stringify(saved.roster);
  useEffect(() => {
    onDirtyChange(dirty);
  }, [dirty, onDirtyChange]);
  useEffect(() => () => onDirtyChange(false), [onDirtyChange]);

  const activeClinics = saved.clinics.filter((c) => c.active);
  const activeOrthos = saved.orthodontists.filter((o) => o.active);

  // Coax locations are overlaid on the clinics. One server page holds them all in practice; the note below shows if not.
  const coax = useCoaxLocations({ offset: 0, limit: PAGE_SIZE });
  const confirm = useConfirmCoaxLocation();
  const [changingClinic, setChangingClinic] = useState<string | null>(null);
  const coaxItems = coax.data?.items ?? [];
  const coaxTotal = coax.data?.total ?? 0;
  const linkedByClinic = new Map(coaxItems.flatMap((l) => (l.clinicId ? [[l.clinicId, l] as const] : [])));
  const unlinked = coaxItems.filter((l) => !l.clinicId);
  const freeLocations = unlinked.filter((l) => l.active);
  const openClinics = activeClinics.filter((c) => !linkedByClinic.has(c.id));
  const canEdit = canDo(user, 'lookups.edit');
  const busy = confirm.isPending;

  /** Runs one confirm call and shows the server's reason when it refuses. */
  const runCoax = async (task: () => Promise<unknown>, success: string) => {
    try {
      await task();
      notifySuccess(success);
    } catch (error) {
      notifyError(error instanceof Error ? error.message : 'This could not be saved.');
    }
  };
  const link = async (loc: CoaxLocation, clinic: Clinic) => {
    if (!user) return;
    await runCoax(() => confirm.mutateAsync({ coaxLocationId: loc.coaxLocationId, clinicId: clinic.id, actorId: user.id }), `${loc.name} is confirmed for ${clinic.name}.`);
  };
  /** The server allows one Coax location per clinic, so a change clears the old one first. */
  const move = async (clinic: Clinic, nextId: string) => {
    const from = linkedByClinic.get(clinic.id);
    if (!user || !from) return;
    setChangingClinic(null);
    let cleared = false;
    try {
      await confirm.mutateAsync({ coaxLocationId: from.coaxLocationId, clinicId: null, actorId: user.id });
      cleared = true;
      await confirm.mutateAsync({ coaxLocationId: nextId, clinicId: clinic.id, actorId: user.id });
      notifySuccess(`${clinic.name} now texts from the new Coax location.`);
    } catch (error) {
      const reason = error instanceof Error ? error.message : 'This could not be saved.';
      notifyError(cleared ? `${reason} ${from.name} was unlinked from ${clinic.name}.` : reason);
    }
  };

  /** One clinic or orthodontist, saved at once. Throws so a dialog can show the reason. */
  const saveRow = async (patch: { clinics: Clinic[] } | { orthodontists: Orthodontist[] }) => {
    if (!user) return;
    await update.mutateAsync({ patch, actorId: user.id });
  };
  const toggle = async (patch: { clinics: Clinic[] } | { orthodontists: Orthodontist[] }, name: string, active: boolean) => {
    try {
      await saveRow(patch);
      notifySuccess(`${name} is now ${active ? 'active' : 'inactive'}.`);
    } catch (error) {
      notifyError(error instanceof Error ? error.message : 'This could not be saved.');
    }
  };

  /** Adds an orthodontist to one clinic and weekday. A clinic can have several on the same day. */
  const addRoster = (clinicId: string, weekday: number, orthodontistId: string) =>
    setRoster((r) => [...r, { id: `ros_${crypto.randomUUID()}`, clinicId, weekday, orthodontistId, notes: null }]);
  /** Changes who one roster entry points at, or removes the entry when the choice is blank. */
  const changeRoster = (entryId: string, orthodontistId: string) =>
    setRoster((r) => (orthodontistId ? r.map((e) => (e.id === entryId ? { ...e, orthodontistId } : e)) : r.filter((e) => e.id !== entryId)));

  const saveRoster = async () => {
    if (!user) return;
    try {
      const next = await update.mutateAsync({ patch: { roster }, actorId: user.id });
      setRoster(next.roster);
      notifySuccess('Weekday roster saved.');
    } catch (error) {
      notifyError(error instanceof Error ? error.message : 'The roster could not be saved.');
    }
  };

  const open = (e: Editing) => () => setEditing(e);
  const openOnKey = (e: Editing) => (ev: React.KeyboardEvent) => {
    if (ev.target === ev.currentTarget && (ev.key === 'Enter' || ev.key === ' ')) {
      ev.preventDefault();
      setEditing(e);
    }
  };

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <p className="text-sm text-ink-muted">
          Select a clinic or orthodontist to edit it. Edits and the Active tick save at once. Inactive clinics and orthodontists stay on past referrals. The weekday roster
          saves with the Save bar.
        </p>
        <SaveBar dirty={dirty} saving={update.isPending} saveLabel="Save roster" onSave={() => void saveRoster()} onDiscard={() => setRoster(saved.roster)} />
      </div>

      <Panel
        title="Clinics"
        description="Only active clinics appear in intake and the roster. Each clinic has at most one Coax location, and its texts are sent from that location."
        actions={
          <Button size="sm" icon="plus" onClick={open({ kind: 'clinic', row: null })}>
            Add clinic
          </Button>
        }
      >
        <p className="mb-4 text-sm text-ink">
          {coax.isError ? (
            'Coax locations could not be loaded.'
          ) : (
            <>
              <span className="font-medium">
                {linkedByClinic.size} of {coaxTotal}
              </span>{' '}
              Coax locations linked to a clinic. A clinic without a confirmed Coax location texts from Upper Mt Gravatt (UMG).
              {coaxTotal > coaxItems.length ? ` Only the first ${coaxItems.length} Coax locations are loaded.` : ''}
            </>
          )}
        </p>
        <div className="overflow-x-auto">
          <table className="w-full min-w-[56rem] border-collapse text-sm">
            <caption className="sr-only">Clinics, code, phone, address, Coax location and active. Select a row to edit it.</caption>
            <thead>
              <tr className="border-b border-line bg-panel text-left text-ink-muted">
                <th scope="col" className="px-3 py-2 font-medium">Clinic</th>
                <th scope="col" className="px-3 py-2 font-medium">Code</th>
                <th scope="col" className="px-3 py-2 font-medium">Phone</th>
                <th scope="col" className="px-3 py-2 font-medium">Address</th>
                <th scope="col" className="px-3 py-2 font-medium">Coax location</th>
                <th scope="col" className="px-3 py-2 font-medium">Active</th>
              </tr>
            </thead>
            <tbody>
              {saved.clinics.map((c) => {
                const linked = linkedByClinic.get(c.id);
                return (
                  <tr key={c.id} tabIndex={0} aria-label={`Edit ${c.name}`} className={rowClass} onClick={open({ kind: 'clinic', row: c })} onKeyDown={openOnKey({ kind: 'clinic', row: c })}>
                    <td className="px-3 py-2 font-medium text-ink">{c.name}</td>
                    <td className="px-3 py-2 tabular-nums text-ink-muted">{c.code}</td>
                    <td className="whitespace-nowrap px-3 py-2 text-ink-muted">{c.phone}</td>
                    <td className="max-w-[22rem] truncate px-3 py-2 text-ink-muted">{c.address?.replace(/\s*\n\s*/g, ', ')}</td>
                    <td className="px-3 py-2" onClick={(e) => e.stopPropagation()}>
                      <CoaxCell
                        clinic={c}
                        linked={linked}
                        suggested={linked ? undefined : unlinked.find((l) => l.suggestedClinicId === c.id)}
                        free={freeLocations}
                        canAct={canEdit && c.active}
                        busy={busy}
                        changing={changingClinic === c.id}
                        onStartChange={() => setChangingClinic(c.id)}
                        onCancelChange={() => setChangingClinic(null)}
                        onLink={(loc) => void link(loc, c)}
                        onMove={(nextId) => void move(c, nextId)}
                      />
                    </td>
                    <td className="px-3 py-2" onClick={(e) => e.stopPropagation()}>
                      <input
                        type="checkbox"
                        className="size-4 accent-[var(--color-accent)]"
                        aria-label={`${c.name} active`}
                        checked={c.active}
                        disabled={update.isPending}
                        onChange={(e) => void toggle({ clinics: [{ ...c, active: e.target.checked }] }, c.name, e.target.checked)}
                      />
                    </td>
                  </tr>
                );
              })}
            </tbody>
          </table>
        </div>

        {unlinked.length > 0 ? (
          <div className="mt-6">
            <h3 className="mb-2 text-sm font-medium text-ink">Coax locations not linked to a clinic</h3>
            <div className="overflow-x-auto">
              <table className="w-full min-w-[40rem] border-collapse text-sm">
                <caption className="sr-only">Coax locations not linked to a clinic, with the clinic each one can be linked to</caption>
                <thead>
                  <tr className="border-b border-line bg-panel text-left text-ink-muted">
                    <th scope="col" className="px-3 py-2 font-medium">Location</th>
                    <th scope="col" className="px-3 py-2 font-medium">Address</th>
                    <th scope="col" className="px-3 py-2 font-medium">Suggested clinic</th>
                    <th scope="col" className="px-3 py-2 font-medium">Clinic</th>
                  </tr>
                </thead>
                <tbody>
                  {unlinked.map((l) => (
                    <tr key={l.coaxLocationId} className="border-b border-line-subtle">
                      <td className="px-3 py-2 font-medium text-ink">
                        {l.name}
                        {l.active ? null : (
                          <Badge tone="neutral" className="ml-2">
                            Inactive
                          </Badge>
                        )}
                      </td>
                      <td className="max-w-[18rem] truncate px-3 py-2 text-ink-muted">{l.address}</td>
                      <td className="px-3 py-2 text-ink-muted">{l.suggestedClinicName ?? 'None'}</td>
                      <td className="px-3 py-2">
                        {canEdit ? (
                          <Select
                            aria-label={`Clinic for ${l.name}`}
                            value=""
                            disabled={busy}
                            onChange={(e) => {
                              const clinic = openClinics.find((c) => c.id === e.target.value);
                              if (clinic) void link(l, clinic);
                            }}
                            className="w-56"
                          >
                            <option value="">Choose a clinic</option>
                            {openClinics.map((c) => (
                              <option key={c.id} value={c.id}>
                                {c.name}
                              </option>
                            ))}
                          </Select>
                        ) : (
                          <span className="text-ink-muted">Not linked</span>
                        )}
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </div>
        ) : null}
      </Panel>

      <Panel
        title="Orthodontists"
        description="Codes are the tracker initials for orthodontists. Resigned orthodontists stay inactive."
        actions={
          <Button size="sm" icon="plus" onClick={open({ kind: 'orthodontist', row: null })}>
            Add orthodontist
          </Button>
        }
      >
        <div className="overflow-x-auto">
          <table className="w-full min-w-[36rem] border-collapse text-sm">
            <caption className="sr-only">Orthodontists, title, name, code, email and active. Select a row to edit it.</caption>
            <thead>
              <tr className="border-b border-line bg-panel text-left text-ink-muted">
                <th scope="col" className="px-3 py-2 font-medium">Title</th>
                <th scope="col" className="px-3 py-2 font-medium">Name</th>
                <th scope="col" className="px-3 py-2 font-medium">Code</th>
                <th scope="col" className="px-3 py-2 font-medium">Email</th>
                <th scope="col" className="px-3 py-2 font-medium">Active</th>
              </tr>
            </thead>
            <tbody>
              {saved.orthodontists.map((o) => (
                <tr key={o.id} tabIndex={0} aria-label={`Edit ${o.fullName}`} className={rowClass} onClick={open({ kind: 'orthodontist', row: o })} onKeyDown={openOnKey({ kind: 'orthodontist', row: o })}>
                  <td className="px-3 py-2 text-ink-muted">{o.title}</td>
                  <td className="px-3 py-2 font-medium text-ink">{o.fullName}</td>
                  <td className="px-3 py-2 tabular-nums text-ink-muted">{o.shortCode}</td>
                  <td className="px-3 py-2 text-ink-muted">{o.email}</td>
                  <td className="px-3 py-2" onClick={(e) => e.stopPropagation()}>
                    <input
                      type="checkbox"
                      className="size-4 accent-[var(--color-accent)]"
                      aria-label={`${o.fullName} active`}
                      checked={o.active}
                      disabled={update.isPending}
                      onChange={(e) => void toggle({ orthodontists: [{ ...o, active: e.target.checked }] }, o.fullName, e.target.checked)}
                    />
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </Panel>

      <Panel title="Weekday roster" description="Who is in each clinic each day. Use Add another when more than one orthodontist works the same day. Choose Remove to take one off.">
        {activeClinics.length === 0 ? (
          <p className="text-sm text-ink-muted">No active clinics. Turn a clinic on above to build its roster.</p>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full min-w-[44rem] border-collapse text-sm">
              <caption className="sr-only">Weekday roster by clinic</caption>
              <thead>
                <tr className="border-b border-line bg-panel text-left text-ink-muted">
                  <th scope="col" className="px-3 py-2 font-medium">Clinic</th>
                  {WEEKDAYS.map((w) => (
                    <th key={w.n} scope="col" className="px-2 py-2 font-medium">
                      {w.label}
                    </th>
                  ))}
                </tr>
              </thead>
              <tbody>
                {activeClinics.map((c) => (
                  <tr key={c.id} className="border-b border-line-subtle">
                    <th scope="row" className="px-3 py-2 text-left font-medium text-ink">
                      {c.name}
                    </th>
                    {WEEKDAYS.map((w) => {
                      const entries = roster.filter((r) => r.clinicId === c.id && r.weekday === w.n);
                      const chosen = new Set(entries.map((r) => r.orthodontistId));
                      const unused = activeOrthos.filter((o) => !chosen.has(o.id));
                      return (
                        <td key={w.n} className="px-2 py-2">
                          <div className="flex flex-col gap-1">
                            {entries.map((entry) => {
                              const own = saved.orthodontists.find((o) => o.id === entry.orthodontistId);
                              const options = [...(own && !own.active ? [own] : []), ...activeOrthos.filter((o) => o.id === entry.orthodontistId || !chosen.has(o.id))];
                              return (
                                <Select
                                  key={entry.id}
                                  aria-label={`${c.name}, ${w.label}`}
                                  value={entry.orthodontistId}
                                  onChange={(e) => changeRoster(entry.id, e.target.value)}
                                  className="w-40"
                                >
                                  <option value="">Remove</option>
                                  {options.map((o) => (
                                    <option key={o.id} value={o.id}>
                                      {o.fullName}
                                    </option>
                                  ))}
                                </Select>
                              );
                            })}
                            {unused.length > 0 ? (
                              <Select
                                aria-label={`${entries.length ? 'Add another orthodontist' : 'Orthodontist'}, ${c.name}, ${w.label}`}
                                value=""
                                onChange={(e) => e.target.value && addRoster(c.id, w.n, e.target.value)}
                                className="w-40"
                              >
                                <option value="">{entries.length ? 'Add another' : 'Not rostered'}</option>
                                {unused.map((o) => (
                                  <option key={o.id} value={o.id}>
                                    {o.fullName}
                                  </option>
                                ))}
                              </Select>
                            ) : null}
                          </div>
                        </td>
                      );
                    })}
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </Panel>

      {editing?.kind === 'clinic' ? (
        <ClinicDialog
          row={editing.row}
          otherCodes={saved.clinics.filter((c) => c.id !== editing.row?.id).map((c) => c.code.toUpperCase())}
          onClose={() => setEditing(null)}
          onSave={(next) => saveRow({ clinics: [next] })}
        />
      ) : null}
      {editing?.kind === 'orthodontist' ? (
        <OrthodontistDialog
          row={editing.row}
          otherCodes={saved.orthodontists.filter((o) => o.id !== editing.row?.id).map((o) => o.shortCode.toUpperCase())}
          onClose={() => setEditing(null)}
          onSave={(next) => saveRow({ orthodontists: [next] })}
        />
      ) : null}
    </div>
  );
}

/** Compares addresses ignoring case, spacing and punctuation, so only a real difference shows. */
const sameText = (a?: string | null, b?: string | null) => (a ?? '').toLowerCase().replace(/[^a-z0-9]/g, '') === (b ?? '').toLowerCase().replace(/[^a-z0-9]/g, '');

interface CoaxCellProps {
  clinic: Clinic;
  linked?: CoaxLocation;
  suggested?: CoaxLocation;
  /** Active Coax locations with no clinic, the choices for Not linked and Change. */
  free: CoaxLocation[];
  canAct: boolean;
  busy: boolean;
  changing: boolean;
  onStartChange: () => void;
  onCancelChange: () => void;
  onLink: (loc: CoaxLocation) => void;
  onMove: (coaxLocationId: string) => void;
}

/** The Coax location of one clinic: confirmed, suggested or not linked. Read only for users without lookups.edit. */
function CoaxCell({ clinic, linked, suggested, free, canAct, busy, changing, onStartChange, onCancelChange, onLink, onMove }: CoaxCellProps) {
  if (linked && changing) {
    return (
      <div className="flex flex-wrap items-center gap-2">
        <Select aria-label={`Coax location for ${clinic.name}`} value={linked.coaxLocationId} disabled={busy} onChange={(e) => onMove(e.target.value)} className="w-56">
          <option value={linked.coaxLocationId}>{linked.name}</option>
          {free.map((l) => (
            <option key={l.coaxLocationId} value={l.coaxLocationId}>
              {l.name}
            </option>
          ))}
        </Select>
        <Button variant="secondary" size="sm" onClick={onCancelChange}>
          Cancel
        </Button>
      </div>
    );
  }
  if (linked) {
    const showAddress = !!linked.address && !sameText(linked.address, clinic.address);
    return (
      <div className="flex flex-wrap items-center gap-2">
        <span className="min-w-0">
          <span className="block text-ink">{linked.name}</span>
          {showAddress ? <span className="block max-w-[16rem] truncate text-sm text-ink-muted">{linked.address}</span> : null}
        </span>
        <Badge tone="success" icon="check">
          Confirmed
        </Badge>
        {canAct ? (
          <Button variant="secondary" size="sm" disabled={busy} onClick={onStartChange}>
            Change
          </Button>
        ) : null}
      </div>
    );
  }
  if (suggested) {
    return (
      <div className="flex flex-wrap items-center gap-2">
        <span className="text-ink">{suggested.name}</span>
        <Badge tone="warning">Suggested</Badge>
        {canAct ? (
          <Button size="sm" disabled={busy} onClick={() => onLink(suggested)}>
            Confirm
          </Button>
        ) : null}
      </div>
    );
  }
  return (
    <div className="flex flex-wrap items-center gap-2">
      <Badge tone="neutral">Not linked</Badge>
      {canAct && free.length > 0 ? (
        <Select
          aria-label={`Coax location for ${clinic.name}`}
          value=""
          disabled={busy}
          onChange={(e) => {
            const loc = free.find((l) => l.coaxLocationId === e.target.value);
            if (loc) onLink(loc);
          }}
          className="w-56"
        >
          <option value="">Choose a Coax location</option>
          {free.map((l) => (
            <option key={l.coaxLocationId} value={l.coaxLocationId}>
              {l.name}
            </option>
          ))}
        </Select>
      ) : null}
    </div>
  );
}

/** Shared shell for the two dialogs: Cancel and Save, the reason shown inside when the save fails, closed once saved. */
function RowDialog({ title, ready, onClose, save, children }: { title: string; ready: boolean; onClose: () => void; save: () => Promise<void>; children: ReactNode }) {
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const submit = async () => {
    setBusy(true);
    setError(null);
    try {
      await save();
      onClose();
    } catch (e) {
      setError(e instanceof Error ? e.message : 'This could not be saved.');
      setBusy(false);
    }
  };
  return (
    <Dialog
      open
      onOpenChange={(o) => !o && onClose()}
      title={title}
      footer={
        <>
          <Button variant="secondary" onClick={onClose}>
            Cancel
          </Button>
          <Button loading={busy} disabled={!ready} onClick={() => void submit()}>
            Save
          </Button>
        </>
      }
    >
      <form
        className="space-y-4"
        onSubmit={(e) => {
          e.preventDefault();
          if (ready && !busy) void submit();
        }}
      >
        {children}
        {error ? (
          <p role="alert" className="text-sm text-danger">
            {error}
          </p>
        ) : null}
      </form>
    </Dialog>
  );
}

interface DialogProps<T> {
  /** The row being edited, or null to add a new one. */
  row: T | null;
  /** Codes of every other row, so a repeated code is caught before it is sent. */
  otherCodes: string[];
  onClose: () => void;
  onSave: (next: T) => Promise<void>;
}

function ClinicDialog({ row, otherCodes, onClose, onSave }: DialogProps<Clinic>) {
  const [v, setV] = useState({ name: row?.name ?? '', code: row?.code ?? '', phone: row?.phone ?? '', address: row?.address ?? '' });
  const code = v.code.trim().toUpperCase();
  const clash = !!code && otherCodes.includes(code);
  return (
    <RowDialog
      title={row ? 'Edit clinic' : 'Add clinic'}
      ready={!!v.name.trim() && !!code && !clash}
      onClose={onClose}
      save={() =>
        onSave({
          id: row?.id ?? 'new_clinic',
          openedOn: row?.openedOn ?? null,
          active: row?.active ?? true,
          code,
          name: v.name.trim(),
          phone: v.phone.trim() || null,
          address: v.address.trim() || null,
        })
      }
    >
      <Field label="Clinic name" required>
        <Input value={v.name} onChange={(e) => setV({ ...v, name: e.target.value })} autoFocus />
      </Field>
      <Field label="Code" required hint="The code used in the tracker." error={clash ? `The code ${code} is already used.` : undefined}>
        <Input value={v.code} onChange={(e) => setV({ ...v, code: e.target.value.toUpperCase() })} className="uppercase" />
      </Field>
      <Field label="Phone number">
        <Input inputMode="tel" value={v.phone} onChange={(e) => setV({ ...v, phone: e.target.value })} />
      </Field>
      <Field label="Address">
        <Textarea rows={3} value={v.address} onChange={(e) => setV({ ...v, address: e.target.value })} />
      </Field>
    </RowDialog>
  );
}

function OrthodontistDialog({ row, otherCodes, onClose, onSave }: DialogProps<Orthodontist>) {
  const [v, setV] = useState({ title: row?.title ?? 'Dr', first: row?.firstName ?? '', last: row?.lastName ?? '', code: row?.shortCode ?? '', email: row?.email ?? '' });
  const code = v.code.trim().toUpperCase();
  const clash = !!code && otherCodes.includes(code);
  const email = v.email.trim();
  const badEmail = !!email && !EMAIL_SHAPE.test(email);
  return (
    <RowDialog
      title={row ? 'Edit orthodontist' : 'Add orthodontist'}
      ready={!!(v.first.trim() || v.last.trim()) && !!code && !clash && !badEmail}
      onClose={onClose}
      save={() =>
        onSave({
          id: row?.id ?? 'new_ortho',
          startDate: row?.startDate ?? null,
          notes: row?.notes ?? null,
          active: row?.active ?? true,
          shortCode: code,
          title: v.title.trim() || 'Dr',
          firstName: v.first.trim(),
          lastName: v.last.trim(),
          fullName: `${v.first.trim()} ${v.last.trim()}`.trim(),
          email: email || null,
        })
      }
    >
      <Field label="Title" hint="Shown before the name in texts, for example Dr.">
        <Input value={v.title} onChange={(e) => setV({ ...v, title: e.target.value })} maxLength={20} autoFocus />
      </Field>
      <Field label="First name" required>
        <Input value={v.first} onChange={(e) => setV({ ...v, first: e.target.value })} />
      </Field>
      <Field label="Last name" required>
        <Input value={v.last} onChange={(e) => setV({ ...v, last: e.target.value })} />
      </Field>
      <Field label="Code" required hint="The initials used in the tracker." error={clash ? `The code ${code} is already used.` : undefined}>
        <Input value={v.code} onChange={(e) => setV({ ...v, code: e.target.value.toUpperCase() })} className="uppercase" />
      </Field>
      <Field label="Email address" hint="Used for notifications to this orthodontist." error={badEmail ? 'Check the email address.' : undefined}>
        <Input type="email" value={v.email} onChange={(e) => setV({ ...v, email: e.target.value })} />
      </Field>
    </RowDialog>
  );
}
