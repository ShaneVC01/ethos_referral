import type { DataRepository } from './repository';
import { createSupabaseRepository } from './supabase';

export * from './repository';

/** The single repository instance used by the UI through data/hooks.ts. Every call goes to the Supabase project. */
export const data: DataRepository = createSupabaseRepository();
