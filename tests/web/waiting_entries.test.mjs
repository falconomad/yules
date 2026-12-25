import assert from 'node:assert/strict';
import { test } from 'node:test';
import { load, session } from './load.mjs';

const entry = `({ do: 'log', day: '2026-12-25', who: 'u1', entry: { ...EMPTY(), mood: 'happy', note: 'my words' } })`;
const start = answer => {
  const page = load(answer);
  page.run(`api.session = ${JSON.stringify(session)}; S.outbox = [${entry}]`);
  return page;
};
const send = page => page.run(`empty().then(() => 'sent', e => e.kind)`);

for (const status of [408, 425, 429, 500, 502, 503, 504]) {
  test(`an entry survives when the server answers ${status}, and is sent later`, async () => {
    let ill = true;
    const page = start(() => ill ? [status, {}] : [201]);
    assert.equal(await send(page), 'offline');
    assert.equal(page.run('S.outbox.length'), 1);
    ill = false;
    assert.equal(await send(page), 'sent');
    assert.equal(page.run('S.outbox.length'), 0);
    assert.equal(page.calls.at(-1)[2].note, 'my words');
    assert.deepEqual(page.kept('outbox'), []);
  });
}
test('an entry survives without a connection', async () => {
  const page = start(() => { throw new TypeError('no connection'); });
  assert.equal(await send(page), 'offline');
  assert.equal(page.run('S.outbox.length'), 1);
});
test('an entry survives when the login has run out', async () => {
  const page = start(() => [401, {}]);
  assert.equal(await send(page), 'signedout');
  assert.equal(page.run('S.outbox.length'), 1);
});
test('an entry the server can never take does not block the ones behind it', async () => {
  const page = start((_, o) => JSON.parse(o.body).note === 'my words' ? [400, {}] : [201]);
  page.run(`S.outbox.push({ ...${entry}, entry: { ...EMPTY(), mood: 'calm' } })`);
  assert.equal(await send(page), 'server');
  assert.equal(await send(page), 'sent');
  assert.equal(page.run('S.outbox.length'), 0);
});
test('she stays signed in when the server is ill while her login is renewed', async () => {
  let status = 503;
  const page = load(path => path.includes('refresh_token') ? [status, { access_token: 'new', refresh_token: 'r2', expires_in: 3600, user: { id: 'u1' } }] : [201]);
  page.run(`api.session = { ...${JSON.stringify(session)}, until: 0 }; S.outbox = [${entry}]`);
  assert.equal(await send(page), 'offline');
  assert.ok(page.run('api.session'), 'she was signed out');
  status = 200;
  assert.equal(await send(page), 'sent');
});
test('she is signed out when her login is really over', async () => {
  const page = load(path => path.includes('refresh_token') ? [400, {}] : [201]);
  page.run(`api.session = { ...${JSON.stringify(session)}, until: 0 }; S.outbox = [${entry}]`);
  assert.equal(await send(page), 'signedout');
  assert.equal(page.run('api.session'), null);
  assert.equal(page.run('S.outbox.length'), 1);
});
test('too many tries at signing in still says so', async () => {
  const page = load(() => [429, { error_code: 'over_request_rate_limit' }]);
  assert.match(await page.run(`api.signIn('a@b.de', 'x').catch(e => e.message)`), /Too many tries/);
});
test('two rounds at the same time send every entry once and lose none', async () => {
  const page = start(async () => { await new Promise(r => setTimeout(r, 5)); return [201]; });
  const first = send(page);
  page.run(`S.outbox.push({ ...${entry}, day: '2026-12-24' }, { ...${entry}, day: '2026-12-23' })`);
  assert.deepEqual(await Promise.all([first, send(page)]), ['sent', 'sent']);
  assert.deepEqual(page.calls.map(c => c[2].day), ['2026-12-25', '2026-12-24', '2026-12-23']);
  assert.equal(page.run('S.outbox.length'), 0);
});
