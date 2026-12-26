import assert from 'node:assert/strict';
import { test } from 'node:test';
import { load, session } from './load.mjs';

const her = more => `S.partner = 'Tom'; S.her = { name: 'Ana', L: 28, P: 5, sees: ['mood', 'cramps'], paused: false, periods: [{ s: plus(today(), -9), e: null }], ...${JSON.stringify(more || {})} }; S.consent = { sharing: { version: VERSION.sharing, given: true } };`;
const says = page => page.run(`heSees({ mood: 'tired', sym: ['cramps', 'nausea'] })`);

test('the screen says exactly what he sees, and nothing is sent before she agrees', () => {
  const page = load(() => [200]);
  page.run(her());
  assert.equal(says(page), 'Tom sees: Tired, Cramps.');
  assert.equal(page.run(`sees('mood')`), true);
  page.run('S.her.sees = []');
  assert.match(says(page), /nothing of this/);
  page.run(her({ paused: true }));
  assert.match(says(page), /paused/);
  assert.equal(page.run(`sees('mood')`), false);
  for (const c of ['null', '{}', '{ sharing: { version: VERSION.sharing, given: false } }', `{ sharing: { version: 'older', given: true } }`]) {
    page.run(her() + `S.consent = ${c}`);
    assert.match(says(page), /until you choose/, c);
    assert.equal(page.run(`sees('mood')`), false, c);
  }
});
test('the newest answer counts', async () => {
  const at = new Date().toISOString(), rows = { profiles: [{ name: 'Ana', cycle_length: 28, period_length: 5, shares: ['mood'], paused: false }], periods: [{ start_date: '2026-12-20', end_date: null }], partners: [{ name: 'Tom', last_seen: at }], consents: [{ what: 'sharing', version: 'removed', given: false, at }, { what: 'sharing', version: '1', given: true, at }, { what: 'health', version: '1', given: true, at }] };
  const page = load(p => [200, rows[p.match(/v1\/(\w+)/)?.[1]] || []], { session });
  page.run(`api.session = { id: 'u1' }`);
  assert.equal(await page.run('fetchHer()'), true);
  assert.deepEqual([page.run('S.consent.sharing.given'), page.run('S.consent.health.given')], [false, true]);
  assert.equal(page.kept('her').consent.health.given, true);
});

const key = 'a'.repeat(64), view = { name: 'Ana', mood: null, from_her: false, symptoms: [], expecting: false, renew: true, week: [] };
test('his key is replaced, and a lost or failed answer keeps the old one', async () => {
  let how = () => [200, true];
  const page = load(p => p.includes('partner_key') ? how() : [200, view], { token: key });
  page.run(`S.token = '${key}'`);
  for (how of [() => { throw new TypeError('lost'); }, () => [503, {}], () => [200, false]]) {
    assert.equal(await page.run('fetchHim()'), true);
    assert.deepEqual([page.run('S.token'), page.kept('token')], [key, key]);
  }
  how = () => [200, true];
  await page.run('fetchHim()');
  const next = page.kept('token');
  assert.match(next, /^[0-9a-f]{64}$/);
  assert.notEqual(next, key);
  assert.equal(page.run('S.token'), next);
  assert.equal(page.calls.at(-1)[2].p_new, next);
});
test('a forgotten password: the code is used once, also when the first new password is refused', async () => {
  let weak = true;
  const page = load((p, o) => p.includes('/verify') ? [200, { access_token: 'n', refresh_token: 'r', expires_in: 3600, user: { id: 'u1' } }] : p.endsWith('/user') && weak ? [422, { error_code: 'same_password' }] : [200, {}]);
  assert.match(await page.run(`api.reset('a@example.com', '123456', 'old password').catch(e => e.message)`), /old password/);
  assert.equal(page.kept('session'), null);
  weak = false;
  await page.run(`api.reset('a@example.com', '123456', 'new password')`);
  assert.equal(page.calls.filter(c => c[1].includes('/verify')).length, 1);
  assert.equal(page.kept('session').id, 'u1');
  assert.ok(page.calls.some(c => c[1].includes('logout?scope=others')), 'whoever knew the old password stays signed in');
});
test('a wrong code is told in plain words', async () => {
  const page = load(() => [403, { error_code: 'otp_expired' }]);
  assert.match(await page.run(`api.reset('a@example.com', '1', 'x').catch(e => e.message)`), /wrong or too old/);
});

const row = until => ({ profiles: [{ name: 'Ana', cycle_length: 28, period_length: 5, shares: ['mood'], paused: false }], periods: [{ start_date: '2026-12-20', end_date: null }], invites: until ? [{ expires_at: until }] : [] });
test('her code: kept on her phone, and dropped once it is used, cancelled or replaced', async () => {
  const until = new Date(Date.now() + 2 * 864e5).toISOString(), other = new Date(Date.now() + 2.9 * 864e5).toISOString();
  let rows = row(until);
  const page = load(p => [200, rows[p.match(/v1\/(\w+)/)?.[1]] || []], { session });
  page.run(`api.session = { id: 'u1' }; S.invite = { code: 'ABCDE-FGH23', until: null, sent: false }`);
  await page.run('fetchHer()');
  assert.deepEqual([page.run('S.invite.code'), page.run('S.invite.until')], ['ABCDE-FGH23', until]);
  assert.equal(page.kept('her').invite.code, 'ABCDE-FGH23');
  const reminders = JSON.parse(page.run(`JSON.stringify(plan().extra.filter(x => x.text.startsWith('Your code')))`));
  assert.equal(reminders.length, 1);
  assert.equal(reminders[0].day, page.run(`iso(plus(midnight('${until}'), -1))`));
  // Made anew on another phone: this one no longer shows letters that open nothing.
  rows = row(other);
  await page.run('fetchHer()');
  assert.deepEqual([page.run('S.invite.code'), page.run('S.invite.until')], [null, other]);
  rows = row(null);
  await page.run('fetchHer()');
  assert.equal(page.run('S.invite'), null);
  assert.equal(page.run(`plan().extra.some(x => x.text.startsWith('Your code'))`), false);
  // Run out: nobody is reminded any more.
  page.run(`S.invite = { code: 'ABCDE-FGH23', until: '2026-01-01T00:00:00Z', sent: true }`);
  assert.equal(page.run('isOpen()'), false);
  assert.equal(page.run(`plan().extra.some(x => x.text.startsWith('Your code'))`), false);
});
