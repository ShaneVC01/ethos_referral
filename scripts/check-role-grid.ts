/** Self check for the role grid's switch on and off rule (src/features/settings/role-grid.ts). Run: npx tsx scripts/check-role-grid.ts */
import assert from 'node:assert/strict';
import { sameSet, togglePermission } from '../src/features/settings/role-grid';

const p = (key: string, requires: string[] = []) => ({ key, label: key, category: 'x', description: null, requires });
const catalogue = [p('view'), p('edit', ['view']), p('batch', ['view']), p('import', ['view', 'refs']), p('refs')];

const on = togglePermission(new Set(), 'import', true, catalogue);
assert.deepEqual([...on].sort(), ['import', 'refs', 'view'], 'switching on brings what it needs');

const off = togglePermission(new Set(['view', 'edit', 'batch', 'refs']), 'view', false, catalogue);
assert.deepEqual([...off], ['refs'], 'switching off takes everything that needs it');

const unchanged = togglePermission(new Set(['view', 'edit']), 'edit', false, catalogue);
assert.deepEqual([...unchanged], ['view'], 'switching off a leaf leaves what it needed');

assert.ok(sameSet(new Set(['a', 'b']), new Set(['b', 'a'])) && !sameSet(new Set(['a']), new Set(['a', 'b'])), 'sameSet ignores order');
console.log('Role grid rule: ok');
