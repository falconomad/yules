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
    let answer;
    try { answer = await (w.view && name === 'partner_view' ? w.view() : w.answers[name](ask.postDataJSON?.() ?? null, ask.method())); } catch { return route.abort().catch(() => {}); }
    await route.fulfill({ status: 200, headers: HEAD, contentType: 'application/json', body: JSON.stringify(answer ?? null) }).catch(() => {});
  });
  await page.goto(`http://localhost:${site.address().port}/index.html`);
  await page.waitForFunction(() => ['her', 'him'].includes(app.view) && !app.fetching);
  return { w, page, close: () => context.close() };
}
const her = { session: { access: 'a', refresh: 'r', until: 9e15, id: 'u1' } }, him = { token: 'a'.repeat(64), hello: true };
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
  // He joins while she waits: she hears it once, wherever she is, and the code is gone.
  async () => {
    const { w, page, close } = await open(her), refresh = () => page.evaluate(() => app.refresh()), told = () => page.evaluate(() => app.banner.classList.contains('in') && app.banner.innerText);
    w.partner = null;
    await refresh();
    ok(!await told(), 'somebody is announced although nobody has joined');
    await page.evaluate(async () => { S.consent.sharing = { version: VERSION.sharing, given: true }; app.tab = 'partner'; app.go('her'); });
    await page.evaluate(() => app.invite().then(fetchHer));
    ok(await page.evaluate(() => S.invite?.code === 'ABCDE-FGH23' && !!S.invite.until && plan().extra.filter(x => x.text.startsWith('Your code')).length === 1), 'no code, or not exactly one reminder');
    // An answer from before the code was made must not take it away.
    let late;
    const invites = w.answers.invites;
    w.answers.invites = () => new Promise(done => { late = () => done([]); });
    await page.evaluate(() => { app.refresh(); });
    while (!late) await new Promise(done => setTimeout(done, 20));
    w.answers.invites = invites;
    await page.evaluate(() => app.invite());
    late();
    await page.waitForFunction(() => !app.fetching);
    ok(await page.evaluate(() => !!S.invite?.code), 'a late answer takes her new code away');
    w.invite = null;
    w.partner = { name: 'Tom', last_seen: new Date().toISOString(), joined_at: new Date(await page.evaluate(() => Date.now())).toISOString() };
    await refresh();
    ok((await told() || '').startsWith('Tom is in'), 'nobody tells her that he has joined: ' + await told());
    ok(await page.evaluate(() => !S.invite && app.ui.innerText.includes('Tom is in') && !plan().extra.some(x => x.text.startsWith('Your code'))), 'the page still waits, or she is still reminded');
    await page.evaluate(() => app.banner.classList.remove('in'));
    await refresh();
    ok(!await told(), 'she is told twice');
    await page.clock.fastForward(11 * 60000);
    await page.waitForFunction(() => app.ui.innerText.includes('Tom is with you'), null, { timeout: 5000 }).catch(() => ok(false, 'the next day he is still new'));
    await close();
  },
  // The connection fails while she marks what is nice for her: the page shows what is really saved.
  async () => {
    const { w, page, close } = await open(her), pressed = () => page.evaluate(() => [...app.ui.querySelectorAll('[data-a=like][aria-pressed=true]')].map(b => b.dataset.v).join());
    w.partner = null;
    w.invite = new Date(Date.now() + 2 * 864e5).toISOString();
    await page.evaluate(until => { S.invite = { code: 'ABCDE-FGH23', until, sent: true }; app.tab = 'partner'; return fetchHer().then(() => app.go('her')); }, w.invite);
    const profiles = w.answers.profiles, tap = v => page.evaluate(v => app.ui.querySelector(`[data-a=like][data-v=${v}]`).click(), v);
    await tap('tea'); await tap('hugs');
    await page.waitForFunction(() => !app.jobs.size);
    ok(await pressed() === 'tea,hugs' && w.profile.likes.join() === 'tea,hugs', 'two quick marks: ' + await pressed() + ' / ' + w.profile.likes);
    w.answers.profiles = b => { if (b) throw new Error('gone'); return profiles(); };
    await tap('film');
    await page.waitForFunction(() => !app.jobs.size);
    ok(await pressed() === 'tea,hugs', 'a mark that wasn’t saved stays: ' + await pressed());
    await close();
  },
  // Signing out or leaving while news is still on its way: a late answer must not bring anything back.
  async () => {
    const { w, page, close } = await open(her), kept = () => page.evaluate(() => [S.her && 'her in memory', ...Object.keys(localStorage).filter(k => localStorage[k] !== 'null' && ['yules:her', 'yules:session'].includes(k)), app.view !== 'welcome' && app.view, app.banner.classList.contains('in') && app.banner.innerText].filter(Boolean).join(', '));
    let late;
    w.answers.my_week = () => new Promise(done => { late = () => done([]); });
    await page.evaluate(() => { app.refresh(); });
    while (!late) await new Promise(done => setTimeout(done, 20));
    await page.evaluate(() => { app.page = null; app.go('settings'); app.act('out', undefined, document.createElement('i')); });
    await page.waitForFunction(() => app.view === 'welcome' && !app.jobs.size);
    late();
    await page.waitForFunction(() => !app.fetching);
    ok(await kept() === '', 'signed out, and a late answer brought back: ' + await kept());
    await close();
  },
  async () => {
    const { page, close } = await open(him, 300);
    await page.evaluate(async () => { await app.act('leave', undefined, document.createElement('i')); app.act('join'); app.ui.querySelector('input[name=name]').value = 'Tom'; app.ui.querySelector('.code').value = 'ABCDE-12345'; app.act('open', undefined, document.createElement('i')); app.act('back'); });
    ok(await page.evaluate(() => app.view) === 'join', 'he can go back and sign in while his code is being checked');
    await page.waitForFunction(() => !app.jobs.size);
    await page.evaluate(() => app.act('back'));
    ok(await page.evaluate(() => app.view !== 'join'), 'the page stays stuck after his code was checked');
    await close();
  },
  // The keyboard takes half of the screen. The button after the last field has to be above it.
  async () => {
    const { page, close } = await open(him);
    await page.evaluate(() => app.act('leave', undefined, document.createElement('i')));
    await page.waitForFunction(() => app.view === 'welcome' && !app.jobs.size);
    for (const [view, first, last] of [['join', '[name=name]', '.code'], ['login', '[name=email]', '[name=password]'], ['signup', '[name=name]', '[name=password]']]) for (const [width, height] of [[402, 472], [360, 420], [375, 380]]) {
      await page.setViewportSize({ width, height: height + 340 });
      await page.evaluate(v => { document.documentElement.style.setProperty('--top', '59px'); app.go(v); }, view);
      await page.focus(first);
      await page.setViewportSize({ width, height });
      await page.waitForTimeout(100);
      await page.focus(last);
      const { button, field } = await page.evaluate(() => ({ button: app.ui.querySelector('.pill.main').getBoundingClientRect().bottom, field: document.activeElement.getBoundingClientRect().top }));
      ok(button <= height && field >= 0, `${view}, ${width}x${height}: the keyboard hides the button (${Math.round(button)}) or the field (${Math.round(field)})`);
    }
    await close();
  },
  // An iPhone tells the page that it was turned before the page has its new size.
  async () => {
    const { page, close } = await open(her);
    await page.evaluate(() => { app.tab = 'calendar'; app.go('her'); });
    await page.setViewportSize({ width: 780, height: 390 });
    await page.waitForTimeout(100);
    // Buttons and the camera may be at the side then. Nothing of the page lies below them.
    const edge = await page.evaluate(() => { inset(0, 0, 40, 48); const all = [...app.ui.querySelectorAll('button')].map(b => b.getBoundingClientRect()).filter(b => b.width); app.sure(); const s = app.ui.querySelector('.sheet').getBoundingClientRect(); app.ui.querySelector('.sheet [data-a=shut]').click(); inset(0, 0); return [Math.min(...all.map(b => b.left)), Math.max(s.right, ...all.map(b => b.right))]; });
    ok(edge[0] >= 40 && edge[1] <= 732, 'the bar at the side covers a button: ' + edge);
    await page.evaluate(() => { app.el.style.width = '780px'; });       // still as wide as before
    await page.setViewportSize({ width: 390, height: 780 });
    await page.waitForTimeout(100);
    await page.evaluate(() => { app.el.style.width = ''; });
    await page.waitForTimeout(1200);      // it glides there
    const middle = await page.evaluate(() => { const b = app.cv.getBoundingClientRect(); return b.left + b.width / 2; });
    ok(Math.abs(middle - 195) < 5, 'after turning the phone Pip stands at ' + Math.round(middle) + ' instead of 195');
    await close();
  },
  // Signing in fails, and she tries again: what went wrong before is no longer on the page while it works.
  async () => {
    const { w, page, close } = await open(him, 300), token = w.answers.token, trouble = () => page.evaluate(() => app.ui.querySelector('.err').textContent);
    await page.evaluate(() => app.act('leave', undefined, document.createElement('i')));
    await page.waitForFunction(() => app.view === 'welcome' && !app.jobs.size);
    w.answers.token = () => { throw new Error('gone'); };
    const go = () => page.evaluate(() => { app.act('enter', undefined, document.createElement('i')); });
    await page.evaluate(() => { app.act('login'); app.ui.querySelector('[name=email]').value = 'ana@example.com'; app.ui.querySelector('[name=password]').value = 'longenough'; });
    await go();
    await page.waitForFunction(() => !app.jobs.size);
    ok((await trouble()).startsWith('No connection'), 'signing in fails without a word');
    w.answers.token = token;
    await go();
    ok(await trouble() === '', 'the old trouble stays on the page while she tries again');
    await page.waitForFunction(() => app.view !== 'login', null, { timeout: 5000 }).catch(() => ok(false, 'the second try doesn’t bring her in'));
    await close();
  },
  // Signed in, but the connection is gone before anything of hers has arrived.
  async () => {
    const { w, page, close } = await open(him), week = w.answers.my_week;
    w.consents.unshift({ what: 'health', version: await page.evaluate(() => VERSION.health), given: true, at: new Date().toISOString() });
    w.partner = null;
    await page.evaluate(() => app.act('leave', undefined, document.createElement('i')));
    await page.waitForFunction(() => app.view === 'welcome' && !app.jobs.size);
    w.answers.my_week = () => { throw new Error('gone'); };
    await page.evaluate(() => { app.act('login'); app.ui.querySelector('[name=email]').value = 'ana@example.com'; app.ui.querySelector('[name=password]').value = 'longenough'; app.act('enter', undefined, document.createElement('i')); });
    await page.waitForFunction(() => !app.jobs.size);
    ok(await page.evaluate(() => app.view) === 'offline', 'signed in without a connection, she is still asked to sign in');
    w.answers.my_week = week;
    await page.evaluate(() => app.act('again'));
    await page.waitForFunction(() => app.view === 'her', null, { timeout: 5000 }).catch(() => ok(false, '“Try again” doesn’t bring her in'));
    await close();
  },
  async () => {
    const { w, page, close } = await open(him);
    let late;
    w.view = () => new Promise(done => { late = () => done(view('tired', 'Hello.')); });
    await page.evaluate(() => { app.refresh(); });
    while (!late) await new Promise(done => setTimeout(done, 20));
    await page.evaluate(() => app.act('leave', undefined, document.createElement('i')));
    await page.waitForFunction(() => app.view === 'welcome' && !app.jobs.size);
    late();
    await page.waitForFunction(() => !app.fetching);
    const back = await page.evaluate(() => [S.him && 'her in his memory', localStorage['yules:him'] && 'her day on his phone', app.view !== 'welcome' && app.view].filter(Boolean).join(', '));
    ok(back === '', 'he left, and a late answer brought back: ' + back);
    await close();
  },
].map(test => test().catch(e => ok(false, e.message))));
await browser.close();
site.close();
console.log(bad ? `${bad} mistakes` : 'ok    quick taps, midnight, being left alone');
process.exit(bad ? 1 : 0);
