import assert from 'node:assert/strict';
import { test } from 'node:test';
import { load } from './load.mjs';

const view = more => JSON.stringify({ name: 'Ana', mood: null, from_her: false, symptoms: [], expecting: false, week: [], ...more });

test('his screen never takes over an estimate, even from an old answer', () => {
  const page = load(() => [200]);
  page.run(`takeHim(${view({ mood: 'irritated' })})`);
  assert.equal(page.run('S.him.mood'), null);
  assert.equal(page.run('S.him.look'), null);
  page.run(`takeHim(${view({ mood: 'irritated', from_her: true })})`);
  assert.equal(page.run('S.him.mood'), 'irritated');
});
