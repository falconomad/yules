import assert from 'node:assert/strict';
import { test } from 'node:test';
import { load } from './load.mjs';

/** A page without a screen that only has to keep pace. `gaps`: seconds between two pictures. Returns how it went on. */
function live(gaps, copies = true) {
  const { run } = load(() => [200]);
  return JSON.parse(run(`(() => {
    const p = Object.assign(Object.create(Phone.prototype), { scale: 1, slow: 0, crawls: 0, gaps: 0, best: 1, limit: .026, pace: .016, fast: 0, copies: ${copies}, cv: {} });
    let told = 0; console = { warn() { told++; } };
    let time = 0, after = null;
    for (const gap of ${JSON.stringify(gaps)}) { time += gap; p.keepPace(gap); if (p.flat && after === null) after = time; }
    return JSON.stringify({ scale: p.scale, flat: p.flat ?? null, after, told });
  })()`));
}
const many = (n, make) => Array.from({ length: n }, (_, i) => make(i));

test('a phone that needs very long for every picture gets painted figures within seconds', () => {
  const { flat, after, told, scale } = live(many(400, () => .2));
  assert.equal(flat, 'slow');
  assert.equal(told, 1, 'it gives up more than once');
  assert.equal(scale, 1, 'the painted figure is blurred');
  assert.ok(after < 12, `only after ${after} seconds`);
});
test('without a second canvas the picture at least gets small', () => assert.ok(live(many(60, () => .2), false).scale < .5));
test('a pause, a page that loads, or coming back is not a slow phone', () => {
  assert.equal(live(many(600, i => i % 20 ? .016 : .2)).scale, 1);
  assert.equal(live([...many(4, () => .2), ...many(100, () => .016)]).scale, 1);
});
test('a phone that is a little slow still gets a softer picture, not a painted one, once that helps', () => {
  const { scale, flat } = live([...many(40, () => .03), ...many(300, () => .016)]);
  assert.ok(scale < 1); assert.equal(flat, null);
});
test('a phone that saves power with 30 pictures a second stays sharp', () => assert.deepEqual(live(many(900, () => .0333)), { scale: 1, flat: null, after: null, told: 0 }));
