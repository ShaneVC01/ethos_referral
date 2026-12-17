import { useMemo, useState, type FormEvent } from 'react';
import type { ColumnDef } from '@tanstack/react-table';
import { useAuth, ROLE_LABELS } from '@/app/auth';
import { Badge } from '@/components/ui/badges';
import { Button } from '@/components/ui/button';
import { DataTable } from '@/components/ui/data-table';
import { Field, Input, Select } from '@/components/ui/forms';
import { Dialog } from '@/components/ui/overlays';
import { Panel } from '@/components/ui/surfaces';
import { notifyError, notifySuccess } from '@/components/ui/toast';
import { useCreateUser, useDeleteUser, useRoles, useSetUserRole, useSetUserStatus, useUpdateUser, useUserDeleteCheck, useUsers } from '@/data/hooks';
import type { UserSortField } from '@/data/repository';
import { useDebouncedValue, useServerList } from '@/data/use-server-list';
import { formatDateTime, STAFF_ROLES, type AppUser, type AppUserStatus, type StaffRole } from '@/domain';
import { RegistrationDomainsPanel } from './RegistrationDomainsPanel';
import type { TabProps } from './types';

/**
 * Everyone in the system, in one list. An Administrator can add a person before they register (name, email, role and
 * the initials the import and work queues use). When that email registers, the login attaches to the same profile. Here
 * an Administrator also changes a role, edits details or switches someone off. The database refuses anything a caller
 * may not do, so the controls here are a convenience: it also stops you changing your own role, deactivating yourself
 * or removing the last active Administrator.
 */
