import { useState } from 'react';
import { Button } from '@/components/ui/button';
import { Panel } from '@/components/ui/surfaces';
import { notifyError } from '@/components/ui/toast';
import { useLinkReferrers } from '@/data/hooks';
import type { LinkReferrersResult } from '@/domain';
import { count } from './ImportReview';

/** What a link run did, and the typed names still waiting for a referrer. */
export function LinkResultView({ result }: { result: LinkReferrersResult }) {
  return (
    <div className="space-y-3 text-sm">
      <p className="tabular-nums" role="status">
        {count(result.linked)} {result.linked === 1 ? 'referral was' : 'referrals were'} linked to a referrer.{' '}
        {result.remaining === 0
          ? 'Every referral with a referrer name is now linked.'
          : `${count(result.remaining)} ${result.remaining === 1 ? 'referral still holds' : 'referrals still hold'} a typed name${
              result.ambiguous > 0 ? `, ${count(result.ambiguous)} of them because the name fits more than one referrer` : ''
            }.`}
      </p>
      {result.names.length > 0 ? (
        <>
          <p className="text-[var(--color-ink-muted)]">
            These names stay as typed. A name links only when the last name and first name match one referrer exactly, so a name with no comma, a practice name or a spelling difference is left. Open the referral and pick the referrer from the list to link it by hand. Showing the {count(result.names.length)} most common.
          </p>
          <ul className="max-h-72 divide-y divide-[var(--color-line-subtle)] overflow-y-auto rounded-[var(--radius-panel)] border border-[var(--color-line)]">
            {result.names.map((n) => (
              <li key={n.name} className="flex items-center justify-between gap-3 px-3 py-2">
                <span className="min-w-0 truncate">{n.name}</span>
                <span className="shrink-0 tabular-nums text-[var(--color-ink-muted)]">{count(n.referrals)}</span>
              </li>
            ))}
          </ul>
        </>
      ) : null}
    </div>
  );
}

/** Links typed referrer names to the Referrer Master on demand. Safe to run again at any time. */
export function LinkReferrersPanel() {
  const link = useLinkReferrers();
  const [result, setResult] = useState<LinkReferrersResult | null>(null);

  const run = async () => {
    try {
      setResult(await link.mutateAsync());
    } catch (error) {
      notifyError(error instanceof Error ? error.message : 'The referrals could not be linked. Try again.');
    }
  };

  return (
    <Panel
      title="Link referrals to referrers"
      description="A tracker import keeps the referrer as typed text until the Referrer Master holds that person. Load the Referrer Master first, then link."
      actions={
        <Button variant="secondary" size="sm" loading={link.isPending} onClick={() => void run()}>
          Link referrals now
        </Button>
      }
    >
      {result ? (
        <LinkResultView result={result} />
      ) : (
        <p className="text-sm text-[var(--color-ink-muted)]">Referrals that already have a referrer are not changed. Loading the Referrer Master runs this for you.</p>
      )}
    </Panel>
  );
}
