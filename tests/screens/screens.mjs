// Opens every page in a real browser, by day and in the evening, with normal, large and twice as large letters.
// It fails on accessibility mistakes (axe), on weak contrast, and on anything that is cut off or too small to tap.
// The server is invented. Pictures for a person to look at: YULES_PICTURES=folder npm test
import { readFile } from 'node:fs/promises';
import { createServer } from 'node:http';
import { createRequire } from 'node:module';
import { extname, join } from 'node:path';
import { chromium } from 'playwright-core';

const WEB = new URL('../../web/', import.meta.url).pathname, AXE = await readFile(createRequire(import.meta.url).resolve('axe-core/axe.min.js'), 'utf8');
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.webp': 'image/webp', '.woff2': 'font/woff2' };
const site = createServer(async (ask, answer) => {
  const file = join(WEB, new URL(ask.url, 'http://x').pathname), data = await readFile(file).catch(() => null);
  answer.writeHead(data ? 200 : 404, { 'content-type': TYPES[extname(file)] || 'text/plain' }).end(data);
});
await new Promise(done => site.listen(0, done));

const ago = n => new Date(Date.now() - n * 864e5).toISOString().slice(0, 10), VERSION = (await readFile(join(WEB, 'legal.js'), 'utf8')).match(/\d{4}-\d\d-\d\d/)[0];
const HER = { session: { access: 'a', refresh: 'r', until: 9e15, id: 'u1' } }, HIM = { token: 'a'.repeat(64), hello: true };
const soon = new Date(Date.now() + 2.5 * 864e5).toISOString(), late = ago(1) + 'T10:00:00+00:00', code = (until, sent) => ({ ...HER, her: { her: { name: 'Ana', L: 28, P: 5, rem: {}, periods: [{ s: ago(12), e: null }] }, days: {}, week: [], invite: { code: 'ABCDE-FGH23', until, sent } } });
const log = (n, mood, more) => ({ day: ago(n), mood, symptoms: [], flow: null, intimacy: null, mucus: null, pill: false, weight: null, temperature: null, note: null, ...more });

/** The invented server. `now` is what this page needs to be different. */
function server({ mood = null, view = {}, ...now } = {}) {
  const profile = { name: 'Ana', cycle_length: 28, period_length: 5, cheeky: true, learns: true, reminders: {}, theme: 'mood', due_date: null, share_pregnancy: false, shares: ['mood', 'cramps'], paused: false, likes: ['tea', 'walk'], ...now.profile };
  const logs = [...(mood ? [log(0, mood)] : []), ...Array.from({ length: 40 }, (_, i) => log(i + 1, ['calm', 'happy', 'tired', 'irritated'][i % 4], i % 3 ? {} : { symptoms: ['cramps', 'headache'], weight: 60 + i / 10 }))];
  const answers = {
    profiles: now.isNew ? [] : [profile], periods: [98, 70, 41, 12].map(n => ({ start_date: ago(n), end_date: ago(n - 4) })), day_logs: logs, partners: now.isAlone ? [] : [{ name: 'Tom', last_seen: new Date().toISOString(), joined_at: now.joined || ago(60) + 'T10:00:00+00:00' }],
    invites: now.invite ? [{ expires_at: now.invite }] : [],
    consents: now.asks ? [] : ['health', 'sharing'].map(what => ({ what, version: VERSION, given: true, at: new Date().toISOString() })),
    create_invite: 'ABCDE-FGH23', my_week: [{ day: ago(0), text: 'Hello.' }], partner_view: { name: 'Ana', mood, from_her: !!mood, symptoms: [], expecting: false, renew: false, ideas: ['Make her favourite hot drink and bring it to her.', 'Suggest a short walk.'], week: [{ day: ago(0), text: 'Small things count double.' }], ...view },
  };
  answers.his_screen = answers.partner_view;
  return route => {
    const name = new URL(route.request().url()).pathname.split('/').pop(), body = answers[name] ?? null;
    return route.fulfill({ status: 200, headers: { 'access-control-allow-origin': '*', 'access-control-allow-headers': '*', 'access-control-allow-methods': '*' }, contentType: 'application/json', body: JSON.stringify(body) });
  };
}

