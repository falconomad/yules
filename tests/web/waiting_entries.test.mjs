import assert from 'node:assert/strict';
import { test } from 'node:test';
import { load, session } from './load.mjs';

const id = n => `00000000-0000-4000-8000-00000000000${n}`;
const entry = (n = 1, more = {}) => ({ id: id(n), do: 'log', at: n, day: '2026-12-25', who: 'u1', set: { note: 'my words' }, ...more });
/** A server that takes everything, except what `how` says. */
const server = how => async (path, o) => await how?.(path, o) || (path.includes('apply_changes') ? [200, JSON.parse(o.body).p_changes.map(c => ({ id: c.id, state: 'ok' }))] : [200, {}]);
const start = (how, box = [entry()], kept = {}) => {
  const page = load(server(how), { session, outbox: box, ...kept });
  page.run(`api.session = { id: 'u1' }; S.outbox = ${JSON.stringify(box)}`);
  return page;
};
const send = page => page.run(`empty().then(() => 'sent', e => e.kind)`);
const sent = page => page.calls.filter(c => c[1].includes('apply_changes')).flatMap(c => c[2].p_changes);
const left = page => [page.run('S.outbox.length'), page.kept('outbox').length];

for (const status of [400, 404, 408, 413, 425, 429, 500, 502, 503, 504]) {
  test(`an entry survives when the server answers ${status}, and is sent later`, async () => {
    let ill = true;
    const page = start(p => ill && p.includes('apply_changes') && [status, {}]);
    assert.equal(await send(page), 'offline');
    assert.deepEqual(left(page), [1, 1]);
    ill = false;
    assert.equal(await send(page), 'sent');
    assert.deepEqual(left(page), [0, 0]);
    assert.equal(sent(page).at(-1).set.note, 'my words');
  });
}
test('an entry survives without a connection, and when the answer makes no sense', async () => {
  for (const how of [() => { throw new TypeError('no connection'); }, p => p.includes('apply') && [200, null], p => p.includes('apply') && [200, []], p => p.includes('apply') && [200, [{ id: 'other', state: 'ok' }]]]) {
    const page = start(how);
    assert.equal(await send(page), 'offline');
    assert.deepEqual(left(page), [1, 1]);
  }
});
test('the pauses between tries grow, and start again after a success', async () => {
  let ill = true;
  const page = start(p => ill && p.includes('apply') && [503, {}]);
  await send(page); await send(page); await send(page);
  assert.equal(page.run('again.pause'), 160000);
  for (let i = 0; i < 9; i++) await send(page);
  assert.equal(page.run('again.pause'), 600000);
  ill = false; await send(page);
  assert.equal(page.run('again.pause'), 20000);
});
test('a refused entry stays visible, is not sent again by itself, and does not stop the others', async () => {
  let strict = true;
  const page = start((p, o) => p.includes('apply') && [200, JSON.parse(o.body).p_changes.map(c => ({ id: c.id, state: strict && c.id === id(1) ? 'rejected' : 'ok' }))], [entry(1), entry(2)]);
  assert.equal(await send(page), 'sent');
  assert.equal(page.run('refused().length'), 1);
  assert.equal(page.run('syncText()'), '1 not saved');
  await send(page);
  assert.equal(page.calls.length, 1);
  strict = false;
  await page.run(`native('queue', { again: ['${id(1)}'] }).then(keepBox)`);
  assert.equal(await send(page), 'sent');
  assert.deepEqual(left(page), [0, 0]);
});
test('entries that arrive while a round is on its way are sent too, each once', async () => {
  const page = start(async (p, o) => { await new Promise(r => setTimeout(r, 5)); });
  const first = send(page);
  await page.run(`native('queue', { add: ${JSON.stringify([entry(2), entry(3)])} }).then(keepBox)`);
  assert.deepEqual(await Promise.all([first, send(page)]), ['sent', 'sent']);
  assert.deepEqual(sent(page).map(c => c.id), [id(1), id(2), id(3)]);
  assert.deepEqual(left(page), [0, 0]);
});
test('entries from the version before get an ID, and none is lost', async () => {
  const old = [{ do: 'log', day: '2026-12-24', who: 'u1', entry: { mood: 'happy', sym: ['cramps'], note: 'old words' } }, { do: 'period', start: '2026-12-20', who: 'u1' }];
  const page = start(null, old);
  await page.run('renewBox()');
  assert.equal(page.run('S.outbox.every(c => /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/.test(c.id))'), true);
  assert.equal(await send(page), 'sent');
  assert.deepEqual(sent(page).map(c => [c.do, c.set?.note, c.set?.symptoms, c.start]), [['log', 'old words', ['cramps'], undefined], ['period', undefined, undefined, '2026-12-20']]);
});
test('entries of another account stay where they are and are never sent with this login', async () => {
  const page = start(null, [entry(1, { who: 'u2' }), entry(2)]);
  assert.equal(await send(page), 'sent');
  assert.deepEqual(sent(page).map(c => c.id), [id(2)]);
  assert.deepEqual(left(page), [0, 1]);
});
test('only the fields she touched are sent', () => {
  const page = start();
  assert.equal(page.run(`JSON.stringify(changed({ mood: 'calm', sym: ['cramps'], note: '' }, { mood: 'happy', sym: ['cramps'], note: 'x', weight: 60 }))`), '{"mood":"calm","weight":null,"note":null}');
  assert.equal(page.run(`JSON.stringify(changed({ mood: 'calm' }, { mood: 'calm', sym: [], pill: false, note: '' }))`), '{}');
});
test('his phone is told about today only, once it has arrived', async () => {
  const day = new Date().toLocaleDateString('sv');
  const page = start(p => p.includes('tell-partner') && [200, { state: 'sent' }], [entry(1, { day, tell: true }), entry(2, { day: '2026-01-01', tell: true })]);
  await send(page);
  assert.equal(page.calls.filter(c => c[1].includes('tell-partner')).length, 1);
  assert.equal(page.run('S.told'), 'sent');
});

