import assert from 'node:assert/strict';
import { test } from 'node:test';
import { load, session } from './load.mjs';

// The tap itself is made by the phone: tests/ios/main.swift and OutboxTest.kt. This is what the page does with it.
const day = () => { const d = new Date(); return [d.getFullYear(), d.getMonth() + 1, d.getDate()].map(n => String(n).padStart(2, '0')).join('-'); };
const tap = (more = {}) => ({ id: '00000000-0000-4000-8000-000000000001', do: 'log', who: 'u1', at: Date.now(), day: day(), set: { mood: 'tired' }, tell: true, quick: true, hold: Date.now() + 10000, ...more });
const her = `S.her = { name: 'Ana', L: 28, P: 5, learns: true, rem: {}, due: null, sees: ['mood'], paused: false, periods: [{ s: plus(today(), -9), e: null }] }; S.partner = 'Tom'; S.week = [{ day: iso(today()), text: 'words' }]; api.session = { id: 'u1' };`;
const yes = `S.consent = Object.fromEntries(['health', 'sharing'].map(k => [k, { version: VERSION[k], given: true }]));`;
const start = box => { const page = load((p, o) => [200, p.includes('apply') ? JSON.parse(o.body).p_changes.map(c => ({ id: c.id, state: 'ok' })) : { state: 'sent' }], { session, outbox: box }); page.run(her + yes); return page; };
const sent = page => page.calls.filter(c => c[1].includes('apply')).flatMap(c => c[2].p_changes.map(x => x.id));

test('a tap shows in Yules at once, and is not sent while she can take it back', async () => {
  const page = start([tap(), { ...tap({ id: 'after', hold: undefined, set: { note: 'later' } }) }]);
  await page.run('empty()');
  assert.deepEqual(sent(page), []);
  assert.equal(page.run('S.days[iso(today())].mood'), 'tired');
  assert.equal(page.run('plan().days[0].mood'), 'tired');
});
test('afterwards it is sent once, and he is told', async () => {
  const page = start([tap({ hold: Date.now() - 1 })]);
  await page.run('empty()'); await page.run('empty()');
  assert.equal(sent(page).length, 1);
  assert.equal(page.calls.filter(c => c[1].includes('tell-partner')).length, 1);
});
test('a wrong clock does not hold it back for hours', async () => {
  const page = start([tap({ hold: Date.now() + 9e6 })]);
  await page.run('empty()');
  assert.equal(sent(page).length, 1);
});
test('the phone may only ask after she agreed, and knows who would see the answer', () => {
  const page = start([]), quick = more => { page.run(her + yes + (more || '')); return JSON.stringify(page.run('plan().quick')); };
  assert.equal(quick(), '{"to":"Tom","period":false}');
  assert.equal(quick('S.her.paused = true'), '{"to":null,"period":false}');
  assert.equal(quick('S.her.sees = []'), '{"to":null,"period":false}');
  assert.equal(quick('S.partner = null'), '{"to":null,"period":false}');
  assert.equal(quick('S.consent = {}'), undefined);
  // "Period started" on her Watch: not in the first two weeks of one, and not during a pregnancy.
  assert.match(quick('S.her.periods = [{ s: plus(today(), -20), e: null }]'), /"period":true/);
  assert.match(quick('S.her.periods = [{ s: plus(today(), -20), e: null }]; S.her.due = plus(today(), 100)'), /"period":false/);
});