const MOODS = ['happy', 'energetic', 'calm', 'sensitive', 'irritated', 'tired'], click = (a, v) => ({ a, v });
/** Name, what the phone has kept, the server, and what is tapped to get there. */
const PAGES = [
  ['welcome', {}, {}], ['sign up', {}, {}, [click('signup')]], ['log in', {}, {}, [click('signup'), click('login')]], ['his code', {}, {}, [click('join')]],
  ['agree', HER, { isNew: true, asks: true }], ['her today', HER, {}], ['say it', HER, {}, [click('wrong')]], ['are you sure', HER, {}, [click('settings'), click('sure')]], ['terms', HER, {}, [click('settings'), click('page', 'privacy'), click('legal', 'terms')]],
  ...MOODS.map(mood => ['her ' + mood, HER, { mood }]),
  ['calendar', HER, {}, [click('tab', 'calendar')]], ['diary', HER, {}, [click('tab', 'calendar'), click('open-day')]], ['insights', HER, {}, [click('tab', 'insights')]],
  ['partner', HER, {}, [click('tab', 'partner')]], ['invite', HER, { isAlone: true }, [click('tab', 'partner')]],
  ['he is in', HER, { joined: new Date().toISOString() }, [click('tab', 'partner')]], ['paused', HER, { profile: { paused: true } }, [click('tab', 'partner')]],
  ['her code', code(soon, false), { isAlone: true, invite: soon }, [click('tab', 'partner')]], ['her code is sent', code(soon, true), { isAlone: true, invite: soon }, [click('tab', 'partner')]],
  ['one like', code(soon, true), { isAlone: true, invite: soon, mood: 'calm', profile: { likes: ['tea'] } }, [click('tab', 'partner')]],
  ['her code has run out', code(late, true), { isAlone: true, invite: late }, [click('tab', 'partner')]], ['her code from another phone', HER, { isAlone: true, invite: soon }, [click('tab', 'partner')]],
  ['his screen quiet', HER, {}, [click('tab', 'partner'), click('look')]], ['his screen', HER, { mood: 'tired', view: { symptoms: ['cramps', 'headache'] } }, [click('tab', 'partner'), click('look')]],
  ['what he will see', code(soon, true), { isAlone: true, invite: soon }, [click('tab', 'partner'), click('look')]],
  ['settings', HER, {}, [click('settings')]], ...['cycle', 'reminders', 'looks', 'likes', 'privacy'].map(p => ['settings ' + p, HER, {}, [click('settings'), click('page', p)]]),
  ['pregnant', HER, { profile: { due_date: ago(-100) } }],
  ['him for the first time', { ...HIM, hello: null }, { mood: 'calm' }], ['him quiet', HIM, {}], ...MOODS.map(mood => ['him ' + mood, HIM, { mood }]), ['his settings', HIM, {}, [click('settings')]],
];

/** What a person would trip over. Runs inside the page. */
function trouble(big) {
  const out = [], seen = e => { const b = e.getBoundingClientRect(), s = getComputedStyle(e); return b.width > 0 && b.height > 0 && s.visibility !== 'hidden'; };
  const name = e => (e.dataset.a || e.className || e.tagName) + ' "' + (e.innerText || '').trim().slice(0, 30) + '"', W = innerWidth, H = innerHeight;
  for (const e of document.querySelectorAll('.ui *')) {
    if (!seen(e) || e.closest('svg')) continue;
    const b = e.getBoundingClientRect(), s = getComputedStyle(e);
    if (e.matches('button,p,h1,h2,span,label,input,.word i') && (b.left < -1 || b.right > W + 1)) out.push('off the side: ' + name(e));
    if (e.matches('button:not(.bubble)') && (e.scrollHeight > e.clientHeight + 3 || e.scrollWidth > e.clientWidth + 3)) out.push('text cut off: ' + name(e));
    if (e.matches('button') && Math.min(b.height, b.width) < (e.matches('.d') ? 38 : 43.5)) out.push(`too small to tap (${Math.round(b.width)}×${Math.round(b.height)}): ` + name(e));
    // Everything has to be on the page or within something that scrolls.
    if (e.matches('button,p,h1') && b.bottom > H + 1 && !e.closest('.body,.sheet')) out.push('below the screen: ' + name(e));
  }
  const body = document.querySelector('.body');
  if (body && seen(body) && body.clientHeight < (big ? 120 : 150) && body.scrollHeight > body.clientHeight + 4) out.push('hardly any room to read: ' + body.clientHeight);
  return [...new Set(out)];
}

