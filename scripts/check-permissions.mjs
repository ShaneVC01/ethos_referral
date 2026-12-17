/**
 * Checks that the permission list in the app (src/domain/permissions.ts) matches the database seed
 * (supabase/migrations/0004_reference_data.sql): the same keys, and the same starting grants for each role.
 * It also checks the copy of those grants the SQL tests reset to (supabase/tests/_helpers.sql), because roles are
 * editable live (Settings, Roles and permissions) and the tests must start from the shipped defaults.
 * The database is the source of truth. The app copy only drives the TypeScript key list, so a
 * drift would show a button the server refuses (or hide one it allows). Run: npm run check:permissions
 */
import { readFileSync, readdirSync } from 'node:fs';

const ts = readFileSync(new URL('../src/domain/permissions.ts', import.meta.url), 'utf8');
const sql = readFileSync(new URL('../supabase/migrations/0004_reference_data.sql', import.meta.url), 'utf8');
const helpers = readFileSync(new URL('../supabase/tests/_helpers.sql', import.meta.url), 'utf8');

const quoted = (text) => [...text.matchAll(/'([a-z]+\.[a-z]+)'/g)].map((m) => m[1]);
const block = (source, re, label) => {
  const m = source.match(re);
  if (!m) throw new Error(`Could not find ${label}`);
  return m[1];
};

// App side. MANAGER is written as ...AGENT plus extras.
const tsKeys = quoted(block(ts, /export const PERMISSIONS = \[([\s\S]*?)\] as const/, 'PERMISSIONS'));
const tsAgent = quoted(block(ts, /const AGENT: Permission\[\] = \[([\s\S]*?)\];/, 'AGENT'));
const tsManagerExtra = quoted(block(ts, /const MANAGER: Permission\[\] = \[([\s\S]*?)\];/, 'MANAGER'));
const app = { admin: tsKeys, agent: tsAgent, manager: [...tsAgent, ...tsManagerExtra] };

// Database side.
const keysIn = (source, re) => [...block(source, re, 'permissions insert').matchAll(/^\s*\('([a-z]+\.[a-z]+)'/gm)].map((m) => m[1]);
// The catalogue: the 0004 seed, then any later migration that adds a permission (the Administrator role is granted it by trigger).
const later = readdirSync(new URL('../supabase/migrations/', import.meta.url)).filter((f) => /^00(?!04)\d\d_.*\.sql$/.test(f))
  .flatMap((f) => [...readFileSync(new URL(`../supabase/migrations/${f}`, import.meta.url), 'utf8').matchAll(/insert into (?:public\.)?permissions \([^)]*\) values([\s\S]*?)on conflict/g)].flatMap((m) => keysIn(m[0], /values([\s\S]*?)on conflict/)));
const sqlKeys = [...keysIn(sql, /insert into permissions \([^)]*\) values([\s\S]*?)on conflict/), ...later];
const grantsIn = (source, role) => quoted(block(source, new RegExp(`select '${role}', k from unnest\\(array\\[([\\s\\S]*?)\\]\\) as k`), `${role} grants`));
const grants = (role) => grantsIn(sql, role);
const db = { admin: sqlKeys, agent: grants('agent'), manager: grants('manager') };

const problems = [];
const diff = (label, a, b, aName, bName) => {
  const onlyA = a.filter((k) => !b.includes(k));
  const onlyB = b.filter((k) => !a.includes(k));
  if (onlyA.length) problems.push(`${label}: only in ${aName}: ${onlyA.join(', ')}`);
  if (onlyB.length) problems.push(`${label}: only in ${bName}: ${onlyB.join(', ')}`);
};

diff('permission keys', tsKeys, sqlKeys, 'the app', 'the database');
for (const role of ['admin', 'manager', 'agent']) diff(`${role} grants`, app[role], db[role], 'the app', 'the database');
for (const role of ['manager', 'agent']) diff(`${role} grants in the test helpers`, grantsIn(helpers, role), db[role], 'the test helpers', 'the database');

if (problems.length) {
  console.error('Permissions are out of step:\n' + problems.map((p) => `  ${p}`).join('\n'));
  process.exit(1);
}
console.log(`Permissions match: ${sqlKeys.length} keys, admin ${db.admin.length}, manager ${db.manager.length}, agent ${db.agent.length}.`);
