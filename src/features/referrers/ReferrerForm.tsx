import { useEffect, useMemo, useState } from 'react';
import { useForm, type FieldPath } from 'react-hook-form';
import { zodResolver } from '@hookform/resolvers/zod';
import { z } from 'zod';
import { Button } from '@/components/ui/button';
import { Combobox, type ComboboxOption } from '@/components/ui/combobox';
import { Checkbox, Field, Input, Select } from '@/components/ui/forms';
import { Sheet } from '@/components/ui/overlays';
import { notifyError, notifySuccess } from '@/components/ui/toast';
import {
  useCreatePractice,
  useCreateReferrer,
  useLookups,
  usePracticeSearch,
  usePractice,
  useReferrerTypes,
  useUpdatePractice,
  useUpdateReferrer,
} from '@/data/hooks';
import type { PracticeInput, ReferrerInput } from '@/data/repository';
import { CAPABILITY_REASONS, canDo, digitsOnly, isAuPhone, type Practice, type Referrer } from '@/domain';
import { useSessionUser } from '@/features/queue/queue-hooks';
import { SEGMENTS } from './referrerStats';

const NEW_PRACTICE = '__new_practice__';
const TITLES = ['', 'Dr', 'Mr', 'Mrs', 'Ms', 'Miss', 'Prof', 'Assoc Prof'];
const STATES = ['QLD', 'NSW', 'VIC', 'SA', 'WA', 'TAS', 'NT', 'ACT'];

const emailPattern = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

const practiceFieldsSchema = z.object({
  practiceName: z.string(),
  practiceAddress: z.string(),
  practiceSuburb: z.string(),
  practiceState: z.string(),
  practicePostcode: z.string(),
  practicePhone: z.string(),
  practiceEmail: z.string(),
});

const referrerSchema = z
  .object({
    title: z.string(),
    firstName: z.string().trim().min(1, 'Enter the first name.'),
    lastName: z.string().trim().min(1, 'Enter the last name.'),
    type: z.string().min(1, 'Choose the referrer type.'),
    segment: z.string().min(1, 'Choose the segment.'),
    practiceId: z.string(),
    phone: z.string(),
    email: z.string(),
    address: z.string(),
    primaryClinicId: z.string(),
    primaryOrthodontistId: z.string(),
    active: z.boolean(),
  })
  .merge(practiceFieldsSchema)
  .superRefine((v, ctx) => {
    if (v.practiceId === NEW_PRACTICE && !v.practiceName.trim()) ctx.addIssue({ code: 'custom', path: ['practiceName'], message: 'Enter the practice name.' });
    if (v.phone.trim() && !isAuPhone(v.phone)) ctx.addIssue({ code: 'custom', path: ['phone'], message: 'Enter a valid Australian phone number, for example 0412 345 678.' });
    if (v.email.trim() && !emailPattern.test(v.email.trim())) ctx.addIssue({ code: 'custom', path: ['email'], message: 'Enter an email address like name@example.com.' });
    if (v.practiceId === NEW_PRACTICE && v.practicePostcode.trim() && !/^\d{4}$/.test(v.practicePostcode.trim())) {
      ctx.addIssue({ code: 'custom', path: ['practicePostcode'], message: 'Enter a 4-digit postcode.' });
    }
  });

type ReferrerValues = z.infer<typeof referrerSchema>;

export interface ReferrerFormPrefill {
  firstName?: string;
  lastName?: string;
  phone?: string;
  email?: string;
  address?: string;
}

export interface ReferrerFormSheetProps {
  open: boolean;
  onOpenChange: (open: boolean) => void;
  /** Editing this referrer. Null or missing creates one. */
  referrer?: Referrer | null;
  /** Starting values for a new referrer, for example from the intake's free text. */
  prefill?: ReferrerFormPrefill;
  /** Called with the saved referrer, so the caller can link it (intake). */
  onSaved?: (referrer: Referrer) => void;
}

/**
 * Add or edit a referrer. The R#### ID is assigned by the server. A practice can be picked from the list or created
 * inline. Agents can edit every field except Active. Deactivating needs the manager capability, and the control says so.
 */