// The invented server answers. Even a question that slips past it, for example while a page closes, never reaches the live one.
const OFFLINE = ['--no-proxy-server', '--host-resolver-rules=MAP *.supabase.co ~NOTFOUND'];
const browser = await chromium.launch({ ...(process.env.CHROME ? { executablePath: process.env.CHROME } : { channel: 'chrome' }), args: OFFLINE });
let bad = 0, count = 0;
async function look(scheme, text, [title, kept, now, taps = []]) {
  const context = await browser.newContext({ viewport: { width: 375, height: 700 }, colorScheme: scheme, reducedMotion: 'reduce', deviceScaleFactor: 1 }), page = await context.newPage(), found = [];
  try {
    page.setDefaultTimeout(5000);
    page.on('pageerror', e => found.push('error: ' + e.message));
    // Without 3D the painted figures stand in. That is much faster, and enough unless somebody wants to see it.
    if (!process.env.YULES_PICTURES) await page.addInitScript(() => { const real = HTMLCanvasElement.prototype.getContext; HTMLCanvasElement.prototype.getContext = function (kind, ...x) { return kind === 'webgl2' ? null : real.call(this, kind, ...x); }; });
    await page.addInitScript(([kept, text]) => { window.still = true; window.textSize = text; for (const k in kept) localStorage.setItem('yules:' + k, JSON.stringify(kept[k])); }, [kept, text]);
    await page.route('https://*.supabase.co/**', server(now));
    await page.goto(`http://localhost:${site.address().port}/index.html`);
    await page.waitForFunction(() => app.view && app.view !== 'waiting');
    for (const { a, v } of taps) {
      const button = page.locator(`[data-a="${a}"]${v ? `[data-v="${v}"]` : ''}`).first();
      await button.waitFor({ state: 'attached', timeout: 4000 });
      await button.evaluate(b => b.click());
    }
    await page.waitForTimeout(500);
    if (process.env.YULES_PICTURES) {
      await page.evaluate(() => { for (let i = 0; i < 60; i++) app.frame(1, .05, .016); });
      await page.waitForTimeout(150);
      await page.screenshot({ path: join(process.env.YULES_PICTURES, `${title}-${scheme}-${text}.png`.replaceAll(' ', '_')) });
    }
    found.push(...await page.evaluate(trouble, text > 1.5));
    // The sky is brightest or darkest at the top, so that is the hardest place to read. Without pictures axe can measure everything.
    await page.evaluate(() => { app.sky.style.background = app.top; document.querySelectorAll('canvas').forEach(c => { c.style.display = 'none'; }); });
    await page.evaluate(AXE);
    const { violations, incomplete } = await page.evaluate(() => axe.run(document, { runOnly: ['wcag2a', 'wcag2aa', 'wcag21a', 'wcag21aa', 'wcag22aa', 'best-practice'], resultTypes: ['violations', 'incomplete'] }));
    for (const v of [...violations, ...incomplete.filter(x => x.id !== 'color-contrast')]) for (const n of v.nodes) found.push(`${v.id}: ${n.target.join(' ')} ${n.any[0]?.message || v.help}`);
  } catch (e) { found.push(e.message.split('\n')[0]); }
  await context.close();
  count++;
  if (found.length) { bad++; console.log(`FAIL  ${title}, ${scheme}, text ${text}\n${[...new Set(found)].slice(0, 12).map(x => '      ' + x).join('\n')}`); }
}

// Some of it: node screens.mjs "her today" dark 2
const [only, scheme, text] = process.argv.slice(2), jobs = ['light', 'dark'].flatMap(s => [1, 1.3, 2].flatMap(t => PAGES.filter(p => !only || p[0].includes(only)).map(p => [s, t, p]))).filter(([s, t]) => (!scheme || s === scheme) && (!text || t === +text));
await Promise.all(Array.from({ length: 4 }, async () => { for (let j; (j = jobs.shift());) await look(...j); }));

