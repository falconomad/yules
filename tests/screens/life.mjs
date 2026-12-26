// What happens between the pages: quick taps, midnight, being left alone, a slow phone. Every line here was once a mistake.
import { readFile } from 'node:fs/promises';
import { createServer } from 'node:http';
import { extname, join } from 'node:path';
import { chromium } from 'playwright-core';
import { luck, world } from './server.mjs';

const WEB = new URL('../../web/', import.meta.url).pathname, TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.webp': 'image/webp', '.woff2': 'font/woff2' };
const HEAD = { 'access-control-allow-origin': '*', 'access-control-allow-headers': '*', 'access-control-allow-methods': '*' };
const site = createServer(async (ask, answer) => {
  const file = join(WEB, new URL(ask.url, 'http://x').pathname), data = await readFile(file).catch(() => null);
  answer.writeHead(data ? 200 : 404, { 'content-type': TYPES[extname(file)] || 'text/plain' }).end(data);
});
await new Promise(done => site.listen(0, done));
// The invented server answers. Even a question that slips past it, for example while a page closes, never reaches the live one.
const OFFLINE = ['--no-proxy-server', '--host-resolver-rules=MAP *.supabase.co ~NOTFOUND'];
const browser = await chromium.launch({ ...(process.env.CHROME ? { executablePath: process.env.CHROME } : { channel: 'chrome' }), args: OFFLINE });
let bad = 0;
const ok = (truth, what) => { if (!truth) { bad++; console.log('FAIL  ' + what); } };

/** Opens the page for her, or for him with a key. `slow`: how long the server takes. */
async function open(kept, slow = 60) {
  const w = world(luck(1)), context = await browser.newContext({ viewport: { width: 390, height: 780 } }), page = await context.newPage();
  Object.assign(w.profile, { name: 'Ana', due_date: null, likes: [] });
  page.on('pageerror', e => ok(false, 'an error in the page: ' + e.message));
  await page.clock.install({ time: new Date(new Date().setHours(23, 50, 0, 0)) });
  await page.addInitScript(kept => {
    const real = HTMLCanvasElement.prototype.getContext;
    HTMLCanvasElement.prototype.getContext = function (kind, ...x) { return kind === 'webgl2' ? null : real.call(this, kind, ...x); };
    if (!localStorage.length) for (const k in kept) localStorage.setItem('yules:' + k, JSON.stringify(kept[k]));
  }, kept);
  await page.route('https://*.supabase.co/**', async route => {
    const ask = route.request(), name = new URL(ask.url()).pathname.split('/').pop();
    if (ask.method() === 'OPTIONS') return route.fulfill({ status: 200, headers: HEAD });
    await new Promise(done => setTimeout(done, slow));
    const answer = w.view && name === 'partner_view' ? w.view() : w.answers[name](ask.postDataJSON?.() ?? null, ask.method());
    await route.fulfill({ status: 200, headers: HEAD, contentType: 'application/json', body: JSON.stringify(answer ?? null) }).catch(() => {});
  });
  await page.goto(`http://localhost:${site.address().port}/index.html`);
  await page.waitForFunction(() => ['her', 'him'].includes(app.view) && !app.fetching);
  return { w, page, close: () => context.close() };
}
const her = { session: { access: 'a', refresh: 'r', until: 9e15, id: 'u1' } }, him = { token: 'a'.repeat(64) };
const view = (mood, text) => ({ name: 'Ana', mood, from_her: !!mood, symptoms: [], expecting: false, renew: false, ideas: ['One.'], week: [{ day: '2000-01-01', text }] });

await Promise.all([
  async () => {
    const { w, page, close } = await open(her, 200);
    await page.evaluate(() => { app.page = 'likes'; app.go('settings'); app.act('like', 'food', document.createElement('i')); app.act('like', 'walk', document.createElement('i')); });
    await page.waitForFunction(() => !app.jobs.size);
    ok(w.profile.likes.length === 2, 'two quick taps undo each other: ' + w.profile.likes);
    // Numbers wait a moment, but not if she leaves.
    const L = await page.evaluate(() => { app.page = null; const b = { dataset: { f: 'L' } }; for (let i = 0; i < 3; i++) app.act('length', '1', b); return S.her.L; });
    await page.evaluate(() => app.flush());
    await page.waitForFunction(() => !app.jobs.size);
    ok(w.profile.cycle_length === L, `three quick steps: the page says ${L}, the server ${w.profile.cycle_length}`);
    // A number she has typed stays there when she then taps a mood.
    await page.evaluate(() => app.act('today-diary'));
    await page.fill('input[name=weight]', '61,5');
    await page.click('[data-f=mood]');
    ok(await page.inputValue('input[name=weight]') === '61,5', 'the weight she typed is gone after tapping a mood');
    await close();
  },
  async () => {
    const { page, close } = await open(her);
    const plans = () => page.evaluate(() => (window.nativeCalls || []).filter(c => c[0] === 'plan').length), before = await plans();
    await page.evaluate(async () => { for (let i = 0; i < 3; i++) await app.refresh(); });
    ok(await plans() === before, 'alarms and widgets are made anew although nothing has changed');
    await page.evaluate(() => { app.f = { mood: 'tired', sym: [] }; app.f0 = []; app.go('feel'); });
    await page.clock.fastForward(11 * 60000);
    await page.waitForFunction(() => app.view === 'her', null, { timeout: 5000 }).catch(() => ok(false, 'yesterday’s answer is still open after midnight'));
    await close();
  },
  async () => {
    const { w, page, close } = await open(him);
    w.view = () => view('tired', 'Hello.');
    await page.evaluate(() => app.refresh());
    ok((await page.evaluate(() => app.ui.innerText)).includes('Ana is'), 'he doesn’t see her mood');
    w.view = () => new Promise(() => {});       // no answer any more
    await page.clock.fastForward(11 * 60000);
    await page.waitForFunction(() => !app.ui.innerText.includes('Ana is'), null, { timeout: 5000 }).catch(() => ok(false, 'he sees yesterday’s mood as today’s'));
    await close();
  },
  async () => {
    const { page, close } = await open(him);
    await page.clock.fastForward(61000);
    await page.clock.runFor(45000);
    ok(await page.evaluate(() => !isDrawing && app.el.classList.contains('rests')), 'looking for news keeps the drawing going');
    await page.mouse.click(200, 300);
    ok(await page.evaluate(() => isDrawing), 'a touch doesn’t wake it');
    await close();
  },
].map(test => test().catch(e => ok(false, e.message))));
await browser.close();
site.close();
console.log(bad ? `${bad} mistakes` : 'ok    quick taps, midnight, being left alone');
process.exit(bad ? 1 : 0);
