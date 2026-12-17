// Runs the SQL access tests against the linked Supabase project WITHOUT changing it.
//
// Everything (the unapplied migrations, if asked, plus the test files) is sent as one request inside a
// transaction that always ends in a deliberate exception, so it can never commit. The exception text carries
// the log of passed checks. A failed check raises its own exception naming the check.
//
//   node scripts/db-test.mjs                      migrations 0001.. (not yet applied) plus all tests, on an empty project
//   node scripts/db-test.mjs --no-migrations      only the tests, against a database that is already migrated
//   node scripts/db-test.mjs --no-migrations --migration supabase/migrations/0006_x.sql
//                                                 try one new migration, then the tests, all rolled back
//   node scripts/db-test.mjs --file supabase/tests/phase1_access.test.sql
//
// Needs SUPABASE_ACCESS_TOKEN in the environment. The project is the one linked by `supabase link`.
// Never prints the token.
import { readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';

const args = process.argv.slice(2);
const flag = (name) => (args.includes(name) ? args[args.indexOf(name) + 1] : undefined);
const withMigrations = !args.includes('--no-migrations');

const token = process.env.SUPABASE_ACCESS_TOKEN;
if (!token) {
  console.error('SUPABASE_ACCESS_TOKEN is not set.');
  process.exit(2);
}

let ref;
try {
  ref = readFileSync(join('supabase', '.temp', 'project-ref'), 'utf8').trim();
} catch {
  console.error('No linked project. Run `supabase link --project-ref <ref>` first.');
  process.exit(2);
}

const read = (dir) =>
  readdirSync(dir)
    .filter((f) => f.endsWith('.sql'))
    .sort()
    .map((f) => ({ name: f, sql: readFileSync(join(dir, f), 'utf8') }));

// fresh_*.test.sql files prove the first user rule and are only valid before anyone has registered:
// they run when the migrations are applied in the same transaction, or with --fresh.
const includeFresh = withMigrations || args.includes('--fresh');

const parts = [];
if (withMigrations) parts.push(...read(join('supabase', 'migrations')));
// Try one not yet pushed migration inside the rolled back transaction, before pushing it for real.
const trial = flag('--migration');
if (trial) parts.push({ name: trial, sql: readFileSync(trial, 'utf8') });
parts.push({ name: '_helpers.sql', sql: readFileSync(join('supabase', 'tests', '_helpers.sql'), 'utf8') });
const only = flag('--file');
if (only) parts.push({ name: only, sql: readFileSync(only, 'utf8') });
else {
  parts.push(
    ...read(join('supabase', 'tests'))
      .filter((f) => f.name.endsWith('.test.sql'))
      .filter((f) => includeFresh || !f.name.startsWith('fresh_')),
  );
}

for (const p of parts) {
  // plpgsql bodies end with a bare "end;", so only a real transaction commit is refused.
  if (/^\s*(commit(\s+(work|transaction))?|end\s+(work|transaction))\s*;/im.test(p.sql)) {
    console.error(`${p.name} contains a COMMIT. Refusing to run.`);
    process.exit(2);
  }
}

const finish = `
do $finish$
declare v text;
begin
  select string_agg(n::text || '. ' || msg, E'\\n' order by n) into v from t_log;
  raise exception E'TESTS PASSED (rolled back, nothing was written):\\n%', v;
end
$finish$;
`;

const sql = 'begin;\n' + parts.map((p) => `-- ${p.name}\n${p.sql}`).join('\n') + '\n' + finish;
console.log(`Project ${ref}: running ${parts.map((p) => p.name).join(', ')}`);

const res = await fetch(`https://api.supabase.com/v1/projects/${ref}/database/query`, {
  method: 'POST',
  headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
  body: JSON.stringify({ query: sql }),
});
const body = await res.text();
let message = body;
try {
  message = JSON.parse(body).message ?? body;
} catch {
  // not JSON, print as is
}
console.log(message);
process.exit(String(message).includes('TESTS PASSED') ? 0 : 1);
