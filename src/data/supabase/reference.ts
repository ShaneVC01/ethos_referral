/**
 * Supabase adapter: reference data (lookups, staff, settings, text templates) and the audit list.
 * Each method is one call to a function in the `api` schema (supabase/migrations/0006). The database checks the
 * permission and returns what the signed in person may see. Results are parsed with zod schemas, so a
 * change that breaks the shape fails loudly here.
 *
 *  actorId arguments stay in the repository interface. Supabase ignores them: the actor is
 * always the signed in user's own token.
 */
import { z } from 'zod';
import { PAGE_SIZE, type AuditRepository, type LookupRepository, type Lookups, type SettingsRepository, type StaffRepository } from '@/data/repository';
import {
  AppSettingsSchema,
  AuditEntrySchema,
  ClinicAliasSchema,
  ClinicSchema,
  OrthoAliasSchema,
  OrthodontistSchema,
  RosterEntrySchema,
  SmsTemplateSchema,
  StaffSchema,
  type SmsTemplate,
} from '@/domain';
import { rpc } from '@/lib/supabase';

const LookupsSchema = z.object({
  clinics: z.array(ClinicSchema),
  clinicAliases: z.array(ClinicAliasSchema),
  orthodontists: z.array(OrthodontistSchema),
  orthoAliases: z.array(OrthoAliasSchema),
  roster: z.array(RosterEntrySchema),
  staff: z.array(StaffSchema),
});

const CoaxLocationRowSchema = z.object({
  coaxLocationId: z.string(),
  name: z.string(),
  address: z.string().nullable(),
  phone: z.string().nullable(),
  active: z.boolean(),
  suggestedClinicId: z.string().nullable(),
  suggestedClinicName: z.string().nullable(),
  clinicId: z.string().nullable(),
  clinicName: z.string().nullable(),
  confirmedAt: z.string().nullable(),
  lastSeenAt: z.string().nullable(),
});

const CoaxLocationPageSchema = z.object({
  page: z.number(),
  pageSize: z.number(),
  total: z.number(),
  unmatched: z.number(),
  rows: z.array(CoaxLocationRowSchema),
});

export const lookups: LookupRepository = {
  get: async () => LookupsSchema.parse(await rpc('lookups_get')) as Lookups,
  update: async (patch) => LookupsSchema.parse(await rpc('lookups_update', { p_patch: patch })) as Lookups,
  coaxLocations: async (query) => {
    // The server pages by number (from 1), the screens by offset, so convert here.
    const pageSize = query.limit ?? PAGE_SIZE;
    const page = Math.floor((query.offset ?? 0) / pageSize) + 1;
    const res = CoaxLocationPageSchema.parse(await rpc('coax_locations_list', { p_query: { page, pageSize } }));
    return { items: res.rows, total: res.total, unmatched: res.unmatched, offset: (res.page - 1) * res.pageSize, limit: res.pageSize };
  },
  confirmCoaxLocation: async (input) => {
    await rpc('coax_location_confirm', { p_input: input });
  },
};

const StaffListSchema = z.array(StaffSchema);

export const staff: StaffRepository = {
  list: async () => StaffListSchema.parse(await rpc('staff_list')),
};

export const settings: SettingsRepository = {
  get: async () => AppSettingsSchema.parse(await rpc('settings_get')),
  update: async (patch) => AppSettingsSchema.parse(await rpc('settings_update', { p_patch: patch })),
};

const SmsTemplateListSchema = z.array(SmsTemplateSchema);

export const smsTemplates = {
  list: async (): Promise<SmsTemplate[]> => SmsTemplateListSchema.parse(await rpc('sms_templates_list')),
  save: async (template: SmsTemplate): Promise<SmsTemplate> =>
    SmsTemplateSchema.parse(await rpc('sms_template_save', { p_key: template.key, p_name: template.name, p_body: template.body })),
  create: async (input: { name: string; body: string }): Promise<SmsTemplate> =>
    SmsTemplateSchema.parse(await rpc('sms_template_create', { p_name: input.name, p_body: input.body })),
  remove: async (key: string): Promise<void> => {
    await rpc('sms_template_delete', { p_key: key });
  },
};

const AuditListSchema = z.array(AuditEntrySchema);

export const audit: AuditRepository = {
  list: async (query) => AuditListSchema.parse(await rpc('audit_list', { p_query: query })),
};
