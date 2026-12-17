import { useState } from 'react';
import { Link } from 'react-router-dom';
import { Badge } from '@/components/ui/badges';
import { Button } from '@/components/ui/button';
import { Combobox, type ComboboxOption } from '@/components/ui/combobox';
import { Field } from '@/components/ui/forms';
import { KeyValue, Panel } from '@/components/ui/surfaces';
import { notifyError, notifySuccess } from '@/components/ui/toast';
import { usePractice, useReferrer, useReferrerSearch, useUpdateReferralDetails } from '@/data/hooks';
import { ReferrerFormSheet } from '@/features/referrers/ReferrerForm';
import { CAPABILITY_REASONS, canDo, formatAuMobile, type Referral } from '@/domain';
import { useSessionUser } from './queue-hooks';

/** The first word is the first name, the rest the last name. Used to start the new referrer form from typed text. */
function splitName(name: string): { firstName: string; lastName: string } {
  const parts = name.trim().split(/\s+/).filter(Boolean);
  return { firstName: parts[0] ?? '', lastName: parts.slice(1).join(' ') };
}

const phoneText = (p: string | null | undefined) => (p ? <span className="tabular">{formatAuMobile(p)}</span> : <span className="text-ink-muted">Not recorded</span>);
const textOrNone = (t: string | null | undefined) => (t?.trim() ? t : <span className="text-ink-muted">Not recorded</span>);

/**
 * The referrer on a referral, laid out like the Patient panel. When the referral is linked to the Referrer Master the details
 * come from the master. When it is not, the details typed on the form are shown with a small "not matched" marker, and staff
 * can find an existing referrer to link or add the typed details as a new referrer (which links it).
 */
export function ReferrerPanel({ referral: r }: { referral: Referral }) {
  const user = useSessionUser();
  const referrer = useReferrer(r.referrerId ?? undefined);
  const practice = usePractice(referrer.data?.practiceId);
  const update = useUpdateReferralDetails();
  const [finding, setFinding] = useState(false);
  const [query, setQuery] = useState('');
  const [creating, setCreating] = useState(false);
  const [error, setError] = useState<string | undefined>();
  const search = useReferrerSearch(query, finding);

  const canEdit = canDo(user, 'referral.edit');
  const canCreate = canEdit && canDo(user, 'referrer.create');
  const link = (id: string) =>
    update.mutateAsync({ id: r.id, patch: { referrerId: id }, actorId: user?.id ?? '' }).then(
      () => {
        setFinding(false);
        setError(undefined);
        notifySuccess('Referrer linked.');
      },
      (e: unknown) => setError(e instanceof Error ? e.message : 'The referrer could not be saved.'),
    );

  const master = referrer.data;
  // A saved "no typed referrer" can come back as an empty name, so only a name counts.
  const typed = !r.referrerId && r.referrerText?.name?.trim() ? r.referrerText : null;
  const options: ComboboxOption<string>[] = (search.data ?? []).map((ref) => ({
    value: ref.id,
    label: `${ref.firstName} ${ref.lastName}`.trim(),
    description: [ref.type, ref.segment].filter(Boolean).join(', '),
  }));

  return (
    <Panel title="Referrer" description={r.referrerId ? undefined : 'From the referral form. Not linked to the Referrer Master yet.'}>
      <div className="flex flex-col gap-4">
        {master ? (
          <KeyValue
            columns={2}
            items={[
              {
                label: 'Name',
                value: (
                  <Link to={`/referrers/${master.id}`} className="text-accent underline underline-offset-4">
                    {`${master.title ?? ''} ${master.firstName} ${master.lastName}`.trim()}
                  </Link>
                ),
              },
              { label: 'Practice', value: textOrNone(practice.data?.name) },
              { label: 'Phone', value: phoneText(master.phone ?? practice.data?.phone) },
              { label: 'Email', value: textOrNone(master.email ?? practice.data?.email) },
              { label: 'Address', value: textOrNone(master.address ?? practice.data?.address) },
            ]}
          />
        ) : r.referrerId ? (
          <p className="text-base text-ink-muted">{referrer.isPending ? 'Loading the referrer.' : 'This referrer could not be found.'}</p>
        ) : typed ? (
          <>
            <div>
              <Badge tone="warning" icon="alert">
                Not matched to a referrer record
              </Badge>
            </div>
            <KeyValue
              columns={2}
              items={[
                { label: 'Name', value: <span className="text-ink-muted">{typed.name}</span> },
                { label: 'Phone', value: phoneText(typed.phone) },
                { label: 'Email', value: textOrNone(typed.email) },
                { label: 'Address', value: textOrNone(typed.address) },
              ]}
            />
          </>
        ) : (
          <div>
            <Badge tone="warning" icon="alert">
              No referrer recorded
            </Badge>
          </div>
        )}

        {canEdit ? (
          finding ? (
            <div
              className="flex min-w-0 flex-col gap-2"
              onKeyDown={(e) => {
                if (e.key === 'Escape') {
                  e.stopPropagation();
                  setFinding(false);
                  setError(undefined);
                }
              }}
            >
              <Field label="Find a referrer" hint="Search by name, practice or suburb. At least 2 letters. Choosing one links this referral." error={error} id="referrer-find">
                <Combobox<string>
                  label="Referrer"
                  value={r.referrerId}
                  selectedLabel={undefined}
                  options={options}
                  loading={search.isFetching}
                  onInputChange={setQuery}
                  placeholder="Start typing a name or practice"
                  emptyText="No referrer matches that. Try another spelling, or add them as a new referrer."
                  onChange={(id) => {
                    if (id && id !== r.referrerId) void link(id);
                    else setFinding(false);
                  }}
                />
              </Field>
              <div>
                <Button variant="ghost" size="sm" onClick={() => setFinding(false)}>
                  Cancel
                </Button>
              </div>
            </div>
          ) : (
            <div className="flex flex-wrap gap-2">
              <Button variant="secondary" size="sm" icon="search" onClick={() => setFinding(true)}>
                {r.referrerId ? 'Change referrer' : 'Find existing referrer'}
              </Button>
              {!r.referrerId && canCreate ? (
                <Button variant="secondary" size="sm" icon="plus" onClick={() => setCreating(true)}>
                  Create new referrer
                </Button>
              ) : null}
            </div>
          )
        ) : (
          <p className="text-sm text-ink-muted">{CAPABILITY_REASONS['referral.edit']}</p>
        )}
      </div>

      {creating ? (
        <ReferrerFormSheet
          open
          onOpenChange={(o) => !o && setCreating(false)}
          prefill={{ ...splitName(typed?.name ?? ''), phone: typed?.phone ?? '', email: typed?.email ?? '', address: typed?.address ?? '' }}
          onSaved={(saved) => {
            setCreating(false);
            void link(saved.id).catch(() => notifyError('The referrer was added, but linking it failed. Find them and link them.'));
          }}
        />
      ) : null}
    </Panel>
  );
}
