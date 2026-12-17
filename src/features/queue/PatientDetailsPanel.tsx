import type { ReactNode } from 'react';
import { InlineEdit } from '@/components/ui/inline-edit';
import { Panel, KeyValue } from '@/components/ui/surfaces';
import { useNow, useLookups, useUpdateReferralDetails } from '@/data/hooks';
import {
  AGE_GROUP_LABELS,
  CAPABILITY_REASONS,
  canDo,
  formatAuDate,
  formatAuMobile,
  formatDateTime,
  isAuPhone,
  parseAuDate,
  type Referral,
} from '@/domain';
import { useSessionUser } from './queue-hooks';
import { receivedDate, clinicDay } from './queue-model';

/** Mobile 04xx xxx xxx, landline 0x xxxx xxxx. Only digits are kept, so pasted spacing and tags do not matter. */
export function formatPhoneDraft(raw: string): string {
  const d = raw.replace(/\D/g, '').slice(0, 10);
  if (d.startsWith('04')) return [d.slice(0, 4), d.slice(4, 7), d.slice(7, 10)].filter(Boolean).join(' ');
  if (d.startsWith('0')) return [d.slice(0, 2), d.slice(2, 6), d.slice(6, 10)].filter(Boolean).join(' ');
  return d;
}

/** DD/MM/YYYY as the user types it. Slashes are added for them. */
export function formatDobDraft(raw: string): string {
  const d = raw.replace(/\D/g, '').slice(0, 8);
  return [d.slice(0, 2), d.slice(2, 4), d.slice(4, 8)].filter(Boolean).join('/');
}

export interface PatientDetailsPanelProps {
  referral: Referral;
  /** The flag tick boxes, shown with the patient type under the comments. */
  flagsSlot?: ReactNode;
  /** Change this number to open the phone editor (the "e" shortcut or the row menu). */
  phoneSignal: number;
}

/**
 * The patient and referral record as inline fields. Every field saves on Enter or blur through the
 * repository (updateDetails), which validates it and writes an audit entry with the old and new value.
 * Both roles may edit referral details. The panel still reads the capability, so a future role change needs no UI change.
 */
