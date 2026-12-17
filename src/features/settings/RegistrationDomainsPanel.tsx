import { useState, type FormEvent } from 'react';
import { Button } from '@/components/ui/button';
import { Field, Input } from '@/components/ui/forms';
import { Dialog } from '@/components/ui/overlays';
import { Panel } from '@/components/ui/surfaces';
import { notifyError, notifySuccess } from '@/components/ui/toast';
import { useAddRegistrationDomain, useRegistrationDomains, useRemoveRegistrationDomain } from '@/data/hooks';

/**
 * The email domains that may register. It is read only when someone registers, so removing a domain never affects an
 * account that already exists. The database checks the rule and the permission (users.manage), not this screen.
 */
export function RegistrationDomainsPanel() {
  const list = useRegistrationDomains();
  const add = useAddRegistrationDomain();
  const remove = useRemoveRegistrationDomain();
  const [value, setValue] = useState('');
  const [confirm, setConfirm] = useState<string | null>(null);
  const domains = list.data ?? [];

  const submit = (e: FormEvent) => {
    e.preventDefault();
    const domain = value.trim();
    if (!domain) return;
    add.mutate(domain, {
      onSuccess: () => {
        setValue('');
        notifySuccess('Domain added. New registrations from it are allowed.');
      },
      onError: (err) => notifyError(err.message),
    });
  };

  return (
    <Panel
      title="Who can register"
      description="Anyone with an email address on one of these domains can register for an account and starts as an Agent. Removing a domain only stops new registrations from it. People who already have an account keep it."
    >
      <form onSubmit={submit} className="flex flex-wrap items-end gap-3">
        <Field label="Add a domain" hint="For example example.com. A leading @ is fine." className="w-full max-w-xs">
          <Input value={value} onChange={(e) => setValue(e.target.value)} autoComplete="off" spellCheck={false} placeholder="example.com" />
        </Field>
        <Button type="submit" loading={add.isPending} disabled={!value.trim()}>
          Add domain
        </Button>
      </form>

      <ul className="mt-4 flex flex-col divide-y divide-line-subtle overflow-hidden rounded-panel border border-line bg-surface" aria-label="Domains that may register">
        {domains.map((d) => (
          <li key={d.domain} className="flex items-center justify-between gap-3 px-4 py-3">
            <span className="min-w-0 truncate font-medium text-ink">@{d.domain}</span>
            <Button variant="secondary" size="sm" onClick={() => setConfirm(d.domain)}>
              Remove
            </Button>
          </li>
        ))}
        {list.isLoading ? <li className="px-4 py-3 text-sm text-ink-muted">Loading.</li> : null}
        {!list.isLoading && domains.length === 0 ? (
          <li className="px-4 py-3 text-sm text-ink-muted">No domains are listed, so nobody new can register. Add one above.</li>
        ) : null}
      </ul>

      {list.isError ? (
        <p role="alert" className="mt-3 text-sm text-danger">
          {list.error instanceof Error ? list.error.message : 'The domains could not be loaded.'}
        </p>
      ) : null}

      <Dialog
        open={!!confirm}
        onOpenChange={(open) => {
          if (!open) setConfirm(null);
        }}
        title="Remove this domain?"
        description={`New people with an @${confirm ?? ''} address will no longer be able to register. Accounts that already exist are not affected.`}
        footer={
          <>
            <Button variant="secondary" onClick={() => setConfirm(null)}>
              Cancel
            </Button>
            <Button
              variant="danger"
              loading={remove.isPending}
              onClick={() =>
                confirm &&
                remove.mutate(confirm, {
                  onSuccess: () => {
                    setConfirm(null);
                    notifySuccess('Domain removed.');
                  },
                  onError: (err) => {
                    setConfirm(null);
                    notifyError(err.message);
                  },
                })
              }
            >
              Remove
            </Button>
          </>
        }
      />
    </Panel>
  );
}