/** What only shows while the page is used. Each starts from a fresh page. */
async function use(name, kept, now, options, act) {
  if (only || scheme) return;
  const context = await browser.newContext({ viewport: { width: 375, height: 700 }, ...options }), page = await context.newPage();
  page.setDefaultTimeout(5000);
  let wrong;
  try {
    await page.addInitScript(kept => { const real = HTMLCanvasElement.prototype.getContext; HTMLCanvasElement.prototype.getContext = function (kind, ...x) { return kind === 'webgl2' ? null : real.call(this, kind, ...x); }; for (const k in kept) localStorage.setItem('yules:' + k, JSON.stringify(kept[k])); }, kept);
    await page.route('https://*.supabase.co/**', server(now));
    await page.goto(`http://localhost:${site.address().port}/index.html`);
    await page.waitForFunction(() => app.view && app.view !== 'waiting');
    wrong = await act(page);
  } catch (e) { wrong = e.message.split('\n')[0]; }
  await context.close();
  count++;
  if (wrong) { bad++; console.log(`FAIL  ${name}\n      ${wrong}`); }
}
const frames = page => page.evaluate(() => new Promise(done => { let n = 0; const old = app.frame; app.frame = function (...x) { n++; return old.apply(this, x); }; setTimeout(() => { app.frame = old; done(n); }, 600); }));
await Promise.all([
  use('nothing is drawn when nobody is looking', HER, {}, { reducedMotion: 'reduce' }, async page => {
    if (!await frames(page)) return 'nothing is drawn at the start';
    await page.waitForTimeout(3300);
    if (await frames(page)) return 'it is still drawing';
    await page.locator('[data-a="settings"]').click();
    if (!await frames(page)) return 'a tap doesn’t wake it';
  }),
  use('evening comes while the app is open', HER, {}, { colorScheme: 'light' }, async page => {
    const day = await page.evaluate(() => app.top);
    await page.emulateMedia({ colorScheme: 'dark' });
    await page.waitForTimeout(100);
    if (await page.evaluate(() => app.top) === day) return 'the sky stays bright';
    await page.evaluate(() => looks({ night: false }));
    if (await page.evaluate(() => app.top) !== day) return 'the phone’s own setting isn’t followed';
  }),
  use('back on Android', HER, {}, {}, async page => {
    if (await page.evaluate(() => back())) return 'back does something on the first page';
    await page.locator('[data-a="settings"]').click();
    await page.locator('[data-a="page"][data-v="privacy"]').click();
    await page.locator('[data-v="terms"]').click();
    const steps = [];
    for (let i = 0; i < 4; i++) steps.push(await page.evaluate(() => (back() ? '' : 'out ') + app.view + (document.querySelector('.sheet') ? ' sheet' : '') + (app.page || '')));
    if (steps.join() !== 'settingsprivacy,settings,her,out her') return steps.join();
  }),
  use('a screen reader: titles, dialogs and “done”', HER, {}, {}, async page => {
    await page.locator('[data-a="settings"]').click();
    if (await page.evaluate(() => document.activeElement.innerText) !== 'Settings') return 'it doesn’t start at the title of a new page';
    await page.locator('[data-a="sure"]').click();
    if (await page.evaluate(() => document.activeElement.innerText) !== 'Delete everything?') return 'it doesn’t hear the question';
    if (await page.evaluate(() => !document.querySelector('.top').inert)) return 'the page behind the question can still be reached';
    await page.keyboard.press('Escape');
    if (await page.evaluate(() => document.querySelector('.sheet') || document.querySelector('.top').inert)) return 'Escape doesn’t close it';
  }),
  use('his first day: the sheet comes once, also when news arrives meanwhile', { token: HIM.token }, {}, {}, async page => {
    const sheet = () => page.locator('.sheet').count(), text = await page.locator('.sheet').innerText();
    if (!text.includes('what Ana chooses to tell you') || !text.includes('Make her favourite hot drink')) return 'it says something else: ' + text;
    await page.evaluate(() => { S.him.sign = 'old'; return app.refresh(); });
    if (await sheet() !== 1) return 'news takes the sheet away unread, or brings two';
    if (!await page.evaluate(() => back())) return 'Android’s back doesn’t close it';
    if (await sheet()) return 'it stays';
    await page.reload();
    await page.waitForFunction(() => app.view === 'him' && !app.fetching);
    if (await sheet()) return 'it comes a second time';
  }),
  use('her look at his screen changes nothing of hers', HER, { mood: 'tired', view: { symptoms: ['cramps'] } }, {}, async page => {
    await page.locator('[data-a="tab"][data-v="partner"]').click();
    const plans = () => page.evaluate(() => JSON.stringify((window.nativeCalls || []).filter(c => c[0] === 'plan'))), before = await plans();
    await page.locator('[data-a="look"]').click();
    await page.waitForFunction(() => app.view === 'peek');
    const seen = await page.evaluate(() => [app.who, app.ui.innerText]);
    if (seen[0] !== 1 || !/This is Tom’s phone today[^]*Ana is tired[^]*A warm water bottle/.test(seen[1])) return 'it isn’t his screen: ' + seen;
    await page.locator('[data-a="tip"]').click();
    if (!(await page.evaluate(() => app.ui.innerText)).includes('Make her favourite hot drink')) return 'she can’t see his other ideas';
    await page.evaluate(() => { document.querySelector('.hold').click(); return app.refresh(); });
    if (await page.evaluate(() => app.view !== 'peek' || S.done || S.him || document.querySelector('.hold.done'))) return 'something can be done on it, or it goes away by itself';
    if (!await page.evaluate(() => back()) || await page.evaluate(() => app.who || app.view !== 'her' || app.tab !== 'partner' || S.peek || app.el.classList.contains('look'))) return 'the way back is wrong';
    if (await plans() !== before) return 'her widget and notifications became his';
  }),
  use('her code: send it, mark what is nice, and cancel it', HER, { isAlone: true }, {}, async page => {
    await page.route('**/rest/v1/invites*', route => route.fulfill({ status: 200, headers: { 'access-control-allow-origin': '*', 'access-control-allow-headers': '*', 'access-control-allow-methods': '*' }, contentType: 'application/json', body: JSON.stringify(window_ ? [{ expires_at: window_ }] : []) }));
    let window_ = null;
    const text = () => page.evaluate(() => app.ui.innerText), tap = a => page.locator(`[data-a="${a}"]`).first().click();
    await page.locator('[data-a="tab"][data-v="partner"]').click();
    window_ = soon;
    await tap('code');
    await page.waitForFunction(() => S.invite?.until);
    if (!/ABCDE-FGH23[^]*Works once, until \w+day, \d\d:\d\d/.test(await text())) return 'it doesn’t say until when: ' + await text();
    await tap('share');
    const sent = await page.evaluate(() => nativeCalls.filter(c => c[0] === 'share').pop()[1]);
    if (!/small ideas[^]*never my calendar[^]*need an account[^]*ABCDE-FGH23[^]*until \w+day/.test(sent)) return 'the message doesn’t explain itself: ' + sent;
    if (!/Waiting for him[^]*nice for you/i.test(await text())) return 'nothing says that she is waiting';
    if (await page.locator('[data-a="like"][aria-pressed="true"]').count() !== 2) return 'the marks aren’t hers';
    // Opened again: the code is still there, although the server can't say it.
    await page.reload();
    await page.waitForFunction(() => app.view === 'her' && !app.fetching);
    await page.locator('[data-a="tab"][data-v="partner"]').click();
    if (!(await text()).includes('ABCDE-FGH23')) return 'the code is gone after opening Yules again';
    window_ = null;
    await tap('cancel-code');
    await page.waitForFunction(() => !S.invite && !app.jobs.size);
    if (!(await text()).includes('Let someone in')) return 'a cancelled code stays';
  }),
  use('his idea can be finished without holding', HIM, {}, {}, async page => {
    await page.evaluate(() => document.querySelector('.hold').click());
    if (!await page.locator('.hold.done').count()) return 'a screen reader’s tap doesn’t count';
  }),
  use('his idea: one tap isn’t enough, two are', HIM, {}, {}, async page => {
    await page.locator('.hold').click();
    if (await page.locator('.hold.done').count()) return 'one tap counts';
    await page.locator('.hold').click();
    if (!await page.locator('.hold.done').count()) return 'two taps don’t count';
  }),
]);
await browser.close();
site.close();
console.log(bad ? `${bad} of ${count} screens have mistakes` : `ok    ${count} screens`);
process.exit(bad ? 1 : 0);
