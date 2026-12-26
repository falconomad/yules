// Taps around at random, for her and for him, with a bad connection and an invented server that remembers things.
// It fails on any error in the page, on "undefined", "NaN" or "Invalid Date" on the screen, on a page without a way out, and on lost entries.
//   node monkey.mjs            a short round, as in the automatic checks
//   node monkey.mjs 60 400     60 people with 400 taps each. A third number runs only that one person again.
import { readFile } from 'node:fs/promises';
import { createServer } from 'node:http';
import { extname, join } from 'node:path';
import { chromium } from 'playwright-core';

const WEB = new URL('../../web/', import.meta.url).pathname, [people = 12, taps = 150, one] = process.argv.slice(2).map(Number);
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.webp': 'image/webp', '.woff2': 'font/woff2' };
const site = createServer(async (ask, answer) => {
  const file = join(WEB, new URL(ask.url, 'http://x').pathname), data = await readFile(file).catch(() => null);
  answer.writeHead(data ? 200 : 404, { 'content-type': TYPES[extname(file)] || 'text/plain' }).end(data);
});
await new Promise(done => site.listen(0, done));
const VERSION = (await readFile(join(WEB, 'legal.js'), 'utf8')).match(/\d{4}-\d\d-\d\d/)[0], DAY = 864e5;
const luck = seed => () => { seed = seed + 0x6D2B79F5 | 0; let t = Math.imul(seed ^ seed >>> 15, 1 | seed); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; };
const ago = n => { const d = new Date(Date.now() - n * DAY); return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`; };
const MOODS = ['happy', 'energetic', 'calm', 'sensitive', 'irritated', 'tired'], EMPTY = { mood: null, symptoms: [], flow: null, intimacy: null, pill: false, mucus: null, weight: null, temperature: null, note: null };

/** The server keeps what it is told, like the real one, but knows only one couple. */
function world(rnd) {
  const pick = list => list[Math.floor(rnd() * list.length)], w = { bad: 0, days: new Map(), periods: [], profile: null, partner: null, consents: [], seen: new Set() };
  const fresh = () => ({ name: 'Ana', cycle_length: 28, period_length: 5, cheeky: true, learns: true, reminders: {}, theme: 'mood', due_date: null, share_pregnancy: false, shares: ['mood'], paused: false, likes: [] });
  if (rnd() < .8) {
    w.profile = fresh();
    let d = Math.floor(rnd() * 50);
    for (let i = 0, n = 1 + Math.floor(rnd() * 25); i < n; i++) { w.periods.unshift({ start_date: ago(d), end_date: rnd() < .8 && d > 4 ? ago(d - 4) : null }); d += 21 + Math.floor(rnd() * 16) + (rnd() < .05 ? 80 : 0); }
    for (let i = 0; i < d; i++) if (rnd() < .6) w.days.set(ago(i), { ...EMPTY, mood: pick([...MOODS, null]), symptoms: rnd() < .3 ? ['cramps', pick(['flirty', 'headache', 'hot'])] : [], weight: rnd() < .2 ? 60 + rnd() * 5 : null, note: rnd() < .1 ? '<b>"quoted" & more</b>' : null });
    if (rnd() < .8) w.consents.push({ what: 'health', version: VERSION, given: true, at: new Date().toISOString() });
    if (rnd() < .7) w.partner = { name: pick(['Tom', '<i>O’Neil & "Co"</i>', 'A very long name that goes on and on and']), last_seen: new Date().toISOString() };
    if (w.partner && rnd() < .8) w.consents.push({ what: 'sharing', version: VERSION, given: true, at: new Date().toISOString() });
    if (rnd() < .2) w.profile.due_date = ago(-Math.floor(rnd() * 300) + 20);
  }
  const log = day => ({ ...EMPTY, ...w.days.get(day) });
  const answers = {
    signup: () => session(), token: () => session(), recover: () => ({}), verify: () => session(), user: () => ({}), logout: () => null,
    profiles: b => { if (b) w.profile = { ...fresh(), ...w.profile, ...b }; return w.profile ? [w.profile] : []; },
    periods: () => w.periods, day_logs: () => [...w.days].filter(([, e]) => e).map(([day, e]) => ({ day, ...e })).sort((a, b) => a.day < b.day ? 1 : -1).slice(0, 1000),
    partners: (b, method) => { if (method === 'DELETE') { w.partner = null; w.consents.unshift({ what: 'sharing', version: 'removed', given: false, at: new Date().toISOString() }); } return w.partner ? [w.partner] : []; },
    consents: () => w.consents, decide: b => { w.consents.unshift({ what: b.p_what, version: b.p_version, given: b.p_given, at: new Date().toISOString() }); if (b.p_shares) w.profile.shares = b.p_shares; return null; },
    create_invite: () => 'ABCDE-FGH23', my_week: () => Array.from({ length: 14 }, (_, n) => ({ day: ago(-n), text: 'Hello.' })),
    record_period: b => { w.periods = [...w.periods.filter(p => Math.abs(new Date(p.start_date) - new Date(b.p_start)) >= 15 * DAY), { start_date: b.p_start, end_date: b.p_end || null }].sort((x, y) => x.start_date < y.start_date ? -1 : 1); return null; },
    delete_account: () => { Object.assign(w, { profile: null, periods: [], partner: null, consents: [] }); w.days.clear(); return null; },
    apply_changes: b => b.p_changes.map(c => {
      if (w.seen.has(c.id)) return { id: c.id, state: 'ok' };
      w.seen.add(c.id);
      if (c.do === 'log') w.days.set(c.day, { ...log(c.day), ...c.set });
      if (c.do === 'period') answers.record_period({ p_start: c.start, p_end: c.end });
      if (c.do === 'unperiod') w.periods = w.periods.filter(p => p.start_date !== c.start);
      return { id: c.id, state: 'ok' };
    }),
    'tell-partner': () => ({ state: pick(['sent', 'known', 'nobody', 'unreachable', 'nothing', 'night', 'notready', 'failed']) }),
    redeem_invite: () => rnd() < .7 ? 'b'.repeat(64) : null, partner_leave: () => null, partner_key: () => true,
    partner_view: () => { const e = log(ago(0)); return rnd() < .02 ? null : { name: 'Ana', mood: e.mood, from_her: !!e.mood, symptoms: e.symptoms, expecting: false, renew: rnd() < .1, ideas: pick([[], ['One.'], ['One.', 'Two.', 'Three.']]), week: [{ day: ago(0), text: pick(['Hello.', 'Small things count double.']) }] }; },
  };
  const session = () => ({ access_token: 'a' + rnd(), refresh_token: 'r' + rnd(), expires_in: 3600, user: { id: 'u1' } }), head = { 'access-control-allow-origin': '*', 'access-control-allow-headers': '*', 'access-control-allow-methods': '*' };
  w.route = async route => {
    const ask = route.request(), name = new URL(ask.url()).pathname.split('/').pop();
    if (ask.method() === 'OPTIONS') return route.fulfill({ status: 200, headers: head });
    try {
      if (rnd() < .3) await new Promise(done => setTimeout(done, rnd() * 150));
      if (rnd() < w.bad) return rnd() < .5 ? await route.abort() : await route.fulfill({ status: 503, headers: head, body: 'ill' });
      const answer = answers[name](ask.postDataJSON?.() ?? null, ask.method()), late = rnd() < w.bad / 3;
      return late ? await route.abort() : await route.fulfill({ status: 200, headers: head, contentType: 'application/json', body: JSON.stringify(answer) });
    } catch (e) { if (!/closed|handled|Target/i.test(e.message)) throw e; }
  };
  return w;
}

const browser = await chromium.launch(process.env.CHROME ? { executablePath: process.env.CHROME } : { channel: 'chrome' });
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
    await page.route('https://*.supabase.co/**', w.route);
    const open = () => page.goto(`http://localhost:${site.address().port}/index.html`);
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
      if (end.left) found.add(end.left + ' entries are still waiting');
      if (end.days && w.profile) for (const [k, e] of w.days) if ((e.mood ?? null) !== (end.days[k] ?? null)) found.add(`${k}: the server has ${e.mood}, the page ${end.days[k]}`);
    }
  } catch (e) { found.add(e.message.split('\n')[0]); }
  await context.close();
  done++;
  if (found.size) { bad++; console.log(`FAIL  person ${n}, ${isHis ? 'his' : 'her'} phone, after ${path.length} taps\n      ${[...found].join('\n      ')}\n      before: ${path.slice(-8).join(', ')}`); }
}
const list = one ? [one] : Array.from({ length: people }, (_, i) => i + 1);
await Promise.all(Array.from({ length: 4 }, async () => { for (let n; (n = list.shift());) await person(n); }));
await browser.close();
site.close();
console.log(bad ? `${bad} of ${done} people had trouble` : `ok    ${done} people, ${taps} taps each`);
process.exit(bad ? 1 : 0);
