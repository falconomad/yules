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

test('his ideas come from the server, and only today has one', () => {
  const page = load(() => [200]);
  page.run(`takeHim(${view({ ideas: ['Tea?', 'A walk?'], week: [{ day: 'TODAY', text: 'words' }, { day: 'later', text: 'neutral' }] })}); S.week[0].day = iso(today())`);
  const days = JSON.parse(JSON.stringify(page.run('plan().days')));
  assert.equal(days[0].idea, 'Tea?');
  assert.equal(days[1].idea, undefined);
  // A sign she shares comes first on his page, so it comes first in the widget and on the Watch too. They get the words for later, when Yules is closed.
  page.run(`takeHim(${view({ symptoms: ['flirty', 'cramps'], ideas: ['Tea?'], week: [{ day: 'TODAY', text: 'words' }] })}); S.week[0].day = iso(today())`);
  assert.equal(page.run('plan().days[0].idea'), page.run('ideasOf(S.him)[0]'));
  assert.equal(page.run('plan().days[0].idea'), page.run('SYM.cramps[1]'));
  assert.equal(page.run('plan().tips.cramps'), page.run('SYM.cramps[1]'));
  assert.equal(page.run('plan().tips.flirty'), undefined);
  // An answer from before there were ideas.
  page.run(`takeHim(${view()})`);
  assert.equal(page.run('S.him.ideas.length'), 0);
});
test('what she may mark is what the database knows', async () => {
  const { readFileSync } = await import('node:fs');
  const sql = readFileSync(new URL('../../supabase/migrations/20261226030000_his_daily_experience.sql', import.meta.url), 'utf8');
  const known = sql.match(/likes <@ array\[([^\]]+)\]/)[1].split(',').map(k => k.replace(/[’']/g, '')), page = load(() => [200]);
  assert.deepEqual([...page.run('Object.keys(LIKES)')].sort(), [...known].sort());
});
