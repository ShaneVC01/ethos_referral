import { useCallback, useEffect, useMemo, useState } from 'react';
import { useBlocker } from 'react-router-dom';
import { Dialog } from '@/components/ui/overlays';
import { PageHeader } from '@/components/ui/page-header';
import { BROWSER_TAB_PANEL, BROWSER_TAB_STRIP, BROWSER_TAB_TRIGGER, TabsContent, TabsList, TabsTrigger, Tabs } from '@/components/ui/tabs';
import { CadenceTab } from './CadenceTab';
import { LookupsTab } from './LookupsTab';
import { SessionTab } from './SessionTab';
import { TemplatesTab } from './TemplatesTab';
import { NoticeTemplatesTab } from './NoticeTemplatesTab';
import { RolesTab } from './RolesTab';
import { UsersTab } from './UsersTab';
import type { TabProps } from './types';
import { Button } from '@/components/ui/button';
import { useAuth } from '@/app/auth';
import { canDo, type Permission } from '@/domain';

interface TabDef {
  key: string;
  label: string;
  Component: (props: TabProps) => JSX.Element;
  /** The permission that makes the tab available. The page itself opens for any of them (see SETTINGS_PERMISSIONS). */
  permission?: Permission;
}

// Each tab appears only for a role that may change what it holds, so the roles chosen in Roles and permissions decide
// which tabs a person sees. Settings.edit covers the Session tab (idle lock), the only settings the others do not own.
const TABS: TabDef[] = [
  { key: 'cadence', label: 'Contact timelines', Component: CadenceTab, permission: 'cadence.edit' },
  { key: 'templates', label: 'SMS templates', Component: TemplatesTab, permission: 'templates.edit' },
  { key: 'referrer-emails', label: 'Referrer emails', Component: NoticeTemplatesTab, permission: 'templates.edit' },
  { key: 'lookups', label: 'Clinics and orthodontists', Component: LookupsTab, permission: 'lookups.edit' },
  { key: 'users', label: 'Users', Component: UsersTab, permission: 'users.manage' },
  { key: 'roles', label: 'Roles and permissions', Component: RolesTab, permission: 'roles.manage' },
  { key: 'session', label: 'Session', Component: SessionTab, permission: 'settings.edit' },
];

export function SettingsPage() {
  const { user } = useAuth();
  const visibleTabs = TABS.filter((t) => !t.permission || canDo(user, t.permission));
  const [chosen, setActive] = useState('');
  // The first tab this person may use, until they pick another.
  const active = visibleTabs.some((t) => t.key === chosen) ? chosen : (visibleTabs[0]?.key ?? '');
  const [dirtyMap, setDirtyMap] = useState<Record<string, boolean>>({});

  const setTabDirty = useCallback((key: string, dirty: boolean) => {
    setDirtyMap((m) => (m[key] === dirty ? m : { ...m, [key]: dirty }));
  }, []);
  const handlers = useMemo(
    () => Object.fromEntries(TABS.map((t) => [t.key, (dirty: boolean) => setTabDirty(t.key, dirty)])) as Record<string, (dirty: boolean) => void>,
    [setTabDirty],
  );

  const anyDirty = Object.values(dirtyMap).some(Boolean);

  // Leaving the Settings page with unsaved edits asks first.
  const blocker = useBlocker(({ currentLocation, nextLocation }) => anyDirty && currentLocation.pathname !== nextLocation.pathname);

  useEffect(() => {
    if (!anyDirty) return;
    const onBeforeUnload = (event: BeforeUnloadEvent) => {
      event.preventDefault();
      event.returnValue = '';
    };
    window.addEventListener('beforeunload', onBeforeUnload);
    return () => window.removeEventListener('beforeunload', onBeforeUnload);
  }, [anyDirty]);

  return (
    <>
      <PageHeader title="Settings" description="Contact timelines, texts, clinics, users, roles and session. Changes apply to new work and are logged." />

      <Tabs value={active} onValueChange={setActive}>
        <TabsList aria-label="Settings sections" className={BROWSER_TAB_STRIP}>
          {visibleTabs.map((t) => (
            <TabsTrigger key={t.key} value={t.key} className={BROWSER_TAB_TRIGGER}>
              {t.label}
              {dirtyMap[t.key] ? <span className="sr-only"> (unsaved changes)</span> : null}
              {dirtyMap[t.key] ? <span aria-hidden="true" className="ml-1 size-1.5 rounded-pill bg-warn" /> : null}
            </TabsTrigger>
          ))}
        </TabsList>
        {visibleTabs.map(({ key, Component }) => (
          <TabsContent key={key} value={key} forceMount className={`${BROWSER_TAB_PANEL} outline-none data-[state=inactive]:hidden`}>
            <Component onDirtyChange={handlers[key] ?? (() => undefined)} />
          </TabsContent>
        ))}
      </Tabs>

      <Dialog
        open={blocker.state === 'blocked'}
        onOpenChange={(open) => {
          if (!open) blocker.reset?.();
        }}
        title="Leave with unsaved changes?"
        description="Some settings have changes that are not saved yet. Leaving now discards them."
        footer={
          <>
            <Button variant="secondary" onClick={() => blocker.reset?.()}>
              Keep editing
            </Button>
            <Button variant="danger" onClick={() => blocker.proceed?.()}>
              Discard and leave
            </Button>
          </>
        }
      />
    </>
  );
}
