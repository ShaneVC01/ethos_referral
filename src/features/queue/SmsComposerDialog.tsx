import { useMemo, useRef, useState } from 'react';
import { cadenceMergeValues, digitsOnly, formatAuMobile, renderSmsBody, unresolvedFields, type Referral, type SmsTemplate } from '@/domain';
import { Button } from '@/components/ui/button';
import { Field, Select, Textarea } from '@/components/ui/forms';
import { Dialog } from '@/components/ui/overlays';
import { notifyError, notifySuccess } from '@/components/ui/toast';
import type { SendNowResult } from '@/data/repository';
import { useLookups, useReferrer, useSendNow, useSmsTemplates } from '@/data/hooks';
import { countSms } from '@/features/settings/smsPreview';
import { useSessionUser } from './queue-hooks';

/** Any template can be sent at any time, so the picker offers every one. The settings list already puts the cadence ones first. */
export function coaxVariants(templates: SmsTemplate[]): SmsTemplate[] {
  return templates;
}

/** The template to start with: existing family for existing patients, standard otherwise, then the first. */
export function defaultCoaxKey(existingPatient: boolean, templates: SmsTemplate[]): string | null {
  const find = (key: string) => templates.find((t) => t.key === key)?.key;
  return (existingPatient ? find('coax_1_existing_family') : undefined) ?? find('coax_1_standard') ?? templates[0]?.key ?? null;
}

export interface CoaxRenderContext {
  clinicName: string | null;
  orthoTitle?: string | null;
  orthoName?: string | null;
  orthoLastName?: string | null;
  referrerName?: string | null;
  referrerTitle?: string | null;
  referrerLastName?: string | null;
  /** First name of the person sending. */
  userFirstName?: string | null;
  clinicPhone?: string | null;
}

/** Renders a saved template for one referral. The same function feeds the preview and the send. */
export function renderCoaxBody(template: SmsTemplate, referral: Referral, ctx: CoaxRenderContext): string {
  return renderSmsBody(template.body, cadenceMergeValues(referral, ctx.clinicName, ctx));
}

export interface SmsComposerProps {
  referral: Referral;
  /** Template key to start with. Defaults to the variant for this patient. */
  templateKey?: string;
  onSent?: () => void;
  onCancel?: () => void;
  /** True while a send is waiting for Coax. The dialog holds itself open meanwhile. */
  onBusyChange?: (busy: boolean) => void;
}

/**
 * The send preview: variant, recipient, the rendered message (editable before sending), segment count.
 * Templates come from the Settings store, so edits in Settings reach this preview straight away.
 */