export function ReferrerFormSheet({ open, onOpenChange, referrer, prefill, onSaved }: ReferrerFormSheetProps) {
  const user = useSessionUser();
  const lookups = useLookups();
  const types = useReferrerTypes().data ?? [];
  const createReferrer = useCreateReferrer();
  const updateReferrer = useUpdateReferrer();
  const createPractice = useCreatePractice();
  const [practiceQuery, setPracticeQuery] = useState('');
  const practices = usePracticeSearch(practiceQuery);
  const currentPractice = usePractice(referrer?.practiceId ?? undefined);
  const canDeactivate = canDo(user, 'referrer.deactivate');
  const editing = !!referrer;

  const defaults = useMemo<ReferrerValues>(
    () => ({
      title: referrer?.title ?? '',
      firstName: referrer?.firstName ?? prefill?.firstName ?? '',
      lastName: referrer?.lastName ?? prefill?.lastName ?? '',
      type: referrer?.type ?? '',
      segment: referrer?.segment ?? '',
      practiceId: referrer?.practiceId ?? '',
      phone: referrer?.phone ?? prefill?.phone ?? '',
      email: referrer?.email ?? prefill?.email ?? '',
      address: referrer?.address ?? prefill?.address ?? '',
      primaryClinicId: referrer?.primaryClinicId ?? '',
      primaryOrthodontistId: referrer?.primaryOrthodontistId ?? '',
      active: referrer?.active ?? true,
      practiceName: '',
      practiceAddress: '',
      practiceSuburb: '',
      practiceState: 'QLD',
      practicePostcode: '',
      practicePhone: '',
      practiceEmail: '',
    }),
    [referrer, prefill],
  );

  const form = useForm<ReferrerValues>({ resolver: zodResolver(referrerSchema), defaultValues: defaults, mode: 'onBlur' });
  const { register, handleSubmit, watch, setValue, reset, setError, formState } = form;
  const practiceId = watch('practiceId');
  const submitting = formState.isSubmitting;

  // Reset the form each time the sheet opens, so a previous referrer never leaks into a new one.
  useEffect(() => {
    if (open) {
      reset(defaults);
      setPracticeQuery('');
    }
  }, [open, defaults, reset]);

  const clinics = (lookups.data?.clinics ?? []).filter((c) => c.active || c.id === referrer?.primaryClinicId);
  const orthos = (lookups.data?.orthodontists ?? []).filter((o) => o.active || o.id === referrer?.primaryOrthodontistId);
  const segments: string[] = [...SEGMENTS, ...(referrer?.segment && !(SEGMENTS as readonly string[]).includes(referrer.segment) ? [referrer.segment] : [])];
  const typeOptions = [...new Set([...types, ...(referrer?.type ? [referrer.type] : [])])].filter(Boolean);

  const practiceOptions: ComboboxOption<string>[] = [
    ...(practices.data ?? []).map((p) => ({ value: p.id, label: p.name, description: [p.suburb, p.postcode].filter(Boolean).join(' ') })),
    ...(practiceQuery.trim().length >= 2 ? [{ value: NEW_PRACTICE, label: `Create new practice "${practiceQuery.trim()}"`, description: 'Adds it to the practice list' }] : []),
  ];
  const selectedPracticeName =
    practiceId === NEW_PRACTICE
      ? `New practice: ${watch('practiceName') || 'not named yet'}`
      : practiceId
        ? (practices.data?.find((p) => p.id === practiceId)?.name ?? currentPractice.data?.name)
        : undefined;

  const onSubmit = async (v: ReferrerValues) => {
    if (!user) return;
    try {
      let linkedPractice = v.practiceId && v.practiceId !== NEW_PRACTICE ? v.practiceId : null;
      if (v.practiceId === NEW_PRACTICE) {
        const practiceInput: PracticeInput = {
          name: v.practiceName.trim(),
          address: v.practiceAddress.trim() || null,
          suburb: v.practiceSuburb.trim() || null,
          state: v.practiceState || null,
          postcode: v.practicePostcode.trim() || null,
          phone: v.practicePhone.trim() || null,
          email: v.practiceEmail.trim() || null,
        };
        const created: Practice = await createPractice.mutateAsync({ input: practiceInput, actorId: user.id });
        linkedPractice = created.id;
      }
      const input: ReferrerInput = {
        title: v.title || null,
        firstName: v.firstName.trim(),
        lastName: v.lastName.trim(),
        type: v.type,
        segment: v.segment,
        practiceId: linkedPractice,
        phone: v.phone.trim() ? (digitsOnly(v.phone) ?? null) : null,
        email: v.email.trim() || null,
        address: v.address.trim() || null,
        primaryClinicId: v.primaryClinicId || null,
        primaryOrthodontistId: v.primaryOrthodontistId || null,
        active: v.active,
      };
      const saved = editing
        ? await updateReferrer.mutateAsync({ id: referrer.id, patch: input, actorId: user.id })
        : await createReferrer.mutateAsync({ input, actorId: user.id });
      notifySuccess(editing ? 'Referrer saved' : `Referrer ${saved.id} added`);
      onSaved?.(saved);
      onOpenChange(false);
    } catch (error) {
      setError('root', { message: error instanceof Error ? error.message : 'The referrer could not be saved. Try again.' });
      notifyError('The referrer could not be saved.');
    }
  };

  const fieldError = (name: FieldPath<ReferrerValues>) => formState.errors[name]?.message as string | undefined;
  const footer = (
    <>
      <Button variant="ghost" onClick={() => onOpenChange(false)} disabled={submitting}>
        Cancel
      </Button>
      <Button type="submit" form="referrer-form" loading={submitting}>
        {editing ? 'Save referrer' : 'Add referrer'}
      </Button>
    </>
  );

  return (
    <Sheet open={open} onOpenChange={onOpenChange} title={editing ? 'Edit referrer' : 'New referrer'} description={editing ? `${referrer.id}` : 'The referrer ID is assigned when you save.'} footer={footer}>
      <form id="referrer-form" noValidate onSubmit={handleSubmit(onSubmit)} className="flex flex-col gap-5">
        {formState.errors.root?.message ? (
          <p role="alert" className="rounded-control border border-danger/40 bg-danger/10 px-3 py-2 text-base text-danger">
            {formState.errors.root.message}
          </p>
        ) : null}

        <fieldset className="grid gap-4 sm:grid-cols-2">
          <legend className="sr-only">Name and type</legend>
          <Field label="Title" id="rf-title">
            <Select id="rf-title" {...register('title')}>
              {TITLES.map((t) => (
                <option key={t || 'none'} value={t}>
                  {t || 'Not set'}
                </option>
              ))}
            </Select>
          </Field>
          <Field label="Type" required error={fieldError('type')} id="rf-type">
            <Select id="rf-type" {...register('type')}>
              <option value="">Choose a type</option>
              {typeOptions.map((t) => (
                <option key={t} value={t}>
                  {t}
                </option>
              ))}
            </Select>
          </Field>
          <Field label="First name" required error={fieldError('firstName')} id="rf-first">
            <Input id="rf-first" autoComplete="off" {...register('firstName')} />
          </Field>
          <Field label="Last name" required error={fieldError('lastName')} id="rf-last">
            <Input id="rf-last" autoComplete="off" {...register('lastName')} />
          </Field>
          <Field label="Segment" required error={fieldError('segment')} id="rf-segment" hint="How recently this referrer sent patients.">
            <Select id="rf-segment" {...register('segment')}>
              <option value="">Choose a segment</option>
              {segments.map((s) => (
                <option key={s} value={s}>
                  {s}
                </option>
              ))}
            </Select>
          </Field>
        </fieldset>

        <section aria-label="Practice" className="flex flex-col gap-3 border-t border-line-subtle pt-4">
          <Field label="Practice" id="rf-practice" hint="Search by practice name or suburb. Choose Create new practice if it is not listed.">
            <Combobox<string>
              label="Practice"
              value={practiceId || null}
              selectedLabel={selectedPracticeName}
              options={practiceOptions}
              loading={practices.isFetching}
              onInputChange={setPracticeQuery}
              placeholder="Start typing a practice name"
              emptyText="No practice matches. Type at least 2 letters."
              onChange={(id) => {
                setValue('practiceId', id ?? '', { shouldDirty: true });
                if (id === NEW_PRACTICE) setValue('practiceName', practiceQuery.trim());
              }}
            />
          </Field>
          {practiceId === NEW_PRACTICE ? (
            <div className="grid gap-4 rounded-panel border border-line-subtle bg-panel p-4 sm:grid-cols-2">
              <Field label="Practice name" required error={fieldError('practiceName')} id="rf-pname" className="sm:col-span-2">
                <Input id="rf-pname" autoComplete="off" {...register('practiceName')} />
              </Field>
              <Field label="Address" id="rf-paddr" className="sm:col-span-2">
                <Input id="rf-paddr" autoComplete="street-address" {...register('practiceAddress')} />
              </Field>
              <Field label="Suburb" id="rf-psub">
                <Input id="rf-psub" autoComplete="off" {...register('practiceSuburb')} />
              </Field>
              <div className="grid grid-cols-2 gap-4">
                <Field label="State" id="rf-pstate">
                  <Select id="rf-pstate" {...register('practiceState')}>
                    {STATES.map((st) => (
                      <option key={st} value={st}>
                        {st}
                      </option>
                    ))}
                  </Select>
                </Field>
                <Field label="Postcode" error={fieldError('practicePostcode')} id="rf-ppost">
                  <Input id="rf-ppost" inputMode="numeric" maxLength={4} autoComplete="off" {...register('practicePostcode')} />
                </Field>
              </div>
              <Field label="Practice phone" id="rf-pphone">
                <Input id="rf-pphone" inputMode="tel" autoComplete="off" {...register('practicePhone')} />
              </Field>
              <Field label="Practice email" id="rf-pemail">
                <Input id="rf-pemail" inputMode="email" autoComplete="off" {...register('practiceEmail')} />
              </Field>
            </div>
          ) : null}
        </section>

        <fieldset className="grid gap-4 border-t border-line-subtle pt-4 sm:grid-cols-2">
          <legend className="sr-only">Contact and clinics</legend>
          <Field label="Phone" error={fieldError('phone')} id="rf-phone">
            <Input id="rf-phone" inputMode="tel" autoComplete="off" {...register('phone')} />
          </Field>
          <Field label="Email" error={fieldError('email')} id="rf-email">
            <Input id="rf-email" inputMode="email" autoComplete="off" {...register('email')} />
          </Field>
          <Field label="Address" id="rf-addr" className="sm:col-span-2">
            <Input id="rf-addr" autoComplete="street-address" {...register('address')} />
          </Field>
          <Field label="Primary clinic" id="rf-clinic">
            <Select id="rf-clinic" {...register('primaryClinicId')}>
              <option value="">Not set</option>
              {clinics.map((c) => (
                <option key={c.id} value={c.id} hidden={!c.active}>
                  {c.active ? c.name : `${c.name} (inactive)`}
                </option>
              ))}
            </Select>
          </Field>
          <Field label="Primary orthodontist" id="rf-ortho">
            <Select id="rf-ortho" {...register('primaryOrthodontistId')}>
              <option value="">Not set</option>
              {orthos.map((o) => (
                <option key={o.id} value={o.id} hidden={!o.active}>
                  {o.active ? o.fullName : `${o.fullName} (inactive)`}
                </option>
              ))}
            </Select>
          </Field>
        </fieldset>

        <div className="border-t border-line-subtle pt-4">
          <Checkbox
            checked={watch('active')}
            onCheckedChange={(v) => setValue('active', v, { shouldDirty: true })}
            disabled={!canDeactivate}
            label="Active"
            description={canDeactivate ? 'Turn off to deactivate. Inactive referrers stay on past referrals but are hidden from search.' : CAPABILITY_REASONS['referrer.deactivate']}
          />
        </div>
      </form>
    </Sheet>
  );
}