export function PatientDetailsPanel({ referral: r, flagsSlot, phoneSignal }: PatientDetailsPanelProps) {
  const user = useSessionUser();
  const now = useNow();
  const lookups = useLookups();
  const update = useUpdateReferralDetails();
  const canEdit = canDo(user, 'referral.edit');
  const disabledReason = canEdit ? undefined : CAPABILITY_REASONS['referral.edit'];
  const actorId = user?.id ?? '';
  const save = (patch: Parameters<typeof update.mutateAsync>[0]['patch']) => update.mutateAsync({ id: r.id, patch, actorId });
  const clinics = (lookups.data?.clinics ?? []).filter((c) => c.active || c.id === r.preferredClinicId);
  const orthos = (lookups.data?.orthodontists ?? []).filter((o) => o.active || o.id === r.preferredOrthodontistId);
  const today = now.toISOString().slice(0, 10);

  return (
    <Panel title="Patient" description="Click a value to change it. Enter saves, Escape cancels.">
      <div className="grid gap-x-6 gap-y-4 md:grid-cols-2">
        <InlineEdit
          label="First name"
          value={r.patientFirstName}
          disabled={!canEdit}
          disabledReason={disabledReason}
          autoComplete="off"
          maxLength={60}
          parse={(d) => ({ value: d.trim() || null, error: d.trim() ? undefined : 'Enter the first name.' })}
          onSave={(v) => save({ patientFirstName: v ?? '' })}
        />
        <InlineEdit
          label="Last name"
          value={r.patientLastName}
          disabled={!canEdit}
          disabledReason={disabledReason}
          autoComplete="off"
          maxLength={60}
          parse={(d) => ({ value: d.trim() || null, error: d.trim() ? undefined : 'Enter the last name.' })}
          onSave={(v) => save({ patientLastName: v ?? '' })}
        />
        <InlineEdit
          label="Date of birth"
          value={formatAuDate(r.dob)}
          stored={r.dob}
          emptyText="Not set"
          inputMode="numeric"
          autoComplete="off"
          maxLength={10}
          hint="DD/MM/YYYY. Age updates from this date unless it is overridden."
          format={formatDobDraft}
          disabled={!canEdit}
          disabledReason={disabledReason}
          parse={(d) => {
            if (!d.trim()) return { value: null };
            const iso = parseAuDate(d);
            if (!iso) return { value: null, error: 'Enter the date of birth as DD/MM/YYYY.' };
            if (iso > today) return { value: null, error: 'The date of birth cannot be in the future.' };
            return { value: iso };
          }}
          onSave={(v) => save({ dob: v })}
        />
        <InlineEdit
          label="Phone"
          value={r.phone ?? ''}
          stored={r.phone}
          display={r.phone ? <span className="tabular">{formatAuMobile(r.phone)}</span> : undefined}
          emptyText="Not set"
          kind="text"
          inputMode="tel"
          autoComplete="tel-national"
          maxLength={12}
          format={formatPhoneDraft}
          openSignal={phoneSignal}
          disabled={!canEdit}
          disabledReason={disabledReason}
          hint="Enter saves. Escape cancels. Texts go to the new number."
          parse={(d) => {
            const digits = d.replace(/\D/g, '');
            if (!digits) return { value: null };
            if (!isAuPhone(digits)) return { value: null, error: 'Enter a valid Australian phone number, for example 0412 345 678.' };
            return { value: digits };
          }}
          onSave={(v) => save({ phone: v })}
        />
        <InlineEdit
          label="Contact person"
          value={r.contactPerson ?? ''}
          emptyText="Not set"
          hint="Parent or guardian, if the patient is a child."
          disabled={!canEdit}
          disabledReason={disabledReason}
          maxLength={120}
          onSave={(v) => save({ contactPerson: v })}
        />
        <InlineEdit
          label="Email"
          value={r.email ?? ''}
          emptyText="Not set"
          inputMode="email"
          autoComplete="email"
          maxLength={120}
          disabled={!canEdit}
          disabledReason={disabledReason}
          parse={(d) => {
            const t = d.trim();
            if (!t) return { value: null };
            if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(t)) return { value: null, error: 'Enter an email address like name@example.com.' };
            return { value: t };
          }}
          onSave={(v) => save({ email: v })}
        />
        <InlineEdit
          label="Address"
          value={r.address ?? ''}
          emptyText="Not set"
          autoComplete="street-address"
          maxLength={200}
          disabled={!canEdit}
          disabledReason={disabledReason}
          onSave={(v) => save({ address: v })}
        />
        <InlineEdit
          label="Preferred clinic"
          kind="select"
          value={r.preferredClinicId ?? ''}
          stored={r.preferredClinicId}
          display={r.preferredClinicId ? (r.preferredClinicIsNearest ? `${clinicName(clinics, r.preferredClinicId)} (nearest)` : clinicName(clinics, r.preferredClinicId)) : 'Not set'}
          options={[{ value: '', label: 'Not set' }, ...clinics.map((c) => ({ value: c.id, label: c.active ? c.name : `${c.name} (inactive)`, hidden: !c.active }))]}
          disabled={!canEdit}
          disabledReason={disabledReason}
          onSave={(v) => save({ preferredClinicId: v })}
        />
        <InlineEdit
          label="Preferred orthodontist"
          kind="select"
          value={r.preferredOrthodontistId ?? ''}
          stored={r.preferredOrthodontistId}
          display={
            r.preferredOrthodontistId
              ? `${orthoName(orthos, r.preferredOrthodontistId)}${r.preferredOrthodontistIsNextAvailable ? ' (next available)' : ''}`
              : 'Next available'
          }
          options={[{ value: '', label: 'Next available' }, ...orthos.map((o) => ({ value: o.id, label: o.active ? o.fullName : `${o.fullName} (inactive)`, hidden: !o.active }))]}
          disabled={!canEdit}
          disabledReason={disabledReason}
          onSave={(v) => save({ preferredOrthodontistId: v })}
        />
        <div className="md:col-span-2">
          <InlineEdit
            label="Comments"
            kind="textarea"
            value={r.comments ?? ''}
            emptyText="No comments"
            disabled={!canEdit}
            disabledReason={disabledReason}
            maxLength={2000}
            onSave={(v) => save({ comments: v })}
          />
        </div>
      </div>
      <div className="mt-5 flex flex-col gap-4 border-t border-line-subtle pt-4">
        <KeyValue
          columns={2}
          items={[
            { label: 'Patient type', value: r.ageGroup ? `${AGE_GROUP_LABELS[r.ageGroup]}${r.ageGroupOverridden ? ' (set by hand)' : ''}` : 'Not set' },
            { label: 'Received', value: receivedDate(r) },
            { label: 'Clinic day', value: clinicDay(r.receivedAt) },
            { label: 'Last changed', value: formatDateTime(r.updatedAt) },
          ]}
        />
        {flagsSlot ? (
          <div className="flex flex-col gap-2">
            <p className="text-sm text-ink-muted">Flags</p>
            {flagsSlot}
          </div>
        ) : null}
      </div>
    </Panel>
  );
}

function clinicName(list: Array<{ id: string; name: string }>, id: string | null): string {
  return list.find((c) => c.id === id)?.name ?? 'Not set';
}

function orthoName(list: Array<{ id: string; fullName: string }>, id: string | null): string {
  return list.find((o) => o.id === id)?.fullName ?? 'Not set';
}