export function SmsComposer({ referral, templateKey, onSent, onCancel, onBusyChange }: SmsComposerProps) {
  const user = useSessionUser();
  const lookups = useLookups();
  const templatesQuery = useSmsTemplates();
  const sendNow = useSendNow();
  const [sending, setSending] = useState(false);
  const [result, setResult] = useState<SendNowResult | null>(null);
  const inFlight = useRef(false);
  const templates = useMemo(() => templatesQuery.data ?? [], [templatesQuery.data]);
  const variants = coaxVariants(templates);
  const [key, setKey] = useState<string | null>(templateKey ?? null);
  const [edited, setEdited] = useState<string | null>(null);

  const activeKey = key ?? defaultCoaxKey(referral.flags.existingPatient, templates);
  const template = templates.find((t) => t.key === activeKey) ?? null;
  const clinicName = lookups.data?.clinics.find((c) => c.id === referral.preferredClinicId)?.name ?? null;
  const referrer = useReferrer(referral.referrerId ?? undefined).data;
  const clinic = lookups.data?.clinics.find((c) => c.id === referral.preferredClinicId);
  const ortho = lookups.data?.orthodontists.find((o) => o.id === referral.preferredOrthodontistId);
  const rendered = template
    ? renderCoaxBody(template, referral, {
        clinicName,
        clinicPhone: clinic?.phone,
        orthoTitle: ortho?.title,
        orthoName: ortho?.fullName,
        orthoLastName: ortho?.lastName,
        referrerName: referrer ? `${referrer.firstName} ${referrer.lastName}` : null,
        referrerTitle: referrer?.title,
        referrerLastName: referrer?.lastName,
        userFirstName: user?.firstName,
      })
    : '';
  const body = edited ?? rendered;
  const digits = digitsOnly(referral.phone);
  const count = countSms(body);
  const missing = unresolvedFields(body);
  const canSend = !!digits && !!user && !!template && body.trim().length > 0;

  const chooseVariant = (next: string) => {
    setKey(next);
    setEdited(null);
  };

  const submit = async () => {
    if (!user) return;
    // The click waits for Coax. A second click while it is waiting does nothing.
    if (!digits || !template || inFlight.current) return;
    inFlight.current = true;
    setSending(true);
    onBusyChange?.(true);
    setResult(null);
    try {
      const res = await sendNow.mutateAsync({ action: 'compose', referralId: referral.id, step: 0, toPhone: digits, body, templateKey: template.key });
      setResult(res);
      if (res.status === 'sent') {
        if (res.warning) notifyError(res.warning);
        else notifySuccess('Message sent. The contact is logged.');
      }
    } catch (error) {
      setResult({ status: 'failed', error: error instanceof Error ? error.message : 'The text could not be sent. Try again.', smsMessageId: null, enquiryId: null, warning: null });
    } finally {
      inFlight.current = false;
      setSending(false);
      onBusyChange?.(false);
    }
  };
  const finished = result?.status === 'sent' || result?.status === 'unknown';

  if (templatesQuery.isPending) {
    return <p className="text-base text-ink-muted" aria-busy="true">Loading templates</p>;
  }
  if (templatesQuery.isError || !template) {
    return <p className="text-base text-danger">No template is set for this action. Check Settings, then try again.</p>;
  }

  return (
    <div className="flex flex-col gap-5">
      {variants.length > 1 ? (
        <Field label="Template" hint="Pick a template, then change the message below if you need to. Manage templates in Settings.">
          <Select value={activeKey ?? ''} onChange={(e) => chooseVariant(e.target.value)}>
            {variants.map((t) => (
              <option key={t.key} value={t.key}>
                {t.name}
              </option>
            ))}
          </Select>
        </Field>
      ) : (
        template ? (
          <p className="text-base text-ink">
            <span className="text-ink-muted">Template: </span>
            {template.name}
          </p>
        ) : null
      )}

      <dl className="flex flex-col gap-3 text-base">
        <div className="flex flex-col gap-0.5">
          <dt className="text-sm text-ink-muted">Recipient</dt>
          <dd className="tabular text-ink">{digits ? formatAuMobile(digits) : 'No phone number on file. Add one before sending.'}</dd>
        </div>
      </dl>

      <Field label="Message" hint="You can edit the text before sending. Texts cannot be recalled." error={missing.length ? `Unresolved field: ${missing.join(', ')}` : undefined}>
        <Textarea rows={5} value={body} onChange={(e) => setEdited(e.target.value)} aria-describedby="sms-count" />
      </Field>
      <div id="sms-count" className="flex flex-wrap items-center justify-between gap-2 text-sm text-ink-muted">
        <span className="tabular">
          {count.characters} characters, {count.segments} {count.segments === 1 ? 'segment' : 'segments'} ({count.encoding})
        </span>
        {edited !== null ? (
          <Button variant="ghost" size="sm" onClick={() => setEdited(null)}>
            Reset to template text
          </Button>
        ) : null}
      </div>
      {template?.description ? <p className="text-sm text-ink-muted">{template.description}</p> : null}

      {result ? <SendResultPanel result={result} /> : null}

      <div className="flex flex-col-reverse gap-2 sm:flex-row sm:justify-end">
        {finished ? (
          <Button variant="primary" onClick={() => (onSent ?? onCancel)?.()}>
            Close
          </Button>
        ) : (
          <>
            {onCancel ? (
              <Button variant="secondary" onClick={onCancel} disabled={sending}>
                Cancel
              </Button>
            ) : null}
            <Button variant="primary" icon="send" loading={sending} disabled={!canSend || missing.length > 0 || sending} onClick={() => void submit()}>
              Send SMS
            </Button>
          </>
        )}
      </div>
    </div>
  );
}

/** What happened to the send, in plain words. Nothing sensitive: no number and no message text. */
function SendResultPanel({ result }: { result: SendNowResult }) {
  if (result.status === 'sent') {
    return (
      <p role="status" className="rounded-control border border-line bg-ok-bg p-3 text-base text-ok">
        Message sent. It is logged on the contact timeline.
      </p>
    );
  }
  if (result.status === 'unknown') {
    return (
      <p role="alert" className="rounded-control border border-line bg-danger-bg p-3 text-base text-danger">
        {result.error} It will not be sent again automatically.
      </p>
    );
  }
  return (
    <p role="alert" className="rounded-control border border-line bg-danger-bg p-3 text-base text-danger">
      {result.error}
    </p>
  );
}

export interface SmsComposerDialogProps {
  referral: Referral;
  open: boolean;
  onOpenChange: (open: boolean) => void;
  templateKey?: string;
}

/** Modal wrapper for the send preview. Used from the drawer and the Today row actions. */
export function SmsComposerDialog({ referral, open, onOpenChange, templateKey }: SmsComposerDialogProps) {
  const [busy, setBusy] = useState(false);
  // A send in flight cannot be dismissed, so its outcome is never lost behind a closed dialog.
  return (
    <Dialog
      open={open}
      onOpenChange={(o) => !busy && onOpenChange(o)}
      title="Send SMS"
      description="Choose a template, check the recipient and edit the message if needed."
    >
      <SmsComposer
        referral={referral}
        templateKey={templateKey}
        onSent={() => onOpenChange(false)}
        onCancel={() => onOpenChange(false)}
        onBusyChange={setBusy}
      />
    </Dialog>
  );
}
