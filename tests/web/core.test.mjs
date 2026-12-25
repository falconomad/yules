import assert from 'node:assert/strict';
import { createRequire } from 'node:module';
import { test } from 'node:test';
const Core = createRequire(import.meta.url)('../../web/core.js');

const from = (...gaps) => gaps.reduce((all, g) => [...all, { s: all.at(-1).s + g, e: null }], [{ s: 0, e: null }]);
/** Always the same luck, so a failure can be repeated. */
function dice(seed) { return () => (seed = (seed * 1664525 + 1013904223) % 4294967296) / 4294967296; }
const M = ['calm', 'energetic', 'happy', 'irritated', 'sensitive', 'tired'];

test('the first cycle: a guess with a wide range', () => {
  assert.deepEqual(Core.lengths(from(), 28, 5), { L: 28, P: 5 });
  assert.equal(Core.leeway(from()), 3);
  const at = d => Core.kind(d, { periods: from(), L: 28, P: 5, now: 3 }).kind;
  assert.deepEqual([0, 3, 4, 5, 9, 13, 22, 28].map(at), ['period', 'period', 'soon', 'plain', 'fertile', 'ovulation', 'pms', 'soon']);
  assert.equal(at(-1), 'plain');
});
test('regular cycles get a narrow range, irregular ones a wide one', () => {
  assert.equal(Core.leeway(from(28, 28, 28, 28, 28, 28)), 2);
  assert.ok(Core.leeway(from(24, 35, 27, 40, 23, 33)) >= 7);
  assert.ok(Core.leeway(from(20, 89, 21, 88)) <= 10);
});
test('a late period moves everything ahead, and nothing is said about today', () => {
  const how = { periods: from(28, 28), L: 28, P: 5, now: 56 + 33 };
  assert.equal(Core.kind(56 + 30, how).late, true);
  assert.equal(Core.kind(56 + 33, how).kind, 'soon');
  assert.equal(Core.kind(56 + 33 + 28, how).kind, 'soon');
});
test('very long gaps are not taken for cycles', () => {
  assert.equal(Core.lengths(from(28, 200, 30), 28, 5).L, 29);
  assert.equal(Core.kind(100, { periods: from(28, 200), L: 28, P: 5, now: 300 }).kind, 'plain');
  assert.equal(Core.lengths(from(60, 62, 61), 28, 5).L, 61);
});
test('a pregnancy pauses every estimate, but her period days stay', () => {
  const how = { periods: [{ s: 0, e: 4 }], L: 28, P: 5, now: 40, expecting: true };
  assert.deepEqual([2, 14, 30].map(d => Core.kind(d, how).kind), ['period', 'plain', 'plain']);
});

/** Someone who writes down about every second day, for `n` finished cycles. */
function person(R, n, mood) {
  const periods = from(...Array.from({ length: n }, () => 26 + Math.floor(R() * 5))), entries = [];
  periods.slice(0, -1).forEach((p, i) => { for (let a = 0; a < periods[i + 1].s - p.s; a++) if (R() < .5) entries.push({ day: p.s + a, mood: mood(a / (periods[i + 1].s - p.s)) }); });
  return Core.moods(entries, { periods, L: Core.lengths(periods, 28, 5).L, now: periods.at(-1).s });
}
test('no patterns are found where there are none', () => {
  const R = dice(1);
  let last;
  const kinds = { 'one mood is usual': () => M[Math.min(5, Math.floor(R() ** 2 * 6))], 'all moods alike': () => M[Math.floor(R() * 6)], 'moods that last': () => (last = R() < .8 && last ? last : M[Math.floor(R() ** 2 * 6)]) };
  for (const [name, mood] of Object.entries(kinds)) for (const n of [5, 7, 11]) {
    let wrong = 0;
    for (let i = 0; i < 200; i++) wrong += person(R, n, mood).worth;
    assert.ok(wrong <= 18, `${name}, ${n} cycles: a pattern for ${wrong} of 200 people`);
  }
});
test('a real pattern is found for most people after a while', () => {
  const R = dice(3);
  let found = 0;
  for (let i = 0; i < 100; i++) { const own = Array.from({ length: 5 }, () => M[Math.floor(R() * 6)]); found += person(R, 11, x => R() < .6 ? own[Math.min(4, Math.floor(x * 5))] : M[Math.floor(R() * 6)]).worth; }
  assert.ok(found >= 80, `found for ${found} of 100`);
});
test('few entries, one mood, or a late period: no estimate', () => {
  const periods = from(28, 28, 28, 28, 28, 28), all = [];
  for (let d = 0; d < 168; d++) all.push({ day: d, mood: d % 28 < 5 ? 'tired' : 'happy' });
  const how = { periods, L: 28, now: 168 }, m = Core.moods(all, how);
  assert.deepEqual([m.mood(168).mood, m.mood(180).mood], ['tired', 'happy']);
  assert.ok(m.mood(168).hits <= m.mood(168).of && m.mood(168).of >= 3);
  assert.equal(m.mood(168 + 28), null, 'late');
  assert.equal(m.mood(160), null, 'a day that is over');
  assert.equal(Core.moods(all.filter(e => e.day % 14 === 0), how).mood(168), null, 'too few entries');
  assert.equal(Core.moods(all.map(e => ({ ...e, mood: 'calm' })), how).mood(168), null, 'always the same mood is no pattern');
  // What happens later must not change how an estimate is judged: entries from the future don't count.
  assert.deepEqual(Core.moods([...all, { day: 999, mood: 'calm' }], how).mood(168), m.mood(168));
});
