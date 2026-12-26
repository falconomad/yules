// Taps around at random, for her and for him, with a bad connection and an invented server that remembers things.
// It fails on any error in the page, on "undefined", "NaN" or "Invalid Date" on the screen, on a page without a way out, and on lost entries.
//   node monkey.mjs            a short round, as in the automatic checks
//   node monkey.mjs 60 400     60 people with 400 taps each. A third number runs only that one person again.
import { readFile } from 'node:fs/promises';
import { createServer } from 'node:http';
import { extname, join } from 'node:path';
import { chromium } from 'playwright-core';
import { luck, world } from './server.mjs';

const WEB = new URL('../../web/', import.meta.url).pathname, [people = 12, taps = 150, one] = process.argv.slice(2).map(Number);
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.webp': 'image/webp', '.woff2': 'font/woff2' };
const site = createServer(async (ask, answer) => {
  const file = join(WEB, new URL(ask.url, 'http://x').pathname), data = await readFile(file).catch(() => null);
  answer.writeHead(data ? 200 : 404, { 'content-type': TYPES[extname(file)] || 'text/plain' }).end(data);
});
await new Promise(done => site.listen(0, done));
/** Hands what the page asks to the invented server, over a bad connection. */
const HEAD = { 'access-control-allow-origin': '*', 'access-control-allow-headers': '*', 'access-control-allow-methods': '*' };
const line = (w, rnd) => async route => {
  const ask = route.request(), name = new URL(ask.url()).pathname.split('/').pop();
  if (ask.method() === 'OPTIONS') return route.fulfill({ status: 200, headers: HEAD });
  try {
    if (rnd() < .3) await new Promise(done => setTimeout(done, rnd() * 150));
    if (rnd() < w.bad) return rnd() < .5 ? await route.abort() : await route.fulfill({ status: 503, headers: HEAD, body: 'ill' });
    const answer = w.answers[name](ask.postDataJSON?.() ?? null, ask.method()), late = rnd() < w.bad / 3;
    return late ? await route.abort() : await route.fulfill({ status: 200, headers: HEAD, contentType: 'application/json', body: JSON.stringify(answer) });
  } catch (e) { if (!/closed|handled|Target/i.test(e.message)) throw e; }
};