export function UsersTab({ onDirtyChange }: TabProps) {
  // Nothing on this tab is held as a draft: every change is saved at once.
  void onDirtyChange;
  const { user } = useAuth();
  const setRole = useSetUserRole();
  const setStatus = useSetUserStatus();
  const deleteUser = useDeleteUser();
  const roles = useRoles();
  const [search, setSearch] = useState('');
  const [role, setRoleFilter] = useState<StaffRole | ''>('');
  const [status, setStatusFilter] = useState<AppUserStatus | ''>('');
  const [confirm, setConfirm] = useState<AppUser | null>(null);
  const [deleting, setDeleting] = useState<AppUser | null>(null);
  const deleteCheck = useUserDeleteCheck(deleting?.id ?? null);
  const linked = deleteCheck.data ?? 0;
  const [editing, setEditing] = useState<AppUser | 'new' | null>(null);

  const isSelf = (row: AppUser) => row.id === user?.id;
  const roleLabel = (key: StaffRole) => roles.data?.find((r) => r.key === key)?.label ?? ROLE_LABELS[key];
  const who = (row: AppUser) => row.name ?? row.email ?? 'This person';

  const changeRole = (row: AppUser, next: StaffRole) =>
    setRole.mutate(
      { userId: row.id, role: next },
      {
        onSuccess: () => notifySuccess(`${who(row)} is now ${roleLabel(next)}.`),
        onError: (e) => notifyError(e.message),
      },
    );

  const applyStatus = (row: AppUser) => {
    const next: AppUserStatus = row.status === 'active' ? 'deactivated' : 'active';
    setStatus.mutate(
      { userId: row.id, status: next },
      {
        onSuccess: ({ warning }) => {
          setConfirm(null);
          notifySuccess(next === 'active' ? 'Account reactivated.' : 'Account deactivated.');
          if (warning) notifyError(warning);
        },
        onError: (e) => {
          setConfirm(null);
          notifyError(e.message);
        },
      },
    );
  };

  const applyDelete = (row: AppUser) =>
    deleteUser.mutate(row.id, {
      onSuccess: () => {
        setDeleting(null);
        notifySuccess(`${who(row)} was deleted.`);
      },
      onError: (e) => {
        setDeleting(null);
        notifyError(e.message);
      },
    });

  const columns = useMemo<ColumnDef<AppUser, unknown>[]>(
    () => [
      {
        id: 'name',
        header: 'Name',
        size: 240,
        accessorFn: (r) => (r.name ?? r.email ?? '').toLowerCase(),
        meta: { sortField: 'name' },
        cell: ({ row }) => (
          <div className="min-w-0">
            <p className="truncate font-medium text-ink">{who(row.original)}</p>
            <p className="truncate text-sm text-ink-muted">{row.original.email ?? 'No email yet'}</p>
          </div>
        ),
      },
      {
        id: 'initials',
        header: 'Initials',
        size: 90,
        enableSorting: false,
        cell: ({ row }) => <span className="tabular font-medium text-ink">{row.original.initials}</span>,
      },
      {
        id: 'role',
        header: 'Role',
        size: 170,
        accessorFn: (r) => r.role,
        meta: { sortField: 'role' },
        cell: ({ row }) => (
          <Select
            aria-label={`Role for ${who(row.original)}`}
            value={row.original.role}
            disabled={isSelf(row.original) || setRole.isPending}
            onChange={(e) => changeRole(row.original, e.target.value as StaffRole)}
            className="w-40"
          >
            {(roles.data?.map((r) => r.key) ?? [...STAFF_ROLES]).map((key) => (
              <option key={key} value={key}>
                {roleLabel(key)}
              </option>
            ))}
          </Select>
        ),
      },
      {
        id: 'status',
        header: 'Status',
        size: 120,
        accessorFn: (r) => r.status,
        meta: { sortField: 'status' },
        cell: ({ row }) =>
          row.original.status !== 'active' ? (
            <Badge tone="neutral" icon="ban">Deactivated</Badge>
          ) : row.original.pending ? (
            <Badge tone="info" icon="clock" title="Added by an administrator. They join this profile when they register with this email.">Pending registration</Badge>
          ) : (
            <Badge tone="success" icon="check">Active</Badge>
          ),
      },
      {
        id: 'lastSignIn',
        header: 'Last sign in',
        size: 170,
        accessorFn: (r) => r.lastSignInAt ?? undefined,
        meta: { sortField: 'lastSignIn' },
        cell: ({ row }) =>
          row.original.lastSignInAt ? <span className="tabular">{formatDateTime(row.original.lastSignInAt)}</span> : <span className="text-ink-muted">{row.original.pending ? 'Not registered' : 'Not yet'}</span>,
      },
      {
        id: 'actions',
        header: () => <span className="sr-only">Actions</span>,
        size: 300,
        enableSorting: false,
        cell: ({ row }) => (
          <div className="flex items-center gap-2">
            <Button variant="secondary" size="sm" onClick={() => setEditing(row.original)}>
              Edit
            </Button>
            {isSelf(row.original) ? (
              <span className="text-sm text-ink-muted">You</span>
            ) : (
              <>
                <Button variant="secondary" size="sm" onClick={() => setConfirm(row.original)}>
                  {row.original.status === 'active' ? 'Deactivate' : 'Reactivate'}
                </Button>
                <Button variant="secondary" size="sm" onClick={() => setDeleting(row.original)}>
                  Delete
                </Button>
              </>
            )}
          </div>
        ),
      },
    ],
    // The cell closures read the latest roles and pending state through these.
    // eslint-disable-next-line react-hooks/exhaustive-deps
    [roles.data, setRole.isPending, user?.email, user?.id],
  );

  const debouncedSearch = useDebouncedValue(search.trim());
  const list = useServerList<UserSortField, AppUser>({
    columns,
    initialSorting: [{ id: 'name', desc: false }],
    resetOn: [debouncedSearch, role, status],
  });
  const query = useUsers({
    search: debouncedSearch || undefined,
    role: role || undefined,
    status: status || undefined,
    orderBy: list.orderBy,
    offset: list.offset,
    limit: list.limit,
  });
  const total = query.data?.total ?? 0;

  return (
    <div className="flex flex-col gap-6">
      <Panel
        title="Users"
        description="Add people before they register: give their name, email, role and initials. The initials match the referral tracker import and assign work, so keep them the same as the tracker. When they register with that email they join this profile. Anyone else who registers starts as an Agent. What each role can do is set under Roles and permissions. Changes apply straight away."
      >
        <div className="mb-4 flex flex-wrap items-center gap-3">
          <Input
            type="search"
            aria-label="Search users"
            placeholder="Search name, initials or email"
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            className="w-full max-w-xs"
          />
          <Select aria-label="Filter by role" value={role} onChange={(e) => setRoleFilter(e.target.value as StaffRole | '')} className="w-44">
            <option value="">All roles</option>
            {(roles.data?.map((r) => r.key) ?? [...STAFF_ROLES]).map((key) => (
              <option key={key} value={key}>
                {roleLabel(key)}
              </option>
            ))}
          </Select>
          <Select aria-label="Filter by status" value={status} onChange={(e) => setStatusFilter(e.target.value as AppUserStatus | '')} className="w-44">
            <option value="">All statuses</option>
            <option value="active">Active</option>
            <option value="deactivated">Deactivated</option>
          </Select>
          <Button className="ml-auto" onClick={() => setEditing('new')}>
            Add user
          </Button>
        </div>

        <div className="flex min-h-[14rem] flex-col overflow-hidden rounded-panel border border-line bg-surface">
          <DataTable<AppUser>
            caption="Users"
            data={query.data?.items ?? []}
            columns={columns}
            getRowId={(r) => r.id}
            loading={query.isLoading}
            sorting={list.sorting}
            onSortingChange={list.setSorting}
            pagination={list.pagination(total)}
            itemNoun="users"
            emptyState={<p className="p-6 text-center text-base text-ink-muted">No users match.</p>}
            className="min-h-[14rem]"
          />
        </div>

        {query.isError ? (
          <p role="alert" className="mt-3 text-sm text-danger">
            {query.error instanceof Error ? query.error.message : 'The users could not be loaded.'}
          </p>
        ) : null}

        <Dialog
          open={!!confirm}
          onOpenChange={(open) => {
            if (!open) setConfirm(null);
          }}
          title={confirm?.status === 'active' ? 'Deactivate this account?' : 'Reactivate this account?'}
          description={
            confirm?.status === 'active'
              ? `${confirm ? who(confirm) : ''} will be signed out and will not be able to sign in or see any data until you reactivate the account.`
              : `${confirm ? who(confirm) : ''} will be able to sign in again with their current role.`
          }
          footer={
            <>
              <Button variant="secondary" onClick={() => setConfirm(null)}>
                Cancel
              </Button>
              <Button
                variant={confirm?.status === 'active' ? 'danger' : 'primary'}
                loading={setStatus.isPending}
                onClick={() => confirm && applyStatus(confirm)}
              >
                {confirm?.status === 'active' ? 'Deactivate' : 'Reactivate'}
              </Button>
            </>
          }
        />
        <Dialog
          open={!!deleting}
          onOpenChange={(open) => {
            if (!open) setDeleting(null);
          }}
          title={deleteCheck.isPending ? 'Delete this user?' : linked > 0 ? 'This user cannot be deleted' : 'Delete this user?'}
          description={
            deleteCheck.isPending
              ? 'Checking for referrals and contacts linked to this person.'
              : deleteCheck.isError
                ? 'The check could not be completed. Close this and try again.'
                : linked > 0
                  ? `${deleting ? who(deleting) : 'This person'} has ${linked} record${linked === 1 ? '' : 's'} linked to them, such as referrals they own or created and contacts they logged. Deleting them would break those records, so they cannot be deleted.${deleting?.status === 'active' ? ' You can deactivate them instead, which stops them signing in and keeps their history.' : ''}`
                  : `Are you sure you want to delete ${deleting ? who(deleting) : 'this person'}? Their profile and their login are removed for good. This cannot be undone.`
          }
          footer={
            <>
              <Button variant="secondary" onClick={() => setDeleting(null)}>
                {linked > 0 ? 'Close' : 'Cancel'}
              </Button>
              {deleteCheck.isSuccess && linked > 0 && deleting?.status === 'active' ? (
                <Button
                  variant="danger"
                  onClick={() => {
                    const row = deleting;
                    setDeleting(null);
                    setConfirm(row);
                  }}
                >
                  Deactivate
                </Button>
              ) : null}
              {deleteCheck.isSuccess && linked === 0 ? (
                <Button variant="danger" loading={deleteUser.isPending} onClick={() => deleting && applyDelete(deleting)}>
                  Delete user
                </Button>
              ) : null}
            </>
          }
        />
        <PersonDialog key={editing === 'new' ? 'new' : (editing?.id ?? 'closed')} editing={editing} onClose={() => setEditing(null)} />
      </Panel>
      <RegistrationDomainsPanel />
    </div>
  );
}

