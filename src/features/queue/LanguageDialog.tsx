import { useState } from 'react';
import type { Referral } from '@/domain';
import { Button } from '@/components/ui/button';
import { Field, Input } from '@/components/ui/forms';
import { Dialog } from '@/components/ui/overlays';
import { notifyError, notifySuccess } from '@/components/ui/toast';
import { useSetLanguage } from '@/data/hooks';
import { useSessionUser } from './queue-hooks';

/** Sets, changes or clears the language support flag. The language is always recorded with the flag. */
export function LanguageDialog({ referral, open, onOpenChange }: { referral: Referral; open: boolean; onOpenChange: (open: boolean) => void }) {
  const user = useSessionUser();
  const setLanguage = useSetLanguage();
  const isSet = referral.flags.languageSupport;
  const [language, setLanguageText] = useState(referral.languageNote ?? '');
  const [error, setError] = useState<string | undefined>();

  const save = async (value: string) => {
    if (!user) return;
    try {
      await setLanguage.mutateAsync({ id: referral.id, language: value, actorId: user.id });
      notifySuccess(value ? 'Language saved' : 'Language support cleared');
      onOpenChange(false);
    } catch (err) {
      notifyError(err instanceof Error ? err.message : 'The language could not be saved.');
    }
  };

  const submit = () => {
    if (!language.trim()) {
      setError('Enter the language, so an interpreter can be arranged.');
      document.getElementById('language-note')?.focus();
      return;
    }
    setError(undefined);
    void save(language.trim());
  };

  return (
    <Dialog
      open={open}
      onOpenChange={onOpenChange}
      title={isSet ? 'Language support' : 'Add language support'}
      description="Shows on the referral so the team can book an interpreter before the first appointment."
      footer={
        <>
          <Button variant="secondary" onClick={() => onOpenChange(false)}>
            Cancel
          </Button>
          {isSet ? (
            <Button variant="secondary" loading={setLanguage.isPending} onClick={() => void save('')}>
              Clear language support
            </Button>
          ) : null}
          <Button variant="primary" loading={setLanguage.isPending} onClick={submit}>
            Save
          </Button>
        </>
      }
    >
      <Field label="Language" required error={error} hint="For example Vietnamese or Auslan.">
        <Input id="language-note" maxLength={60} value={language} onChange={(e) => setLanguageText(e.target.value)} aria-invalid={!!error} />
      </Field>
    </Dialog>
  );
}