// The invented server answers. Even a question that slips past it, for example while a page closes, never reaches the live one.
const OFFLINE = ['--no-proxy-server', '--host-resolver-rules=MAP *.supabase.co ~NOTFOUND'];
const browser = await chromium.launch({ ...(process.env.CHROME ? { executablePath: process.env.CHROME } : { channel: 'chrome' }), args: OFFLINE });
let bad = 0, done = 0;
async function person(n) {
  const rnd = luck(n * 7919), w = world(rnd), isHis = rnd() < .3, path = [], found = new Set();
  const context = await browser.newContext({ viewport: rnd() < .2 ? { width: 700, height: 360 } : { width: 360, height: 660 }, reducedMotion: rnd() < .5 ? 'reduce' : 'no-preference' }), page = await context.newPage();
  page.on('pageerror', e => found.add('error: ' + (e.stack || e.message).split('\n').slice(0, 3).join(' ')));
  page.on('console', m => { if (m.type() === 'error' && !/Failed to load resource|ERR_/.test(m.text())) found.add('console: ' + m.text().slice(0, 300)); });
  try {
    page.setDefaultTimeout(8000);
    await page.addInitScript(([kept]) => {
      const real = HTMLCanvasElement.prototype.getContext;
      HTMLCanvasElement.prototype.getContext = function (kind, ...x) { return kind === 'webgl2' ? null : real.call(this, kind, ...x); };
      if (!localStorage.length) for (const k in kept) localStorage.setItem('yules:' + k, JSON.stringify(kept[k]));
      window.addEventListener('unhandledrejection', e => console.error('unhandled: ' + (e.reason?.stack || e.reason)));
    }, [isHis ? (rnd() < .7 ? { token: 'a'.repeat(64) } : {}) : w.profile ? { session: { access: 'a', refresh: 'r', until: 9e15, id: 'u1' } } : {}]);
    await page.route('https://*.supabase.co/**', line(w, rnd));
    const open = async () => {
      await page.goto(`http://localhost:${site.address().port}/index.html`);
      // A real phone needs a moment for everything it is asked, longest for keeping something.
      await page.evaluate(() => { const real = native; window.native = async (what, value) => { await new Promise(done => setTimeout(done, what === 'save' ? 25 : 4)); return real(what, value); }; });
    };
    await open();
    for (let i = 0; i < taps && !found.size; i++) {
      if (i % 40 === 0) w.bad = [0, .1, .4, 0][i / 40 % 4];
      const r = rnd(), dice = rnd(), dice2 = rnd();
      if (r < .015) { path.push('open again'); await open(); }
      else if (r < .03) { path.push('turn'); const s = page.viewportSize(); await page.setViewportSize({ width: s.height, height: s.width }); }
      else if (r < .06) { path.push('back'); await page.evaluate(() => back()); }
      else if (r < .08) { path.push('come back'); await page.evaluate(() => awake()); }
      else if (r < .09) { path.push('letters'); await page.evaluate(x => looks({ letters: x, night: x > 1.4 }), .85 + dice * 1.2); }
      else path.push(await page.evaluate(([dice, dice2]) => {
        const seen = e => { const b = e.getBoundingClientRect(); return b.width && b.height && !e.closest('[inert]'); };
        for (const f of [...document.querySelectorAll('.ui input,.ui textarea')].filter(seen)) {
          if (dice2 < .5 && f.value && f.name !== 'code') continue;
          const v = { email: 'ana@example.com', password: 'longenough', name: 'Ana <b>', weight: ['61,5', '', 'x', '900'][dice2 * 4 | 0], temperature: ['36.6', '99'][dice2 * 2 | 0], due: `2027-0${1 + (dice2 * 9 | 0)}-11`, code: '123456', note: '<script>x</' + 'script> "note"', morning: '08:15', pill: '20:05', his: '07:45' }[f.name] ?? (f.className === 'code' ? 'ABCDE12345' : '');
          f.value = v; f.dispatchEvent(new Event('input', { bubbles: true })); f.dispatchEvent(new Event('change', { bubbles: true }));
        }
        const curve = document.querySelector('.curve');
        if (curve && seen(curve) && dice < .15) { const b = curve.getBoundingClientRect(), at = x => ({ bubbles: true, pointerId: 1, clientX: b.left + b.width * x, clientY: b.top + 9 }); const real = curve.setPointerCapture; curve.setPointerCapture = () => {}; curve.dispatchEvent(new PointerEvent('pointerdown', at(dice2))); for (let i = 0; i < 12; i++) curve.dispatchEvent(new PointerEvent('pointermove', at(i / 11))); curve.dispatchEvent(new PointerEvent('pointerup', at(1))); curve.setPointerCapture = real; return 'slide'; }
        const all = [...document.querySelectorAll('.ui button')].filter(seen);
        if (!all.length) return 'nothing to tap in ' + app.view;
        const b = all[dice * all.length | 0];
        // Leaving for good is rare, or everybody would be gone after a minute.
        if (['delete', 'out', 'out-anyway', 'leave'].includes(b.dataset.a) && dice2 < .7) return 'nearly ' + b.dataset.a;
        b.click();
        return (b.dataset.a || b.className) + (b.dataset.v ? ':' + b.dataset.v : '');
      }, [dice, dice2]));
      if (rnd() < .6) await page.waitForTimeout(rnd() * 60);
      const wrong = await page.evaluate(() => {
        const text = app.ui.innerText + app.banner.innerText + [...app.ui.querySelectorAll('[aria-label],[aria-valuetext]')].map(e => e.getAttribute('aria-label') + e.getAttribute('aria-valuetext')).join(' ').replaceAll('null', '');
        const odd = text.match(/.{0,30}(undefined|NaN|Invalid Date|\[object|null).{0,30}/);
        return odd ? 'odd words: ' + odd[0] : app.view !== 'waiting' && ![...app.ui.querySelectorAll('button')].some(b => !b.closest('[inert]')) ? 'no way out of ' + app.view : app.ui.querySelector('b b, i i, script') ? 'somebody’s words became part of the page' : app.ui.querySelectorAll('.sheet').length > 1 ? 'two questions at once' : '';
      });
      if (wrong) found.add(wrong);
    }
    // In the end the connection is good again. Then nothing may be stuck.
    w.bad = 0;
    if (!found.size) {
      await page.waitForFunction(() => !app.fetching && !app.ui.querySelector('.busy') && !app.ui.matches('.busy'), null, { timeout: 20000 }).catch(() => found.add('something never ends'));
      await page.evaluate(() => { again.at = 0; return app.refresh(); });
      await page.waitForTimeout(300);
      const end = await page.evaluate(() => ({ view: app.view, left: S.outbox.length, days: S.her && Object.fromEntries(Object.entries(S.days).map(([k, e]) => [k, e.mood])) }));
      // Nobody is signed in or connected any more: then nothing of her may be left on the phone.
      if (end.view === 'welcome') for (const k of await page.evaluate(() => [S.her && 'her', S.him && 'him', ...['her', 'him', 'session', 'token', 'done'].filter(k => localStorage['yules:' + k])].filter(Boolean))) found.add('left behind after signing out: ' + k);
      if (end.left) found.add(end.left + ' entries are still waiting');
      if (end.days && w.profile) for (const [k, e] of w.days) if ((e.mood ?? null) !== (end.days[k] ?? null)) found.add(`${k}: the server has ${e.mood}, the page ${end.days[k]}`);
    }
  } catch (e) { found.add(e.message.split('\n')[0]); }
  await context.close();
  done++;
  if (found.size) { bad++; console.log(`FAIL  person ${n}, ${isHis ? 'his' : 'her'} phone, after ${path.length} taps\n      ${[...found].join('\n      ')}\n      before: ${path.slice(-(+process.env.LAST || 8)).join(', ')}`); }
}
const list = one ? [one] : Array.from({ length: people }, (_, i) => i + 1);
await Promise.all(Array.from({ length: 4 }, async () => { for (let n; (n = list.shift());) await person(n); }));
await browser.close();
site.close();
console.log(bad ? `${bad} of ${done} people had trouble` : `ok    ${done} people, ${taps} taps each`);
process.exit(bad ? 1 : 0);