/** Add a person (before they register) or edit one. The email is only editable until they register. */
function PersonDialog({ editing, onClose }: { editing: AppUser | 'new' | null; onClose: () => void }) {
  const roles = useRoles();
  const create = useCreateUser();
  const update = useUpdateUser();
  const person = editing && editing !== 'new' ? editing : null;
  const [firstName, setFirstName] = useState(person?.firstName ?? '');
  const [lastName, setLastName] = useState(person?.lastName ?? '');
  const [initials, setInitials] = useState(person?.initials ?? '');
  const [email, setEmail] = useState(person?.email ?? '');
  const [role, setRole] = useState<StaffRole>('agent');
  const emailLocked = !!person && !person.pending;
  const pending = create.isPending || update.isPending;

  const done = (message: string) => {
    notifySuccess(message);
    onClose();
  };
  const submit = (e: FormEvent) => {
    e.preventDefault();
    if (person) {
      update.mutate(
        { id: person.id, patch: { firstName, lastName, initials, ...(emailLocked ? {} : { email }) } },
        { onSuccess: () => done('Details saved.'), onError: (err) => notifyError(err.message) },
      );
    } else {
      create.mutate(
        { firstName, lastName, email, role, initials: initials || undefined },
        { onSuccess: () => done('User added. They join this profile when they register with that email.'), onError: (err) => notifyError(err.message) },
      );
    }
  };

  return (
    <Dialog
      open={!!editing}
      onOpenChange={(open) => {
        if (!open) onClose();
      }}
      title={person ? 'Edit details' : 'Add a user'}
      description={
        person
          ? 'Changing initials affects future imports and new assignments. Work already recorded keeps its owner.'
          : 'They do not need to have registered yet. When they register with this email they join this profile.'
      }
      footer={
        <>
          <Button variant="secondary" onClick={onClose}>
            Cancel
          </Button>
          <Button type="submit" form="person-form" loading={pending} disabled={!firstName.trim() || (!person && !email.trim())}>
            {person ? 'Save' : 'Add user'}
          </Button>
        </>
      }
    >
      <form id="person-form" onSubmit={submit} className="flex flex-col gap-4">
        <div className="grid gap-4 sm:grid-cols-2">
          <Field label="First name" required hint="Used in texts as {userFirstName}.">
            <Input value={firstName} onChange={(e) => setFirstName(e.target.value)} autoComplete="off" />
          </Field>
          <Field label="Last name">
            <Input value={lastName} onChange={(e) => setLastName(e.target.value)} autoComplete="off" />
          </Field>
        </div>
        <Field
          label="Initials"
          hint="Letters only, for example JM. Matches the referral tracker and assigns work. Leave blank to create them from the name."
          required={!!person}
        >
          <Input value={initials} onChange={(e) => setInitials(e.target.value.toUpperCase())} maxLength={8} autoComplete="off" spellCheck={false} />
        </Field>
        <Field label="Email" required={!person} hint={emailLocked ? 'They have registered, so their email follows their sign in.' : undefined}>
          <Input type="email" value={email} onChange={(e) => setEmail(e.target.value)} disabled={emailLocked} autoComplete="off" spellCheck={false} />
        </Field>
        {person ? null : (
          <Field label="Role">
            <Select value={role} onChange={(e) => setRole(e.target.value as StaffRole)}>
              {(roles.data?.map((r) => r.key) ?? [...STAFF_ROLES]).map((key) => (
                <option key={key} value={key}>
                  {roles.data?.find((r) => r.key === key)?.label ?? ROLE_LABELS[key]}
                </option>
              ))}
            </Select>
          </Field>
        )}
      </form>
    </Dialog>
  );
}