/* ---- Her login ---- */
const fresh = { access_token: 'new', refresh_token: 'r2', expires_in: 3600, user: { id: 'u1' } };
test('she stays signed in when the server is ill while her login is renewed', async () => {
  let status = 503;
  const page = start(p => p.includes('refresh_token') && [status, fresh], [entry()], { session: { ...session, until: 0 } });
  assert.equal(await send(page), 'offline');
  assert.ok(page.kept('session') && page.run('api.session'), 'she was signed out');
  status = 200;
  assert.equal(await send(page), 'sent');
  assert.equal(page.kept('session').refresh, 'r2');
});
test('she is signed out when her login is really over, and her entry waits for her', async () => {
  const page = start(p => p.includes('refresh_token') && [400, {}], [entry()], { session: { ...session, until: 0 } });
  assert.equal(await send(page), 'signedout');
  assert.equal(page.run('api.session'), null);
  assert.deepEqual([page.kept('session'), page.kept('outbox').length], [null, 1]);
});
test('a key that ran out early is renewed once, for entries and for everything else', async () => {
  const page = load((p, o) => p.includes('refresh_token') ? [200, fresh] : o.headers.Authorization === 'Bearer new' ? server()(p, o) : [401, {}], { session, outbox: [entry()] });
  page.run(`api.session = { id: 'u1' }`);
  assert.equal(await send(page), 'sent');
  page.phone.set('yules:session', JSON.stringify(session));
  await page.run(`Promise.all([api.hers('periods'), api.hers('partners')])`);
  assert.equal(page.calls.filter(c => c[1].includes('refresh_token')).length, 2);
});
test('signing out while the login is renewed keeps her signed out', async () => {
  const page = start(async p => { if (p.includes('refresh_token')) { page.phone.delete('yules:session'); return [200, fresh]; } }, [], { session: { ...session, until: 0 } });
  assert.equal((await page.run(`native('token')`)).state, 'signedout');
  assert.equal(page.kept('session'), null);
});
test('too many tries at signing in still says so', async () => {
  const page = load(() => [429, { error_code: 'over_request_rate_limit' }]);
  assert.match(await page.run(`api.signIn('a@b.de', 'x').catch(e => e.message)`), /Too many tries/);
});

/* ---- Everything she ever wrote ---- */
test('more than 1,000 days are loaded and exported, also with something still waiting', async () => {
  const at = n => new Date(Date.UTC(2026, 11, 24) - n * 864e5).toISOString().slice(0, 10), all = Array.from({ length: 2300 }, (_, n) => ({ day: at(n), mood: 'calm', symptoms: [], flow: null, intimacy: null, pill: false, mucus: null, weight: null, temperature: null, note: 'day ' + n }));
  const page = start((path, o) => {
    if (path.includes('/day_logs')) { const from = /day=lt\.([\d-]+)/.exec(path)?.[1]; return [200, all.filter(d => !from || d.day < from).slice(0, 1000)]; }
    if (path.includes('/profiles')) return [200, [{ name: 'Ana', cycle_length: 28, period_length: 5, cheeky: true, learns: true, reminders: {}, theme: 'mood' }]];
    if (path.includes('/periods')) return [200, [{ start_date: '2026-12-20', end_date: null }]];
    if (path.includes('/partners') || path.includes('my_week') || path.includes('/consents')) {
      if (path.includes('my_week')) page.run(`S.outbox.push(${JSON.stringify(entry(5, { day: at(0), set: { mood: 'happy' } }))})`);   // written down while loading
      return [200, []];
    }
  }, []);
  assert.equal(await page.run('fetchHer()'), true);
  assert.equal(page.run('Object.keys(S.days).length'), 2300);
  assert.equal(page.run(`S.days['${at(0)}'].mood + S.days['${at(0)}'].note`), 'happyday 0');
  assert.equal(page.run(`Tracker.prototype.table().split('\\r\\n').length`), 2301);   // with the title row
});
