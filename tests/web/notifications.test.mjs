import assert from 'node:assert/strict';
import { test } from 'node:test';
import { load } from './load.mjs';

const him = `S.him = { name: 'Ana', mood: null, look: null, sym: [], sign: ',false,' }; S.week = [{ day: iso(today()), text: 'words' }];`;
const her = `S.her = { name: 'Ana', L: 28, P: 5, learns: true, rem: {}, due: null, periods: [{ s: plus(today(), -19), e: null }] }; S.week = [{ day: iso(today()), text: 'words' }];`;

for (const [who, setup] of [['his', him], ['her', her]]) {
  test(`${who} notifications keep the words back until the person asks for them`, () => {
    const page = load(() => [200]);
    page.run(setup);
    assert.equal(page.run('plan().hidden'), true);
    page.run('S.quiet = false');
    assert.equal(page.run('plan().hidden'), false);
    page.run('S.quiet = true');
    assert.equal(page.run('plan().hidden'), true);
  });
  test(`${who} widget only loses its words when the person asks for that`, () => {
    const page = load(() => [200]);
    page.run(setup);
    assert.equal(page.run('plan().bare'), false);
    page.run('S.quiet = true');
    assert.equal(page.run('plan().bare'), true);
  });
}
