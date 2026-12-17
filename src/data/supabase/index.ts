/**
 * Supabase adapter. Typed to the DataRepository contract.
 * Done: users and roles (Phase 1); lookups, staff, settings, text templates and the audit list (Phase 2a, ./reference.ts);
 * referrers, practices, Edge history and referrer notices (Phase 2b, ./referrers.ts);
 * referrals, the contact log and attachments (Phase 2c, ./referrals.ts); the texts (./messages.ts); the tracker import (./imports.ts);
 * the dashboard (./dashboard.ts). Every method of DataRepository is implemented here, and the type checker keeps it that way.
 * Everything runs on the server: each call is one function in the `api` schema (src/lib/supabase.ts), and the
 * database decides what the signed in user may see or do. Nothing here filters or checks rights in the browser.
 */
import type { DataRepository, Page, RegistrationDomain, UserQuery } from '@/data/repository';
import { AppUserSchema, RolesMatrixSchema, type AppUser, type RoleInfo } from '@/domain';
import { getSupabase, rpc, toUserError } from '@/lib/supabase';
import { audit, lookups, settings, smsTemplates, staff } from './reference';
import { smsActions, smsList } from './messages';
import { contacts, referrals } from './referrals';
import { dashboard } from './dashboard';
import { imports, matchNames } from './imports';
import { referrers } from './referrers';

async function listUsers(query: UserQuery): Promise<Page<AppUser>> {
  const res = await rpc<{ items: unknown[]; total: number; offset: number; limit: number }>('users_list', {
    p_query: {
      search: query.search,
      role: query.role,
      status: query.status,
      sort: query.orderBy?.field,
      desc: query.orderBy?.desc,
      offset: query.offset,
      limit: query.limit,
    },
  });
  return { items: res.items.map((i) => AppUserSchema.parse(i)), total: res.total, offset: res.offset, limit: res.limit };
}

/**
 * Deactivating also bans the sign in on the auth side, which only the service role may do, so that step runs in the
 * admin-set-user-status Edge Function. The function checks the caller's rights itself and writes the profile change.
 */
async function setUserStatus(userId: string, status: 'active' | 'deactivated'): Promise<{ warning?: string }> {
  const { data, error } = await getSupabase().functions.invoke<{ warning?: string }>('admin-set-user-status', {
    body: { userId, status },
  });
  if (error) {
    // A non 2xx answer carries our plain message in the response body.
    const ctx = (error as { context?: Response }).context;
    if (ctx && typeof ctx.json === 'function') {
      const body = (await ctx.json().catch(() => null)) as { error?: string } | null;
      if (body?.error) throw new Error(body.error);
    }
    throw toUserError(null, 'Could not change that account. Please try again.');
  }
  return { warning: data?.warning };
}

export function createSupabaseRepository(): DataRepository {
  return {
    users: {
      list: listUsers,
      registrationDomains: async () => (await rpc<{ items: RegistrationDomain[] }>('registration_domains_list')).items,
      addRegistrationDomain: async (domain) => {
        await rpc('registration_domain_add', { p_domain: domain });
      },
      removeRegistrationDomain: async (domain) => {
        await rpc('registration_domain_remove', { p_domain: domain });
      },
      roles: async () => (await rpc<{ items: RoleInfo[] }>('roles_list')).items,
      rolesMatrix: async () => RolesMatrixSchema.parse(await rpc<unknown>('roles_matrix')),
      setRolePermissions: async (role, permissions) => {
        await rpc('role_permissions_set', { p_role: role, p_permissions: permissions });
      },
      setRole: async (userId, role) => {
        await rpc('user_set_role', { p_user: userId, p_role: role });
      },
      setStatus: setUserStatus,
      deleteCheck: (userId) => rpc<number>('user_delete_check', { p_user: userId }),
      delete: async (userId) => {
        await rpc('user_delete', { p_user: userId });
      },
      create: async (input) => {
        await rpc('users_create', { p_first_name: input.firstName, p_last_name: input.lastName, p_email: input.email, p_role: input.role, p_initials: input.initials || null });
      },
      update: async (id, patch) => {
        await rpc('users_update', { p_id: id, p_patch: patch });
      },
    },
    referrals,
    contacts,
    sms: {
      templates: smsTemplates.list,
      saveTemplate: smsTemplates.save,
      createTemplate: (input) => smsTemplates.create(input),
      deleteTemplate: (key) => smsTemplates.remove(key),
      list: smsList,
      ...smsActions,
    },
    referrers: {
      ...referrers,
      matchNames,
    },
    lookups,
    staff,
    imports,
    settings,
    audit,
    dashboard,
  };
}