export interface PracticeFormSheetProps {
  open: boolean;
  onOpenChange: (open: boolean) => void;
  practice: Practice | null;
}

/** Edit a practice: name, address, suburb, state, postcode, phone and email. Both roles. */
export function PracticeFormSheet({ open, onOpenChange, practice }: PracticeFormSheetProps) {
  const user = useSessionUser();
  const update = useUpdatePractice();
  const create = useCreatePractice();
  const actorId = user?.id ?? '';
  const values = (p: Practice | null) => ({
    name: p?.name ?? '',
    address: p?.address ?? '',
    suburb: p?.suburb ?? '',
    state: p?.state ?? 'QLD',
    postcode: p?.postcode ?? '',
    phone: p?.phone ?? '',
    email: p?.email ?? '',
  });
  const [draft, setDraft] = useState(() => values(practice));
  const [error, setError] = useState<string | undefined>();
  const [key, setKey] = useState(0);

  // Reset from the practice each time the sheet opens.
  useEffect(() => {
    if (open) {
      setDraft(values(practice));
      setError(undefined);
      setKey((k) => k + 1);
    }
    // values() is a pure read of the practice, so the practice id is the dependency that matters.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [open, practice?.id]);

  const set = (k: keyof typeof draft) => (e: { target: { value: string } }) => setDraft((d) => ({ ...d, [k]: e.target.value }));
  const save = async () => {
    setError(undefined);
    if (!draft.name.trim()) return setError('Enter the practice name.');
    if (draft.phone.trim() && !isAuPhone(draft.phone)) return setError('Enter a valid Australian phone number, for example 0412 345 678.');
    if (draft.email.trim() && !emailPattern.test(draft.email.trim())) return setError('Enter an email address like name@example.com.');
    if (draft.postcode.trim() && !/^\d{4}$/.test(draft.postcode.trim())) return setError('Enter a 4-digit postcode.');
    const input: PracticeInput = {
      name: draft.name.trim(),
      address: draft.address.trim() || null,
      suburb: draft.suburb.trim() || null,
      state: draft.state || null,
      postcode: draft.postcode.trim() || null,
      phone: draft.phone.trim() ? (digitsOnly(draft.phone) ?? null) : null,
      email: draft.email.trim() || null,
    };
    try {
      if (practice) await update.mutateAsync({ id: practice.id, patch: input, actorId });
      else await create.mutateAsync({ input, actorId });
      notifySuccess('Practice saved');
      onOpenChange(false);
    } catch (e) {
      setError(e instanceof Error ? e.message : 'The practice could not be saved.');
    }
  };
  const busy = update.isPending || create.isPending;

  return (
    <Sheet
      open={open}
      onOpenChange={onOpenChange}
      title={practice ? 'Edit practice' : 'New practice'}
      footer={
        <>
          <Button variant="ghost" onClick={() => onOpenChange(false)} disabled={busy}>
            Cancel
          </Button>
          <Button loading={busy} onClick={() => void save()}>
            Save practice
          </Button>
        </>
      }
    >
      <div key={key} className="grid gap-4 sm:grid-cols-2">
        {error ? (
          <p role="alert" className="rounded-control border border-danger/40 bg-danger/10 px-3 py-2 text-base text-danger sm:col-span-2">
            {error}
          </p>
        ) : null}
        <Field label="Practice name" required id="pf-name" className="sm:col-span-2">
          <Input id="pf-name" value={draft.name} onChange={set('name')} autoComplete="off" />
        </Field>
        <Field label="Address" id="pf-addr" className="sm:col-span-2">
          <Input id="pf-addr" value={draft.address} onChange={set('address')} autoComplete="street-address" />
        </Field>
        <Field label="Suburb" id="pf-sub">
          <Input id="pf-sub" value={draft.suburb} onChange={set('suburb')} autoComplete="off" />
        </Field>
        <div className="grid grid-cols-2 gap-4">
          <Field label="State" id="pf-state">
            <Select id="pf-state" value={draft.state} onChange={set('state')}>
              {STATES.map((st) => (
                <option key={st} value={st}>
                  {st}
                </option>
              ))}
            </Select>
          </Field>
          <Field label="Postcode" id="pf-post">
            <Input id="pf-post" inputMode="numeric" maxLength={4} value={draft.postcode} onChange={set('postcode')} autoComplete="off" />
          </Field>
        </div>
        <Field label="Phone" id="pf-phone">
          <Input id="pf-phone" inputMode="tel" value={draft.phone} onChange={set('phone')} autoComplete="off" />
        </Field>
        <Field label="Email" id="pf-email">
          <Input id="pf-email" inputMode="email" value={draft.email} onChange={set('email')} autoComplete="off" />
        </Field>
      </div>
    </Sheet>
  );
}
