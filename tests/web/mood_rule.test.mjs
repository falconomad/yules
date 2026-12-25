// The rule for her estimated mood still exists twice, here and in the database (milestone 4 removes one).
// Until then this keeps the copy in the page from drifting. tests/db/mood_rule.test.sql does the same for the other one.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { load } from './load.mjs';

test('the page knows every mood of a usual cycle', () => {
  const page = load(() => [200]), moods = page.run('Array.from({ length: 28 }, (_, i) => expected(i + 1, 28, 5)).join()').split(',');
  const row = (name, from, to) => { for (let d = from; d <= to; d++) assert.equal(moods[d - 1], name, `day ${d}`); };
  row('tired', 1, 2); row('sensitive', 3, 5); row('energetic', 6, 8); row('happy', 9, 15); row('calm', 16, 21); row('sensitive', 22, 24); row('irritated', 25, 28);
  assert.equal(page.run('expected(43, 28, 5)'), null);
});
