import assert from 'node:assert/strict';
import { generateKeyPairSync } from 'node:crypto';
import { test } from 'node:test';

// Runs the two functions on the server as they are, with an Apple, a Google and a database we control. No real key, no real push.
const pem = (type, o) => generateKeyPairSync(type, o).privateKey.export({ type: 'pkcs8', format: 'pem' });
const secrets = {
  SUPABASE_URL: 'https://db', SUPABASE_SERVICE_ROLE_KEY: 'service', MORNING_KEY: 'm'.repeat(40),
  APNS_KEY: pem('ec', { namedCurve: 'P-256' }), APNS_KEY_ID: 'k', APNS_TEAM_ID: 't',
  FCM_SERVICE_ACCOUNT: JSON.stringify({ client_email: 'x@y', project_id: 'p', private_key: pem('rsa', { modulusLength: 2048 }) }),
};
let handler, answers = {}, calls = [];
globalThis.Deno = { env: { get: k => secrets[k] }, serve: f => { handler = f; } };
globalThis.fetch = async (url, o = {}) => {
  const name = Object.keys(answers).find(k => String(url).includes(k));
  calls.push({ url: String(url), headers: o.headers, body: typeof o.body === 'string' ? JSON.parse(o.body) : null });
  const [status, data] = name ? answers[name] : [404, {}];
  return new Response(data === undefined ? '' : JSON.stringify(data), { status });
};
console.error = () => {};
const open = async name => { await import(`../../supabase/functions/${name}/index.ts`); return handler; };
const morning = await open('good-morning'), tell = await open('tell-partner');
const ok = { 'oauth2': [200, { access_token: 'g', expires_in: 3600 }], 'fcm.google': [200, {}], 'api.push': [200], 'news_told': [200], 'news_unreachable': [200], '/user': [200, { id: 'her' }] };
const run = async (f, headers = {}, body) => { calls = []; const r = await f(new Request('https://x', { method: 'POST', headers, body: body && JSON.stringify(body) })); return [r.status, await r.text()]; };
const to = part => calls.filter(c => c.url.includes(part));

test('in the morning every phone is woken without a word', async () => {
  answers = { ...ok, 'rpc/mornings': [200, [{ kind: 'apns', token: 'one', owner: 'a' }, { kind: 'fcm', token: 'two', owner: 'b' }]] };
  assert.deepEqual(await run(morning, { 'x-morning-key': secrets.MORNING_KEY }), [200, '{"sent":2}']);
  const apple = to('api.push')[0], google = to('fcm.google')[0];
  assert.deepEqual(apple.body, { aps: { 'content-available': 1 } });
  assert.deepEqual([apple.headers['apns-push-type'], apple.headers['apns-priority']], ['background', '5']);
  assert.deepEqual(google.body.message.data, { wake: '1' });
});
test('nobody else can wake them', async () => {
  for (const key of [undefined, '', 'm', 'x'.repeat(40)]) {
    assert.equal((await run(morning, key === undefined ? {} : { 'x-morning-key': key }))[0], 401);
    assert.equal(calls.length, 0);
  }
  const key = secrets.MORNING_KEY; secrets.MORNING_KEY = '';
  assert.equal((await run(morning, { 'x-morning-key': '' }))[0], 401);
  secrets.MORNING_KEY = key;
});
test('a phone that is gone is forgotten, and the others are still woken', async () => {
  answers = { ...ok, 'one': [410, { reason: 'Unregistered' }], 'rpc/mornings': [200, [{ kind: 'apns', token: 'one', owner: 'a' }, { kind: 'apns', token: 'two', owner: 'b' }]] };
  answers = Object.fromEntries(Object.entries(answers).sort(([a]) => a === 'one' ? -1 : 1));
  assert.equal((await run(morning, { 'x-morning-key': secrets.MORNING_KEY }))[1].includes('"sent":1'), true);
  assert.deepEqual(to('news_unreachable').map(c => c.body), [{ p_owner: 'a', p_push: 'one' }]);
});
test('news still arrives with its words, and at night nothing is sent', async () => {
  const news = { state: 'send', kind: 'apns', token: 'one', day: '2026-12-26', sign: 's', text: 'Bo has something for you.' };
  answers = { ...ok, 'news_for': [200, news] };
  assert.deepEqual(await run(tell, { Authorization: 'Bearer hers' }, { today: '2026-12-26' }), [200, '{"state":"sent"}']);
  assert.equal(to('api.push')[0].body.aps.alert.body, news.text);
  assert.equal(to('news_told').length, 1);
  answers['news_for'] = [200, { ...news, kind: 'fcm' }];
  await run(tell, {}, { today: '2026-12-26' });
  assert.deepEqual(to('fcm.google')[0].body.message.data, { text: news.text, day: news.day });
  answers['news_for'] = [200, { state: 'night' }];
  assert.deepEqual(await run(tell, {}, { today: '2026-12-26' }), [200, '{"state":"night"}']);
  assert.equal(to('api.push').length + to('fcm').length, 0);
});
