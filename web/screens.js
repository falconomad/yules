'use strict';
// What is on screen, and what every button does.

const S = { her: null, him: null, days: {}, partner: null, seen: null, consent: null, invite: null, joined: null, met: null, hello: null, peek: null, cheeky: true, week: [], done: null, quiet: null, guess: null, lock: false, units: null, theme: 'mood', his: { on: true, at: '09:00' }, outbox: [] };

/* ---- Days ---- */
const iso = d => `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
const day = text => midnight(text + 'T12:00');
const short = d => d.toLocaleDateString('en-GB', { day: 'numeric', month: 'short' });
/** Today's own words from her, if there are any. */
const logged = () => S.days[iso(today())]?.mood ? S.days[iso(today())] : null;
const message = week => week.find(d => d.day === iso(today()))?.text || '';

/* ---- What he can do today ---- */
const TIPS = Object.fromEntries(Object.entries(SYM).filter(([k]) => k !== 'flirty').map(([k, x]) => [k, x[1]]));
/** All of today's ideas. A sign she shares comes first. The page, the widget and the Watch all begin with the same one. */
const ideasOf = h => [...h.sym.filter(k => TIPS[k]).map(k => TIPS[k]), ...(h.ideas?.length ? h.ideas : ['Ask her how her day was. Then listen to the whole answer.'])];

/* ---- Her invitation: {code, until, sent}. The server knows until when it is good, only this phone knows the letters. ---- */
const isOpen = () => !!S.invite && (!S.invite.until || Date.parse(S.invite.until) > Date.now());
const moment = at => { const d = new Date(at); return `${d.toLocaleDateString('en-GB', { weekday: 'long' })}, ${String(d.getHours()).padStart(2, '0')}:${String(d.getMinutes()).padStart(2, '0')}`; };
const goodFor = () => S.invite.until ? `until ${moment(S.invite.until)}` : 'for three days';
const invitation = () => `I use Yules, and I’d like you to join me. It gives you a few small ideas for me each day. You’ll only see what I choose to tell you, never my calendar.\n\nYou don’t need an account. Open Yules, tap “I have a secret code” and type:\n${S.invite.code}\n\nThe code works once, ${goodFor()}.`;

/* ---- What the phone needs to know for its notifications and widgets ----
   `hidden` keeps the words out of notifications, unless the person wants them there. `bare` keeps them out of widgets too, but only if asked. */
const discreet = () => ({ hidden: S.quiet !== false, bare: S.quiet === true });
function plan() {
  if (S.her) {
    const r = reminders(), extra = [], add = (d, text, at = '10:00') => { if (d >= today()) extra.push({ day: iso(d), ...clock(at), text }); };
    if (!expecting()) {
      const d = due(), last = S.her.periods[S.her.periods.length - 1];
      if (r.period.on) {
        if (r.period.days) add(plus(d, -r.period.days), `Your period may start in about ${r.period.days} ${r.period.days === 1 ? 'day' : 'days'}. Pack accordingly.`);
        add(d, 'Your period may start around now. Tell Yules when it does.', '18:00');
        for (const n of [2, 4]) add(plus(d, n), 'Has it started? One tap keeps Yules on track.', '18:00');
      }
      if (r.end.on && !last.e) add(plus(last.s, S.her.P), 'Is your period over? Tell Yules, and it learns your usual length.', '18:00');
      if (r.pms.on) add(plus(d, -7), 'Tender days may be ahead. Stock up on snacks and patience.');
      if (r.fertile.on) add(plus(newest(), S.her.L - 20), 'Your estimated fertile days start around now.');
    }
    // Once, on the evening before the code runs out. Her phone may not know yet that he has joined, so the words fit both.
    if (!S.partner && S.invite?.until && isOpen()) add(plus(midnight(S.invite.until), -1), `Your code for Yules works until ${moment(S.invite.until)}, if he hasn’t joined yet.`, '18:00');
    return { role: 'her', name: S.her.name, ...clock(r.morning.at), morning: r.morning.on, ...discreet(), sign: '', days: S.week.map(d => { const e = S.days[d.day]; return { day: d.day, text: d.text, mood: e?.sym?.includes('flirty') ? 'flirty' : e?.mood || null }; }), extra, daily: r.pill.on ? [{ id: 'pill', ...clock(r.pill.at), text: 'Time for your pill.' }] : [], ...(agreed('health') && { quick: { to: sees('mood') ? S.partner : null, period: !expecting() && diff(today(), newest()) >= 15 } }) };
  }
  if (S.him) return { role: 'him', name: S.him.name, ...clock(S.his.at), morning: S.his.on, ...discreet(), sign: S.him.sign, days: S.week.map(d => ({ day: d.day, text: d.text, ...(d.day === iso(today()) ? { mood: S.him.look, idea: ideasOf(S.him)[0] } : { mood: null }) })), extra: [], daily: [], tips: TIPS };
  return null;
}
let told = null;
/** Only a real change is passed on: alarms, notifications and widgets are made anew each time. */
function publish() {
  const next = plan(), text = JSON.stringify(next);
  if (text === told) return;
  told = text;
  native('plan', next).catch(() => { told = null; });
}

/* ---- Changes wait on the phone until the server has them. So everything can also be written down without a connection. ---- */
const row = e => ({ mood: e.mood, symptoms: e.sym, flow: e.flow, intimacy: e.intimacy, pill: !!e.pill, mucus: e.mucus, weight: e.weight, temperature: e.temperature, note: e.note || null });
/** A newer app may know moods and signs that this one doesn't. */
const unrow = ({ symptoms, ...e }) => ({ ...e, ...(e.mood && !MOODS[e.mood] && { mood: null }), ...(symptoms && { sym: symptoms.filter(k => SYM[k]) }), ...('note' in e && { note: e.note || '' }) });
/** Only the fields that differ. What she didn't touch must not overwrite what another phone wrote. */
const changed = (entry, base) => { const a = row({ ...EMPTY(), ...entry }), b = row({ ...EMPTY(), ...base }); return Object.fromEntries(Object.entries(a).filter(([k, v]) => JSON.stringify(v ?? null) !== JSON.stringify(b[k] ?? null))); };
const uuid = () => { const b = crypto.getRandomValues(new Uint8Array(16)); b[6] = b[6] & 15 | 64; b[8] = b[8] & 63 | 128; return [...b].map((n, i) => ([4, 6, 8, 10].includes(i) ? '-' : '') + n.toString(16).padStart(2, '0')).join(''); };
const waiting = () => S.outbox.filter(c => !c.no), refused = () => S.outbox.filter(c => c.no);
/** The phone's list, without what belongs to another account. */
function keepBox(box) {
  if (!Array.isArray(box)) throw new Trouble('server', 'This phone couldn’t save that. Is its storage full?');
  S.outbox = box.filter(c => c.who === api.session?.id);
  S.marks?.();
}
/** Changes from before each one had its own ID. */
async function renewBox() {
  const old = S.outbox.filter(c => !c.id);
  if (!old.length) return;
  const at = Date.now();
  keepBox(await native('queue', { drop: 'old', add: old.map(({ entry, ...c }, i) => ({ ...c, id: uuid(), at: at + i, ...(entry && { set: row({ ...EMPTY(), ...entry }) }) })) }));
}
function apply(c) {
  learned = null;
  if (c.do === 'log') { const e = { ...EMPTY(), ...S.days[c.day], ...unrow(c.set) }; isEmpty(e) ? delete S.days[c.day] : S.days[c.day] = e; }
  if (c.do === 'period') {
    const s = day(c.start), near = S.her.periods.find(p => Math.abs(diff(p.s, s)) < 15), e = c.end ? day(c.end) : near?.e && near.e >= s && diff(near.e, s) < 15 ? near.e : null;
    S.her.periods = [...S.her.periods.filter(p => Math.abs(diff(p.s, s)) >= 15), { s, e }].sort((a, b) => a.s - b.s);
  }
  if (c.do === 'unperiod') S.her.periods = S.her.periods.filter(p => iso(p.s) !== c.start);
  if (c.do !== 'log' && S.her.learns) {
    Object.assign(S.her, Core.lengths(facts().periods, S.her.L, S.her.P));
  }
}
/** When to try again by itself. The pauses grow, so an ill server isn't kept busy. */
const again = { pause: 20000, at: 0 };
/** Sends what is waiting. */
async function empty() {
  for (;;) {
    const r = await native('sync');
    if (r.state === 'signedout') { api.session = null; throw new Trouble('signedout', 'Please sign in again.'); }
    keepBox(r.box);
    if (S.her) waiting().forEach(apply);       // she may have tapped a face in a notification or widget
    if (r.told) S.told = r.told;
    if (r.told === 'busy') setTimeout(tellHim, 21000);
    if (r.state !== 'ok') {
      again.at = Date.now() + again.pause;
      again.pause = Math.min(again.pause * 2, 600000);
      throw new Trouble('offline', 'Yules can’t reach its server right now. Try again in a moment.');
    }
    again.pause = 20000;
    if (!ready(waiting()).length) return;      // otherwise something was written down meanwhile
  }
}
/** His phone was told something else a moment ago, so this news had to wait. */
async function tellHim() { if (sees('mood') && await api.tell(iso(today())) === 'busy') setTimeout(tellHim, 21000); }
const keepHer = () => save('her', { her: { ...S.her, periods: S.her.periods.map(p => ({ s: iso(p.s), e: p.e && iso(p.e) })), due: S.her.due && iso(S.her.due) }, cheeky: S.cheeky, theme: S.theme, days: S.days, partner: S.partner, seen: S.seen, joined: S.joined, invite: S.invite, consent: S.consent, week: S.week });
const readHer = o => { Object.assign(S, o, { her: { sees: [], likes: [], ...o.her, periods: o.her.periods.map(p => ({ s: day(p.s), e: p.e ? day(p.e) : null })), due: o.her.due ? day(o.her.due) : null } }); };

/* ---- Fetching ---- */
/** Whoever has signed out or left meanwhile gets nothing back from a late answer: not on the page and not on the phone. */
const stillHere = gone => { if (gone !== S.gone) throw new Trouble('gone', 'You’re signed out.'); };
/** The server hands out at most 1,000 days at once. */
async function allDays() {
  const all = [];
  for (let from = ''; ;) {
    const some = await api.hers('day_logs?select=day,mood,symptoms,flow,intimacy,pill,mucus,weight,temperature,note&order=day.desc&limit=1000' + from);
    all.push(...some);
    if (some.length < 1000) return all;
    from = '&day=lt.' + some[some.length - 1].day;
  }
}
/** What is on its way to the server already counts here. */
const FACTS = { likes: 'likes', shares: 'sees', share_pregnancy: 'shares', paused: 'paused', reminders: 'rem', cycle_length: 'L', period_length: 'P', learns: 'learns' };
function took(body) {
  learned = null;
  for (const [k, v] of Object.entries(body)) if (FACTS[k]) S.her[FACTS[k]] = v; else if (k === 'due_date') S.her.due = v ? day(v) : null; else S[k] = v;
}
async function fetchHer() {
  const turn = S.turn = (S.turn || 0) + 1, gone = S.gone;
  await empty();
  const now = iso(today()), invite = S.invite, [p, s, l, x, w, y, z] = await Promise.all([
    api.hers('profiles?select=name,cycle_length,period_length,cheeky,learns,reminders,theme,due_date,share_pregnancy,shares,paused,likes'), api.hers('periods?select=start_date,end_date&order=start_date'),
    allDays(), api.hers('partners?select=name,last_seen,joined_at'),
    api.hers('rpc/my_week', { method: 'POST', body: { p_today: now } }), api.hers('consents?select=what,version,given,at&order=id.desc&limit=100'), api.hers('invites?select=expires_at')]);
  stillHere(gone);
  S.consent = Object.fromEntries([...y].reverse().map(({ what, ...c }) => [what, c]));      // the newest of each counts
  if (!p.length || !s.length) { S.half = p[0]?.name; return false; }
  if (turn !== S.turn && S.her) return true; // a later round has newer answers
  const f = p[0];
  S.her = { name: f.name, L: f.cycle_length, P: f.period_length, learns: f.learns, rem: f.reminders, due: f.due_date ? day(f.due_date) : null, shares: f.share_pregnancy, sees: f.shares, paused: f.paused, likes: f.likes || [], periods: s.map(x => ({ s: day(x.start_date), e: x.end_date ? day(x.end_date) : null })) };
  S.cheeky = f.cheeky;
  S.theme = f.theme;
  learned = null;
  if (S.local) took(S.local);
  S.days = Object.fromEntries(l.map(({ day: d, ...e }) => [d, unrow(e)]).filter(([, e]) => !isEmpty(e)));
  waiting().forEach(apply);                  // written down meanwhile
  S.partner = x[0]?.name || null;
  S.seen = x[0]?.last_seen || null;
  S.joined = x[0]?.joined_at || null;
  if (S.partner) S.invite = null;
  else if (S.invite === invite) {            // no code was made or cancelled while this answer was on its way
    const until = z[0]?.expires_at || null;
    if (!until) S.invite = null;
    else if (!invite?.code || (invite.until ?? until) !== until) S.invite = { code: null, until, sent: true };       // made on another phone
    else if (!invite.until) S.invite = { ...invite, until };
  }
  S.week = w;
  await keepHer();
  publish();
  return true;
}
/** What his page shows, from the server's answer. */
function asHim(v) {
  v = { ...v, symptoms: v.symptoms.filter(k => SYM[k]), mood: MOODS[v.mood] ? v.mood : null };
  // Only what she said herself. An older answer may still hold an estimate, and that is not for him.
  const flirty = v.symptoms.includes('flirty'), mood = v.from_her ? v.mood : null;
  return { name: v.name, mood, look: flirty ? 'flirty' : mood, baby: v.expecting, sym: v.symptoms, ideas: v.ideas || [], week: v.week, sign: [mood, v.from_her, v.symptoms].join() };
}
function takeHim(v, on) {
  S.himDay = on;
  S.him = asHim(v);
  S.week = v.week;
}
/** False: she has removed him. */
async function fetchHim() {
  const gone = S.gone, on = iso(today()), v = await api.his('partner_view', { p_token: S.token, p_today: on });
  stillHere(gone);
  if (!v) return false;
  takeHim(v, on);
  await save('him', { day: on, view: v });
  publish();
  if (v.renew) await renewKey().catch(() => {}); // next time then
  return true;
}
/** His key gets a successor every month, made on his phone. If the answer gets lost, the old one simply goes on. */
async function renewKey() {
  const next = [...crypto.getRandomValues(new Uint8Array(32))].map(n => n.toString(16).padStart(2, '0')).join('');
  const gone = S.gone;
  if (!await api.his('partner_key', { p_token: S.token, p_new: next }) || gone !== S.gone) return;
  await save('token', next);
  if (await load('token') === next) S.token = next; else await save('token', S.token);
}
/** `stays`: her login ran out, but what she wrote down offline must survive until she is back. */
async function forget(stays) {
  // Until the next page is there, the old one still shows, with nothing behind it any more. No button of it may do anything.
  const was = app.ui.classList.contains('busy');
  app.ui.classList.add('busy');
  try { await clear(stays); } finally { if (!was) app.ui.classList.remove('busy'); }
}
async function clear(stays) {
  S.gone = (S.gone || 0) + 1;
  Object.assign(S, { her: null, him: null, days: {}, partner: null, seen: null, consent: null, invite: null, joined: null, hello: null, peek: null, week: [], token: null, done: null, half: null, theme: 'mood', cheeky: true });
  if (!stays) { S.outbox = []; S.met = null; }
  for (const k of ['her', 'him', 'token', 'done', 'asked', 'hello', ...(stays ? [] : ['lock', 'met'])]) await save(k, null);
  if (!stays) await native('queue', { drop: 'all' });
  if (!stays) S.lock = false;
  learned = told = S.local = null;
  await native('plan', null);
}

const isDone = tip => S.done?.day === iso(today()) && S.done.tips.includes(tip);

/* ---- The app ---- */
class App extends Tracker {
  /** Shows what was known last time at once, then asks the server. */
  async start() {
    const his = await load('his');
    [api.session, S.token, S.done, S.quiet, S.lock, S.units, S.asked, S.outbox, S.guess, S.hello, S.met] = await Promise.all(['session', 'token', 'done', 'quiet', 'lock', 'units', 'asked', 'outbox', 'guess', 'hello', 'met'].map(load));
    S.outbox = (S.outbox || []).filter(c => c.who === api.session?.id);
    S.marks = () => this.marks();
    if (api.session) await renewBox();
    if (his) S.his = his;
    if (S.token) {
      const old = await load('him');
      this.be(1);
      if (old && old.day === iso(today())) { takeHim(old.view, old.day); this.go('him'); } else this.go('waiting');
    } else if (api.session) {
      const old = await load('her');
      if (old?.her?.periods) { readHer(old); waiting().forEach(apply); this.go('her'); } else this.go('waiting');
    } else return this.go('welcome');
    await this.refresh();
  }
  /** Her look at his screen: Bo comes for as long as it is open, with a frame around it. */
  go(v) {
    const look = v === 'peek';
    if (look !== (this.view === 'peek')) { this.be(look ? 1 : 0); this.ti = 0; if (!look) S.peek = null; }
    this.el.classList.toggle('look', look);
    super.go(v);
  }
  be(who) { this.who = who; this.fitN = -1; this.look = null; this.wear(HELLO); }

  async refresh() {
    if (this.fetching || (!S.token && !api.session)) return;
    this.fetching = true;
    const gone = S.gone, left = () => gone !== S.gone || this.ui.matches('.busy');       // the page that comes next is already chosen
    try {
      if (S.token) {
        S.done = await load('done');              // he may have marked one on his Watch
        const before = S.him?.sign, was = this.done, shown = this.view === 'him' && this.shownDay === iso(today());
        if (!await fetchHim()) { if (left()) return; await forget(); this.be(0); this.go('welcome'); this.tell('You’re no longer connected', 'Ask her for a new code to come back.'); return; }
        this.done = JSON.stringify(S.done);
        if (!shown || before !== S.him.sign || was !== undefined && was !== this.done && this.view === 'him') {
          if (this.view !== 'settings') this.go('him');
          if (shown && before !== S.him.sign) { this.perform(); }
        }
      } else {
        const before = this.known(), ready = await fetchHer();
        if (this.missing(ready)) { if (['waiting', 'offline', 'her', 'setup'].includes(this.view) && !$('.sheet', this.ui)) this.arrive(ready); return; }
        if (!ready) { if (this.view !== 'setup') this.arrive(ready); return; }
        // Never pull the page away while she is choosing or writing something.
        const calm = !$('.sheet', this.ui) && !/INPUT|TEXTAREA/.test(document.activeElement?.tagName);
        if (this.view === 'waiting' || this.view === 'offline') this.go('her');
        else if (this.view === 'her' && calm && (before !== this.known() || this.shownDay !== iso(today())) && (this.tab !== 'cycle' || this.day == null || this.shownDay !== iso(today()) || this.day === Math.min(S.her.L, dayNow()))) { if (this.tab === 'cycle') this.day = null; const y = $('.body', this.ui)?.scrollTop || 0; this.go('her'); if (y) $('.body', this.ui).scrollTop = y; }
        this.greet();
      }
    } catch (e) {
      if (left()) return;
      // He has no login that could run out: whatever a server says to him, only "removed" sends him away.
      if (e.kind === 'signedout' && !S.token) { await forget(true); this.go('login'); this.fail(e.message); }
      else if (this.view === 'waiting') this.go('offline');
    } finally { this.fetching = false; }
  }

  /** Everything of hers that shows on a page. If it is the same as before, the page is left alone. */
  known() { return JSON.stringify([S.her, S.days, S.partner, S.joined, S.seen && ago(S.seen), S.consent, S.cheeky, S.theme, S.invite, isOpen(), S.outbox.length]); }

  /** He has joined since she last looked: she hears it once. If somebody else got hold of the code, she notices too. */
  greet() {
    if (this.view !== 'her' || !S.partner || !S.joined || S.met?.at === S.joined || diff(today(), midnight(S.joined)) > 14 || $('.sheet', this.ui)) return;
    S.met = { at: S.joined, day: iso(today()) };
    save('met', S.met);
    if (this.tab === 'partner') this.draw();
    this.tell(`${S.partner} is in`, 'He joined with your code. Not him? Remove him under Partner.');
    this.perform();
  }

  /** Something she has to be asked before anything else? `ready`: she has a profile. */
  missing(ready) { return !agreed('health') ? 'consent' : ready && S.partner && !answered('sharing') ? 'choose' : null; }
  /** Where she belongs after signing in, or after an answer. */
  arrive(ready, first) {
    const ask = this.missing(ready);
    if (ask) { this.yes = {}; this.choice = null; return this.go(ask); }
    if (!ready) { this.name ??= S.half; return this.go('setup'); }
    return this.inside(first);
  }

  draw() {
    const v = this.view, legal = '<p class="facts center" style="font-size:.8125rem"><button class="quiet" type="button" data-a="legal" data-v="privacy">Privacy policy</button> · <button class="quiet" type="button" data-a="legal" data-v="terms">Terms</button></p>', gap = '<div class="gap"></div>', back = '<div class="top"><button class="quiet" data-a="back">Back</button></div>', err = '<p class="err" role="alert"></p>';
    if (['her', 'feel', 'diary'].includes(v) ? !S.her : v === 'him' ? !S.him : v === 'peek' ? !S.peek : v === 'settings' && !S.her && !S.him) return;       // gone a moment ago: the next page is on its way
    this.shownDay = iso(today());
    if (v === 'her') return this.her();
    if (v === 'him') {
      if (S.himDay === this.shownDay) return this.him();
      // What she said yesterday says nothing about today.
      this.refresh();
      return this.go('waiting');
    }
    if (v === 'peek') return this.him(S.peek, true);
    if (v === 'feel') return this.feel();
    if (v === 'diary') return this.diary();
    if (v === 'settings') return this.settings();
    this.wear(HELLO);
    if (v === 'waiting') this.html(`${gap}<div class="body center"><p class="quip">One moment…</p></div>`);
    if (v === 'offline') this.html(`${gap}<div class="body center"><h1>No connection</h1><p class="lead">Yules can’t reach its server right now.</p><button class="pill main" data-a="again">Try again</button></div>`);
    if (v === 'welcome') this.html(`<div class="top"><span>Yules</span></div>${gap}<div class="body fade"><h1>One of you feels it.<br>Both of you know.</h1><p class="lead">Meet Pip. She dresses for how you feel.</p><div class="stackb"><button class="pill main" data-a="signup">I track my cycle</button><button class="pill" data-a="join">I have a secret code</button></div>${legal}</div>`);
    if (v === 'signup' || v === 'login') {
      const isNew = v === 'signup';
      this.html(`${back}${gap}<form class="body fade" novalidate><h1>${isNew ? 'Hello, you' : 'Welcome back'}</h1>${isNew ? '<label>Your name<input name="name" maxlength="40" autocomplete="given-name" required></label>' : ''}<label>Email<input name="email" type="email" autocomplete="username" autocapitalize="none" spellcheck="false"></label><label>Password<input name="password" type="password" autocomplete="${isNew ? 'new-password' : 'current-password'}"></label>${err}<button class="pill main" type="submit" data-a="${isNew ? 'account' : 'enter'}">${isNew ? 'Create my account' : 'Sign in'}</button><button class="quiet link" type="button" data-a="${isNew ? 'login' : 'signup'}">${isNew ? 'I already have an account' : 'I’m new here'}</button>${isNew ? '' : '<button class="quiet link" type="button" data-a="forgot">Forgot your password?</button>'}</form>`);
      $('form', this.ui).addEventListener('submit', e => e.preventDefault());
    }
    if (v === 'forgot') this.html(`<div class="top"><button class="quiet" data-a="login">Back</button></div>${gap}<div class="body fade"><h1>It happens</h1><p class="lead">Yules sends you an email with a code. With it you choose a new password.</p><label>Email<input name="email" type="email" autocomplete="username" autocapitalize="none" spellcheck="false" value="${esc(this.email || '')}"></label>${err}<button class="pill main" data-a="send-reset">Send me a code</button></div>`);
    if (v === 'reset') this.html(`<div class="top"><button class="quiet" data-a="forgot">Back</button></div>${gap}<div class="body fade"><h1>Check your email</h1><p class="lead">If ${esc(this.email)} has an account, a code is on its way. It can take a minute.</p><label>Code from the email<input name="code" inputmode="numeric" maxlength="10" autocomplete="one-time-code"></label><label>New password<input name="password" type="password" autocomplete="new-password"></label>${err}<button class="pill main" data-a="reset">Save and sign in</button></div>`);
    if (v === 'consent') {
      const y = this.yes ??= {}, line = (k, t) => this.toggle('yes-to', t, y[k]).replace('data-a="yes-to"', `data-a="yes-to" data-v="${k}"`);
      this.html(`<div class="gap small"></div><div class="body long fade"><h1>Before you start</h1><p class="lead">What you tell Yules about your cycle, moods and body is health data. It is stored in your account so you can see it on your phone, and Yules uses it only to show your diary and make estimates for you. You can take this back at any time by deleting your account.</p><div class="card">${line('age', 'I’m 16 or older')}${line('health', 'Yules may store and use my health data for this')}</div>${err}<button class="pill main" data-a="agree">Continue</button>${legal}<div class="two">${S.her ? '<button class="quiet" data-a="export">Save my data</button>' : ''}<button class="quiet" data-a="out">Sign out</button><button class="quiet" data-a="sure">Delete my account</button></div></div>`);
    }
    if (v === 'choose') {
      const c = this.choice ??= new Set(['mood']), p = S.partner && esc(S.partner);
      this.html(`<div class="gap small"></div><div class="body long fade"><h1>What may ${p || 'he'} see?</h1><p class="lead">${p ? 'He sees nothing until you decide.' : 'You decide before he gets a code.'} You can change this or pause at any time, and he isn’t told what you leave out.</p>${this.choices('choose', k => c.has(k))}</div><div class="foot" style="padding-top:8px">${err}<button class="pill main" data-a="share-this">${p ? `Share this with ${p}` : 'Share this'}</button><button class="quiet link" data-a="share-nothing">${p ? 'Share nothing for now' : 'Not now'}</button></div>`);
    }
    if (v === 'setup') {
      const d = this.first ??= plus(today(), -8);
      this.html(`${gap}<div class="body fade"><h1>When did your last period start?</h1><p class="lead">That’s all Yules needs. It starts with a 28-day cycle and learns yours as you go.</p>${this.name ? '' : '<label>Your name<input name="name" maxlength="40"></label>'}<div class="step">Started<span><button data-a="first" data-v="-1" aria-label="A day earlier">−</button>${diff(today(), d) ? fmt(d) : 'Today'}<button data-a="first" data-v="1" aria-label="A day later">+</button></span></div>${err}<button class="pill main" data-a="plant">That’s it</button><button class="quiet link" data-a="out">Sign out</button></div>`);
    }
    if (v === 'join') {
      this.html(`${back}${gap}<div class="body fade"><h1>Got her code?</h1><p class="lead">She makes it on her phone. It works once.</p><label>Your name<input name="name" maxlength="40" autocomplete="given-name"></label><input class="code" aria-label="Secret code" placeholder="ABCDE-12345" autocomplete="off" autocapitalize="characters" spellcheck="false">${err}<button class="pill main" data-a="open">Let me in</button></div>`);
      $('.code', this.ui).addEventListener('input', e => { const r = e.target.value.toUpperCase().replace(/[^A-Z0-9]/g, '').slice(0, 10); e.target.value = r.length > 5 ? r.slice(0, 5) + '-' + r.slice(5) : r; });
    }
    this.stage();
  }
  tell(title, text) {
    this.banner.innerHTML = `<b>${esc(title)}</b>${esc(text)}`;
    this.banner.classList.add('in');
    clearTimeout(this.bannerTimer);
    this.bannerTimer = setTimeout(() => this.banner.classList.remove('in'), 6000);
  }
  fail(text) { const e = $('.err', this.ui); if (e) { e.textContent = text; this.yv = 7; } else this.tell('Hm', text); }
  her() {
    if (this.tab === 'calendar') return this.calendar();
    if (this.tab === 'insights') return this.insights();
    if (this.tab === 'partner') return this.pair();
    if (expecting()) return this.baby();
    const { L } = S.her;
    this.day = Math.min(L, this.day ?? dayNow());
    this.html(`${this.head(S.her.name)}<div class="gap"></div><div class="body center"><button class="now" data-a="now"></button><div class="word" style="margin:4px 0 4px"></div><p class="quip"></p><p class="facts"></p><p class="common"></p><svg class="curve" role="slider" tabindex="0" aria-label="Day of the cycle" aria-valuemin="1" aria-valuemax="${L}"></svg><button class="pill wrong" style="margin-top:4px" data-a="wrong"></button></div>${this.tabs()}`);
    const c = $('.curve', this.ui), set = e => { const r = c.getBoundingClientRect(); this.pick(1 + Math.round((e.clientX - r.left - 8) / (r.width - 16) * (L - 1))); };
    let on = false;
    c.addEventListener('pointerdown', e => { on = true; c.setPointerCapture(e.pointerId); set(e); });
    c.addEventListener('pointermove', e => on && set(e));
    for (const end of ['pointerup', 'pointercancel']) c.addEventListener(end, () => { on = false; });
    c.addEventListener('keydown', e => { const s = { ArrowRight: 1, ArrowLeft: -1 }[e.key]; if (s) { e.preventDefault(); this.pick(this.day + s); } });
    this.cyc();
    this.stage();
    if (dayNow() >= L - 1 && S.asked !== iso(today())) this.ask();
  }
  pair() {
    this.wear(HELLO);
    const p = S.partner && esc(S.partner), seen = S.seen ? `<p class="facts" style="margin:0 0 12px">His phone last asked for news ${ago(S.seen)}.</p>` : '', sw = `<div class="card">${this.toggle('cheeky', 'Cheeky messages', S.cheeky)}</div>`;
    this.html(`${this.head('Partner')}<div class="gap"></div><div class="body center">${p && !agreed('sharing') ? `<h1>${p} sees nothing yet</h1><p class="lead">He only gets ideas that fit any day, until you choose what to share.</p><button class="pill main" data-a="code">Choose what he sees</button><button class="pill" style="margin:8px 0" data-a="look">See his screen</button>${seen}<button class="pill" data-a="remove">Remove ${p}</button>`
      : p ? `<h1>${S.her.paused ? 'Sharing is paused' : S.met?.at === S.joined && S.met?.day === iso(today()) ? `${p} is in` : `${p} is with you`}</h1><p class="lead">${S.her.paused ? 'He sees nothing of what you write, and he isn’t told that you paused.' : 'He sees what you picked, only for today, and a few small ideas that fit it. If you say nothing, they fit any day.'}</p><button class="pill main" style="margin-bottom:8px" data-a="look">See his screen</button><button class="pill" style="margin-bottom:8px" data-a="sharing">Choose what he sees</button>${sw}${seen}<button class="pill" data-a="remove">Remove ${p}</button>`
      : S.invite ? this.invited()
      : `<h1>Let someone in</h1><p class="lead">Make a secret code and send it to him. He gets a few small ideas each day, and sees only what you choose.</p><button class="pill main" data-a="code">Make a secret code</button>`}</div>${this.tabs()}`);
    this.stage();
  }
  /** Her code: sent or not, waiting, run out, or made on another phone. */
  invited() {
    const { code, sent } = S.invite, off = t => `<button class="quiet" data-a="cancel-code">${t}</button>`, fresh = '<button class="quiet" data-a="code">Make a new one</button>', look = '<button class="pill" data-a="look">See what he’ll see</button>';
    if (!isOpen()) return `<h1>Your code has run out</h1><p class="lead">Nobody has used it. A new one is good for three days.</p><div class="stackb"><button class="pill main" data-a="code">Make a new code</button>${off('Not now')}</div>`;
    if (!code) return `<h1>Waiting for him</h1><p class="lead">Your code works once, ${goodFor()}. Only the phone you made it on can show it.</p><div class="stackb"><button class="pill main" data-a="code">Make a new one</button>${look}${off('Cancel the code')}</div>`;
    const secret = `<div class="secret">${code}</div><p class="facts" style="margin:4px 0 16px">Works once, ${goodFor()}</p>`;
    if (!sent) return `<p class="lead" style="margin:0 0 4px">Only share this with your person</p>${secret}<div class="stackb"><button class="pill main" data-a="share">Send code</button>${look}</div><div class="two">${fresh}${off('Cancel it')}</div>`;
    const n = S.her.likes.length, ask = !logged() && S.her.sees.includes('mood');
    return `<h1>Waiting for him</h1>${secret}<div class="card" style="text-align:left"><h2>While you wait: what’s nice for you?</h2><p class="facts" style="margin:0 0 12px">Bo turns it into small ideas. He never sees this list, and you can skip it.</p><div class="opts">${Object.entries(LIKES).map(([k, t]) => `<button class="chip" data-a="like" data-v="${k}" aria-pressed="${S.her.likes.includes(k)}">${t}</button>`).join('')}</div>${n === 1 ? '<p class="facts" style="margin:12px 0 0">One more gives Bo more to work with.</p>' : ''}</div>${ask ? '<div class="card" style="text-align:left"><h2>And how are you today?</h2><p class="facts" style="margin:0 0 12px">If he joins today, his first message can fit.</p><button class="pill" data-a="say">Say how I feel</button></div>' : ''}<div class="stackb"><button class="pill" data-a="share">Send it again</button>${look}</div><div class="two">${fresh}${off('Cancel it')}</div>`;
  }
  sheet(html, label) {
    const s = document.createElement('div');
    s.className = 'sheet fade';
    s.setAttribute('role', 'dialog');
    s.setAttribute('aria-modal', 'true');
    s.setAttribute('aria-label', label);
    s.innerHTML = html;
    for (const x of this.ui.children) x.inert = !x.matches('.dim');
    this.ui.append(s);
    this.toTitle(s);
    unzoom();
    return s;
  }
  ask() {
    const late = diff(today(), due());
    this.sheet(`<h1>Has it started?</h1><p class="lead">${late > 0 ? `It was due ${late === 1 ? 'yesterday' : late + ' days ago'}. A few days either way is normal.` : late === 0 ? 'Yules expected it today.' : `Yules expects it around ${around()}.`}</p><div class="stackb"><button class="pill main" data-a="yes">Yes, today</button><button class="pill" data-a="other">Yes, another day</button><button class="quiet" data-a="notyet">Not yet</button></div>`, 'Has your period started?');
  }
  feel() {
    const l = logged(), old = S.days[iso(today())], f = this.f ??= { mood: l?.mood || null, sym: (this.f0 = old ? [...old.sym] : []).slice() }, m = MOODS[f.sym.includes('flirty') ? 'flirty' : f.mood] || HELLO, few = ['cramps', 'bloating', 'headache', 'fatigue', 'flirty'];
    this.wear(m);
    this.html(`<div class="top"><button class="quiet" data-a="home">Back</button></div><div class="gap"></div><div class="body center"><p class="facts">How do you feel?</p>${word(m === HELLO ? 'Today' : m.name)}<div class="trio">${PICK.map(k => `<button class="chip" data-a="mood" data-v="${k}" aria-pressed="${k === f.mood}">${MOODS[k].name}</button>`).join('')}</div><div class="chips">${few.map(k => `<button class="chip" data-a="sym" data-v="${k}" aria-pressed="${f.sym.includes(k)}">${SYM[k][0]}</button>`).join('')}<button class="chip" data-a="more-today">More…</button></div><p class="facts sees" style="margin:0 0 8px">${heSees(f)}</p><button class="pill main" data-a="save">${sees('mood') ? 'Save and tell ' + esc(S.partner) : 'Save for today'}</button>${l ? '<button class="quiet" data-a="forecast">Take my mood back</button>' : ''}</div>`);
    this.stage();
  }

  /** His home. `look`: she is looking at it on her phone, so nothing can be done here and nothing of it is kept. */
  him(h = S.him, look = false) {
    const m = MOODS[h.look] || HELLO, n = esc(h.name), sy = h.sym;
    this.wear(m);
    const tips = ideasOf(h);
    this.ti = (this.ti || 0) % tips.length;
    // Every idea counts by itself. A new mood brings new ones.
    const tip = this.mission = tips[this.ti], done = !look && isDone(tip), title = h.mood ? `${h.name} is ${m.name.toLowerCase()}` : h.baby ? `${h.name} is expecting` : h.name;
    const top = look ? `<div class="tops"><div class="top"><button class="quiet" data-a="home">Back</button><span class="mine">${S.partner ? `This is ${esc(S.partner)}’s phone today` : 'This is what his phone will show'}</span></div><div class="top"><span>${esc(title)}</span></div></div>` : this.head(title);
    this.html(`${top}<button class="bubble" data-a="poke" style="margin-top:8px">${esc(message(h.week) || 'A good day for something small.')}</button><div class="gap"></div><div class="body" style="padding-bottom:24px"><div class="mission"><h2><span>A small idea</span><span>${sy.map(x => SYM[x][0]).join(', ')}</span></h2><p>${esc(tip)}</p><button class="hold${done ? ' done' : ''}"${look ? ' disabled' : ''}><span>${done ? 'Done. Lovely.' : 'Hold when it’s done'}</span></button>${tips.length > 1 || done ? `<div class="two">${done ? '<button class="quiet" data-a="undone">Not done yet</button>' : ''}${tips.length > 1 ? '<button class="quiet" data-a="tip">Another one</button>' : ''}</div>` : ''}${look ? '<p class="mine">What he does with it stays with him.</p>' : ''}</div></div>`);
    this.stage();
    if (look) return;
    if (!S.hello) this.welcome(tips[0]);
    const b = $('.hold', this.ui);
    let since = 0, note = 0, tries = 0;
    if (done) { b.addEventListener('click', () => this.cheer()); return; }
    const label = $('span', b), stop = () => { if (since) { if (++tries > 1) { since = 0; return this.finish(); } label.textContent = 'Keep holding, or tap again'; } since = 0; b.style.setProperty('--h', 0); };
    const step = now => {
      if (!since || !b.isConnected) return;
      const q = Math.min(1, (now - since) / 850), x = Math.floor(q * 8);
      b.style.setProperty('--h', q);
      if (x > note) { note = x; buzz('tick'); this.kv += 1.5; }
      if (q >= 1) { since = 0; this.finish(); } else requestAnimationFrame(step);
    };
    const go = () => { if (!since) { since = performance.now(); note = 0; requestAnimationFrame(step); } };
    b.addEventListener('pointerdown', go);
    // A screen reader only sends a tap.
    b.addEventListener('click', e => { if (!e.detail && !tries && b.isConnected) { since = 0; this.finish(); } });
    for (const e of ['pointerup', 'pointerleave', 'pointercancel']) b.addEventListener(e, stop);
    b.addEventListener('contextmenu', e => e.preventDefault());
  }
  /** Once, when he comes in: what this is, and what it isn't. */
  welcome(tip) {
    const dim = document.createElement('button'), her = esc(S.him.name);
    dim.className = 'dim';
    dim.dataset.a = 'hello';
    dim.setAttribute('aria-label', 'Close');
    this.ui.append(dim);
    this.sheet(`<h1>This is Bo</h1><div tabindex="0"><p>He has a few small ideas for you each day. You’ll see what ${her} chooses to tell you and nothing else, and Yules won’t say what she leaves out. There’s no calendar, ever, so nothing you do can be blamed on an app.</p><h2>Here’s the first one</h2><p>${esc(tip)}</p></div><button class="pill main" data-a="hello">Got it</button>`, 'This is Bo').classList.add('text');
  }
  finish() {
    if (!S.him) return;
    S.done = { day: iso(today()), tips: [...(S.done?.day === iso(today()) ? S.done.tips : []), this.mission] };
    this.done = JSON.stringify(S.done);
    save('done', S.done);
    this.him();
    this.cheer();
  }
  /** Confetti and a party trick. Also when he taps a finished mission. */
  cheer() {
    buzz('success');
    this.trick = 0;
    this.perform();
    const w = this.el.clientWidth;
    if (!calm) for (let i = 0; i < 46; i++) this.bit({ k: 'bar', x: w / 2 + (Math.random() - .5) * w * .7, y: this.el.clientHeight * .72, vx: (Math.random() - .5) * 260, vy: -330 - Math.random() * 300, g: 560, life: 2.2, s: 8 + Math.random() * 5, vr: (Math.random() - .5) * 16, c: ['#ff7fa6', '#ffd15c', '#7fd8bd', '#c49bff', '#fff'][i % 5] });
  }
  sure(ask) {
    const him = !!S.him, { title, text, action, yes, no = 'Keep it' } = ask || (him ? { title: `Leave ${esc(S.him.name)}?`, text: 'You’ll need a new code to come back.', action: 'leave', yes: 'Leave' }
      : { title: 'Delete everything?', text: 'Your account, dates and everything you wrote down are deleted for good. This can’t be undone.', action: 'delete', yes: 'Delete my account' }), dim = document.createElement('button');
    dim.className = 'dim';
    dim.dataset.a = 'shut';
    dim.setAttribute('aria-label', 'Close');
    this.ui.append(dim);
    this.sheet(`<h1>${title}</h1><p class="lead">${text}</p><div class="stackb"><button class="pill main" data-a="${action}">${yes}</button><button class="quiet" data-a="shut">${no}</button></div>`, 'Are you sure?');
  }
  /** The privacy policy or the terms, on top of whatever she was doing. */
  legal(which) {
    const [title, parts] = LEGAL[which], dim = document.createElement('button');
    dim.className = 'dim';
    dim.dataset.a = 'shut';
    dim.setAttribute('aria-label', 'Close');
    this.ui.append(dim);
    this.sheet(`<h1>${title}</h1><div tabindex="0"><p>${DRAFT}</p>${parts.map(([h, t]) => `<h2>${h}</h2><p>${t}</p>`).join('')}</div><button class="pill main" data-a="shut">Close</button>`, title).classList.add('text');
  }
  /** Saves a change on the phone, shows it, and sends it. Without a connection it waits on the phone. `base` is what a day looked like when she opened it. */
  async change({ entry, base, ...c }) {
    if (entry) {
      c.set = changed(entry, base || S.days[c.day]);
      if (sees('mood') && entry.mood && c.day === iso(today())) c.tell = true;
    }
    S.told = null;
    if (!c.set || Object.keys(c.set).length) {
      c = { ...c, id: uuid(), who: api.session.id, at: Math.max(Date.now(), ...waiting().map(x => x.at + 1)) };
      keepBox(await native('queue', { add: [c] }));
      apply(c);
      await keepHer();
      publish();
    }
    try { await fetchHer(); return true; } catch (e) {
      // It is safe on this phone. Whatever else went wrong, "try again" would be bad advice.
      if (e.kind === 'signedout') throw e;
      if (!(e instanceof Trouble)) console.error(e);
      return !S.outbox.some(x => x.id === c.id);      // it may have arrived although the rest didn't
    }
  }
  showSees(e) { const line = $('.sees', this.ui); if (line) line.innerHTML = heSees(e); }
  /** Shows on every page of hers when something hasn't arrived yet. */
  marks() { const b = $('.wait', this.ui); if (b) { b.textContent = syncText(); b.hidden = !S.outbox.length; } }
  /** What really happened, in plain words. */
  saved(synced) {
    if (!synced) return ['Saved on this phone', 'Yules sends it as soon as it can.'];
    if (refused().length) return ['Not saved online', 'Look under Settings, Syncing.'];
    const t = S.told, him = S.partner;
    S.told = null;
    return ['Saved', !t || t === 'nothing' ? 'Pip has it.' : t === 'sent' || t === 'busy' ? `${him} is being told right now.` : t === 'known' ? `${him} already knows.` : `${him} sees it when his phone next looks for news.`];
  }
  /** Keeps her answer, with the version of the text she saw. */
  decide(what, given, shares) { return api.hers('rpc/decide', { method: 'POST', body: { p_what: what, p_version: VERSION[what], p_given: given, ...(shares && { p_shares: shares }) } }); }
  /** Changes her settings, one after the other. `make` looks at what is true when its turn comes, so two quick taps don't undo each other. */
  set(make) {
    return this.sets = (this.sets ?? Promise.resolve()).catch(() => {}).then(async () => {
      if (!S.her) return;        // signed out meanwhile
      const body = typeof make === 'function' ? make() : make;
      await api.hers('profiles?name=not.is.null', { method: 'PATCH', body, prefer: 'return=minimal' });
      if (S.her) took(body);
      await fetchHer().catch(e => { if (e.kind === 'signedout') throw e; });      // it is saved, the rest can wait
    });
  }
  /** The same for a button on a settings page. The page is drawn again after the last one. */
  put(b, make) {
    return this.run(b, async () => {
      const mine = this.set(make), show = () => { if (this.sets === mine && (this.view === 'settings' || this.view === 'her' && this.tab === 'partner') && !$('.sheet', this.ui)) this.draw(); };
      try { await mine; } catch (e) { show(); throw e; }       // as it really is
      show();
    });
  }
  /** For numbers and times that change several times in a row: shown at once, and sent when she has stopped. */
  soon(body) {
    if (!S.local || !this.before) this.before = { ...S.her };
    S.local = { ...S.local, ...body };
    took(body);
    clearTimeout(this.soonTimer);
    this.soonTimer = setTimeout(() => this.flush(), 600);
  }
  flush() {
    const body = S.local, before = this.before;
    clearTimeout(this.soonTimer);
    if (!body || !this.before) return;
    this.before = null;
    return this.run(document.createElement('i'), async () => {
      try { await this.set(body); } catch (e) {
        if (S.her && e.kind !== 'signedout' && S.local === body) { S.her = before; learned = null; S.local = null; if (this.view === 'settings') this.draw(); }
        throw e;
      } finally { if (S.local === body) S.local = null; }
    });
  }
  typed(name, value) {
    if (!value || (!S.her && !S.him)) return;
    if (name === 'his') { S.his.at = value; save('his', S.his); return publish(); }
    if (name === 'due') {
      if (!expecting()) { this.dueDraft = value; return; }
      const left = diff(day(value), today());
      if (left > -15 && left < 281) return this.soon({ due_date: value });
      return this.fail('That date doesn’t fit a pregnancy.');
    }
    this.soon({ reminders: { ...S.her.rem, [name]: { ...reminders()[name], at: value } } });
  }

  /** Runs something that needs the server. The button waits, and trouble is told in plain words. */
  async run(b, job) {
    if (b.classList.contains('busy')) return;
    b.classList.add('busy');
    const old = $('.err', this.ui);
    if (old) old.textContent = '';       // that was the try before
    const work = job();
    this.jobs.add(work);
    try { await work; } catch (e) {
      if (!(e instanceof Trouble)) console.error(e);
      if (e.kind === 'signedout' && !S.token) { await forget(true); this.go('login'); }
      this.fail(e instanceof Trouble ? e.message : 'Something went wrong. Please try again.');
    } finally { b.classList.remove('busy'); this.jobs.delete(work); }
  }
  jobs = new Set();
  /** Signing in, joining: the rest of the page waits too. Otherwise she could go back and start something else, and in the end be signed in and connected at once. */
  alone(b, job) { return this.run(b, () => this.run(this.ui, job)); }
  /** Signing out, deleting, leaving: nothing else may happen meanwhile, and what was still on its way is let through first. */
  goodbye(b, job) {
    const others = [...this.jobs];
    clearTimeout(this.soonTimer);
    return this.alone(b, async () => { await Promise.allSettled(others); await job(); });
  }
  /** She has just signed in. */
  enter(first) { return this.reach(async () => this.arrive(await fetchHer(), first)); }
  /** The door is open, only the connection failed on the way in. Then "Try again" goes on from there, and not back to the beginning: a code, for example, works once. */
  async reach(job) {
    try { await job(); } catch (e) {
      if (e.kind === 'signedout' && !S.token) throw e;
      if (!(e instanceof Trouble)) console.error(e);
      this.go('offline');
      native('askNotifications').catch(() => {});
    }
  }
  async inside(first) { this.day = null; this.tab = 'cycle'; this.go('her'); this.greet(); if (first) native('askNotifications'); }
  /** A new code. It is kept on this phone at once: the server can't show it again. */
  async invite() {
    S.invite = { code: await api.hers('rpc/create_invite', { method: 'POST', body: {} }), until: null, sent: false };
    this.kv += 7;
    await keepHer();
  }

  act(a, v, b) {
    const u = this.ui, value = n => $(`input[name=${n}]`, u)?.value.trim() || '', post = 'resolution=merge-duplicates,return=minimal';
    if (u.matches('.busy')) return;        // she is just leaving
    switch (a) {
      case 'signup': case 'login': return this.go(a);
      case 'legal': return this.legal(v);
      case 'forgot': this.email = value('email') || this.email; return this.go('forgot');
      case 'send-reset': {
        const email = value('email');
        if (!/^\S+@\S+\.\S+$/.test(email)) return this.fail('That email address doesn’t look right.');
        return this.alone(b, async () => { this.email = email; await api.forgot(email); this.go('reset'); });
      }
      case 'reset': {
        const code = value('code').replace(/\D/g, ''), password = $('input[name=password]', u).value;
        if (code.length < 6) return this.fail('That code looks too short.');
        if (password.length < 8) return this.fail('Choose a longer password, at least 8 characters.');
        return this.alone(b, async () => { await api.reset(this.email, code, password); await this.enter(true); });
      }
      // What she agrees to
      case 'yes-to': this.yes[v] = !this.yes[v]; return b.setAttribute('aria-checked', this.yes[v]);
      case 'agree':
        if (!this.yes.age) return this.fail('You need to be at least 16 to use Yules.');
        if (!this.yes.health) return this.fail('Yules can’t work without this. If you don’t want it, delete your account.');
        return this.run(b, async () => { await this.decide('health', true); this.arrive(await fetchHer(), !S.her); });
      case 'choose': this.choice.has(v) ? this.choice.delete(v) : this.choice.add(v); return b.setAttribute('aria-checked', this.choice.has(v));
      case 'share-this':
        return this.run(b, async () => {
          if (expecting()) await api.hers('profiles?name=not.is.null', { method: 'PATCH', body: { share_pregnancy: this.choice.has('pregnancy') }, prefer: 'return=minimal' });
          await this.decide('sharing', true, [...this.choice].filter(k => k !== 'pregnancy'));
          if (!S.partner) await this.invite();
          await fetchHer();
          this.tab = 'partner'; this.go('her');
        });
      case 'share-nothing':
        if (!S.partner) { this.tab = 'partner'; return this.go('her'); }
        return this.run(b, async () => { await this.decide('sharing', false); await fetchHer(); this.tab = 'partner'; this.go('her'); });
      case 'sharing': this.page = 'sharing'; return this.go('settings');
      case 'pause': return this.put(b, () => ({ paused: !S.her.paused }));
      case 'like':
        if (b.matches?.('.chip')) b.setAttribute('aria-pressed', b.getAttribute('aria-pressed') !== 'true');
        return this.put(b, () => ({ likes: S.her.likes.includes(v) ? S.her.likes.filter(k => k !== v) : [...S.her.likes, v] }));
      case 'see': return this.put(b, () => v === 'pregnancy' ? { share_pregnancy: !S.her.shares } : { shares: S.her.sees.includes(v) ? S.her.sees.filter(k => k !== v) : [...S.her.sees, v] });
      case 'join': this.be(1); return this.go('join');
      case 'back': this.be(0); return this.go('welcome');
      case 'again': this.go('waiting'); return this.refresh();
      case 'account': {
        const name = value('name'), email = value('email'), password = $('input[name=password]', u).value;
        if (!name) return this.fail('What should Yules call you?');
        if (!/^\S+@\S+\.\S+$/.test(email)) return this.fail('That email address doesn’t look right.');
        if (password.length < 8) return this.fail('Choose a longer password, at least 8 characters.');
        return this.alone(b, async () => {
          this.name = name;
          if (await api.signUp(email, password)) await this.enter();
          else { this.go('login'); $('input[name=email]', u).value = email; $('.err', u).textContent = 'Check your email, open the link, then sign in here.'; }
        });
      }
      case 'enter':
        return this.alone(b, async () => {
          await api.signIn(value('email'), $('input[name=password]', u).value);
          await this.enter(true);
        });
      case 'first': { const n = plus(this.first, +v); if (n <= today() && diff(today(), n) < 60) this.first = n; const typed = value('name'); this.draw(); const i = $('input[name=name]', u); if (i) i.value = typed; return; }
      case 'plant': {
        const name = this.name || value('name');
        if (!name) return this.fail('What should Yules call you?');
        return this.run(b, async () => {
          await api.hers('profiles', { method: 'POST', body: { name }, prefer: post });
          await api.hers('rpc/record_period', { method: 'POST', body: { p_start: iso(this.first) } });
          await fetchHer();
          this.inside(true);
        });
      }
      case 'open': {
        const code = $('.code', u).value, name = value('name');
        if (!name) return this.fail('What should she call you?');
        if (code.length < 11) return this.fail('That code looks too short.');
        return this.alone(b, async () => {
          const token = await api.his('redeem_invite', { p_code: code, p_name: name }), no = 'That code doesn’t open anything. Ask her for a new one.';
          if (!token) return this.fail(no);
          S.token = token;
          await save('token', token);
          await this.reach(async () => {
            if (!await fetchHim()) { await forget(); return this.fail(no); }
            this.kv += 9;
            this.go('him');
            native('askNotifications').catch(() => {});
          });
        });
      }
      case 'tab': this.tab = v; if (v === 'cycle') this.day = null; if (v === 'calendar') this.month = this.picked = null; this.go('her'); if (v === 'partner') this.refresh(); return;
      case 'now': this.day = Math.min(S.her.L, dayNow()); return this.cyc();
      case 'wrong':
        if (this.day !== Math.min(S.her.L, dayNow())) { this.tab = 'calendar'; this.picked = plus(today(), this.day - Math.min(S.her.L, dayNow())); this.month = new Date(this.picked.getFullYear(), this.picked.getMonth(), 1, 12); return this.go('her'); }
        this.f = null; return this.go('feel');
      case 'home': this.day = null; return this.go('her');
      case 'mood': this.f.mood = v; this.f.sym = this.f.sym.filter(x => x !== 'flirty'); return this.draw();
      case 'sym': { const s = this.f.sym, i = s.indexOf(v); i < 0 ? s.push(v) : s.splice(i, 1); b.setAttribute('aria-pressed', i < 0); this.showSees(this.f); if (v === 'flirty') { if (i < 0) this.f.mood = 'happy'; this.draw(); } return; }
      case 'save':
        if (!this.f.mood && !this.f.sym.length && !this.f0.length) return this.tell('Hm', 'Choose how you feel first.');
        return this.run(b, async () => {
          const synced = await this.change({ do: 'log', day: iso(today()), entry: { ...EMPTY(), ...S.days[iso(today())], ...this.f }, base: { ...S.days[iso(today())], sym: this.f0 } });
          this.day = null; this.go('her'); this.kv += 8; buzz('success');
          this.tell(...this.saved(synced));
        });
      case 'forecast':
        return this.run(b, async () => { const e = { ...EMPTY(), ...S.days[iso(today())], mood: null }; e.sym = e.sym.filter(x => x !== 'flirty'); await this.change({ do: 'log', day: iso(today()), entry: e }); this.day = null; this.go('her'); });
      case 'more-today': this.on = today(); this.base = structuredClone(S.days[iso(today())] || {}); this.draft = { ...EMPTY(), ...structuredClone(this.base), ...this.f }; this.from = 'her'; return this.go('diary');
      case 'today-diary': this.on = today(); this.draft = null; this.from = 'her'; return this.go('diary');
      case 'yes':
        return this.run(b, async () => { const ok = await this.change({ do: 'period', start: iso(today()) }); this.day = null; this.go('her'); this.kv += 8; buzz('success'); if (ok) this.tell('Recorded', `Next one around ${around()}.`); });
      case 'other': case 'notyet':
        S.asked = iso(today()); save('asked', S.asked);
        if (a === 'notyet') { $('.sheet', u).remove(); for (const x of u.children) x.inert = false; return; }
        this.tab = 'calendar'; this.month = null; this.picked = plus(today(), -1); this.go('her');
        return this.tell('Which day?', 'Tap the day, then “Period started”.');
      // Calendar
      case 'month': this.month = new Date(this.month.getFullYear(), this.month.getMonth() + +v, 1, 12); buzz('tick'); return this.draw();
      case 'date': { this.picked = day(v); buzz('tick'); if (this.picked.getMonth() !== this.month.getMonth()) { this.month = new Date(this.picked.getFullYear(), this.picked.getMonth(), 1, 12); return this.draw(); } for (const x of u.querySelectorAll('.d')) x.setAttribute('aria-pressed', x === b); return this.pickedDay(); }
      case 'jump': this.tab = 'calendar'; this.picked = day(v); this.month = new Date(this.picked.getFullYear(), this.picked.getMonth(), 1, 12); return this.go('her');
      case 'open-day': this.on = this.picked; this.draft = null; this.from = 'her'; return this.go('diary');
      case 'start-here': case 'end-here': case 'unperiod':
        return this.run(b, async () => {
          const d = iso(this.picked), p = [...S.her.periods].reverse().find(p => p.s <= this.picked);
          await this.change(a === 'start-here' ? { do: 'period', start: d } : a === 'end-here' ? { do: 'period', start: iso(p.s), end: d } : { do: 'unperiod', start: d });
          buzz('success'); this.kv += 6; this.draw();
        });
      // Diary
      case 'set': { const f = b.dataset.f; this.draft[f] = this.draft[f] === v ? null : v; if (f === 'mood') { this.draft.sym = this.draft.sym.filter(x => x !== 'flirty'); return this.draw(); } for (const x of b.parentNode.children) x.setAttribute('aria-pressed', x === b && this.draft[f] === v); return; }
      case 'body': { const s = this.draft.sym, i = s.indexOf(v); i < 0 ? s.push(v) : s.splice(i, 1); if (v === 'flirty') { if (i < 0) this.draft.mood = 'happy'; return this.draw(); } this.showSees(this.draft); return b.setAttribute('aria-pressed', i < 0); }
      case 'pill': this.draft.pill = !this.draft.pill; return b.setAttribute('aria-checked', this.draft.pill);
      case 'close-day': this.draft = null; return this.go(this.from);
      case 'save-day': {
        const { typed_weight: w, typed_temperature: t, ...e } = this.draft, bad = (x, lo, hi) => x != null && (x < lo || x > hi);
        if (w !== undefined) e.weight = w.trim() ? stored('weight', w) ?? -1 : null;
        if (t !== undefined) e.temperature = t.trim() ? stored('temperature', t) ?? -1 : null;
        if (bad(e.weight, 20, 400)) return this.tell('Hm', 'That weight doesn’t look right.');
        if (bad(e.temperature, 33, 43)) return this.tell('Hm', 'That temperature doesn’t look right.');
        return this.run(b, async () => { const ok = await this.change({ do: 'log', day: iso(this.on), entry: e, base: this.base }); this.draft = null; this.day = null; this.go(this.from); this.kv += 8; buzz('success'); this.tell(...this.saved(ok)); });
      }
      // Settings
      case 'settings': this.page = null; return this.go('settings');
      case 'done': return this.go(S.him ? 'him' : 'her');
      case 'page': this.page = v || null; return this.draw();
      case 'sure': return this.sure();
      case 'theme': return this.put(b, { theme: v });
      case 'guess': S.guess = S.guess === false; save('guess', S.guess); return this.draw();
      case 'units': S.units = imperial() ? null : 'imperial'; save('units', S.units); return this.draw();
      case 'remind': return this.put(b, () => { const r = reminders()[v]; if (!r.on) native('askNotifications').catch(() => {}); return { reminders: { ...S.her.rem, [v]: { ...r, on: !r.on } } }; });
      case 'ahead': { const r = reminders().period; this.soon({ reminders: { ...S.her.rem, period: { ...r, days: Math.max(0, Math.min(7, r.days + +v)) } } }); return this.draw(); }
      case 'learns': return this.run(b, async () => { await api.hers('profiles?name=not.is.null', { method: 'PATCH', body: { learns: !S.her.learns }, prefer: 'return=minimal' }); if (S.her && !S.her.learns) await api.hers('rpc/record_period', { method: 'POST', body: { p_start: iso(newest()) } }); await fetchHer(); this.draw(); });
      case 'length': { const f = b.dataset.f, n = S.her[f] + +v; if (f === 'L' ? n < 20 || n > 90 : n < 1 || n > 14) return; this.soon({ learns: false, [f === 'L' ? 'cycle_length' : 'period_length']: n }); return this.draw(); }
      case 'start-baby': {
        const d = day($('input[name=due]', u).value || 'x'), left = diff(d, today());
        if (!(left > -15 && left < 281)) return this.fail('That date doesn’t fit a pregnancy.');
        return this.run(b, async () => { await this.set({ due_date: iso(d), share_pregnancy: false }); this.dueDraft = null; this.tab = 'cycle'; this.go('her'); this.kv += 8; });
      }
      case 'end-baby': return this.run(b, async () => { await this.set({ due_date: null, share_pregnancy: false }); S.asked = iso(today()); save('asked', S.asked); this.page = null; this.tab = 'cycle'; this.day = null; this.go('her'); });
      case 'share-baby': return this.put(b, () => ({ share_pregnancy: !S.her.shares }));
      case 'his-morning': S.his.on = !S.his.on; save('his', S.his); publish(); return this.draw();
      case 'lock':
        return this.run(b, async () => {
          if (!S.lock && !await native('canLock')) return this.tell('No screen lock', 'Set up a PIN, fingerprint or face on this phone first.');
          S.lock = !S.lock; await save('lock', S.lock); native('lock', S.lock); this.draw();
        });
      case 'export': return this.run(b, async () => { await fetchHer().catch(() => {}); if (S.her) await native('export', { name: `Yules-${iso(today())}.csv`, text: this.table() }); });
      case 'cheeky':
        return this.run(b, async () => { await api.hers('profiles?name=not.is.null', { method: 'PATCH', body: { cheeky: !S.cheeky }, prefer: 'return=minimal' }); await fetchHer(); b.setAttribute('aria-checked', S.cheeky); });
      case 'code':
        if (!agreed('sharing')) { this.choice = null; return this.go('choose'); }
        return this.run(b, async () => {
          await this.invite();
          await fetchHer().catch(e => { if (e.kind === 'signedout') throw e; });       // only the hour is missing then
          if (this.view === 'her') this.draw();
        });
      case 'share':
        if (!S.invite?.code) return;
        native('share', invitation()).catch(() => {});
        if (!S.invite.sent) { S.invite.sent = true; keepHer(); this.draw(); }
        return;
      case 'cancel-code':
        return this.run(b, async () => { await api.hers('invites?expires_at=not.is.null', { method: 'DELETE' }); S.invite = null; if (this.view === 'her') this.draw(); fetchHer().catch(() => {}); });
      case 'say': this.f = null; return this.go('feel');
      case 'look':
        return this.run(b, async () => {
          const v = await api.hers('rpc/his_screen', { method: 'POST', body: { p_today: iso(today()) } });
          if (!v) throw new Trouble('offline', 'No connection. Try again in a moment.');
          if (this.view !== 'her' || !S.her) return;       // she has gone on meanwhile
          S.peek = asHim(v);
          this.go('peek');
        });
      case 'hello': S.hello = true; save('hello', true); this.draw(); return this.perform();
      case 'remove':
        return this.run(b, async () => { await api.hers('partners?name=not.is.null', { method: 'DELETE' }); S.partner = S.joined = S.invite = null; S.consent = { ...S.consent, sharing: null }; this.draw(); fetchHer().catch(() => {}); });
      case 'poke': return this.perform();
      case 'undone': S.done = { day: iso(today()), tips: (S.done?.tips || []).filter(t => t !== this.mission) }; this.done = JSON.stringify(S.done); save('done', S.done); return this.him();
      case 'tip': this.ti++; return this.draw();
      case 'shut': for (const x of u.querySelectorAll('.dim,.sheet')) x.remove(); for (const x of u.children) x.inert = false; return this.view === 'settings' ? this.draw() : undefined;
      case 'quiet': S.quiet = S.quiet === false; save('quiet', S.quiet); b.setAttribute('aria-checked', S.quiet); return void publish();
      case 'leave':
        return this.goodbye(b, async () => { await api.his('partner_leave', { p_token: S.token }); await forget(); this.be(0); this.go('welcome'); });
      case 'delete':
        return this.goodbye(b, async () => { await api.hers('rpc/delete_account', { method: 'POST', body: {} }); await api.keep(null); await forget(); this.name = this.first = null; this.go('welcome'); });
      case 'out': case 'out-anyway':
        return this.goodbye(b, async () => {
          if (S.local) await this.set(S.local).catch(() => {});
          if (S.outbox.length) await empty().catch(() => {});
          if (S.outbox.length && a === 'out') return this.sure({ title: 'Sign out now?', text: `${entries(S.outbox.length)} on this phone ${S.outbox.length === 1 ? 'hasn’t' : 'haven’t'} reached your account yet. Signing out deletes ${S.outbox.length === 1 ? 'it' : 'them'}.`, action: 'out-anyway', yes: 'Sign out and delete', no: 'Stay' });
          await api.signOut(); await forget(); this.name = this.first = null; this.go('welcome');
        });
      case 'syncing': this.page = 'sync'; return this.go('settings');
      case 'send-now': return this.run(b, async () => { try { await fetchHer(); } finally { this.draw(); } });
      case 'retry': return this.run(b, async () => { keepBox(await native('queue', { again: [v] })); try { await fetchHer(); } finally { this.draw(); } });
      case 'discard': return this.run(b, async () => { keepBox(await native('queue', { drop: [v] })); this.draw(); await fetchHer().catch(e => { if (e.kind !== 'offline') throw e; }); this.draw(); });
    }
  }
}

/* ---- Go ---- */
const app = new App(0);
/** She is writing: the field stays in view, and the button that comes after it too, if there is room for both above the keyboard. */
const reveal = () => {
  const field = document.activeElement, next = $('.body .pill.main', app.ui);
  if (!field?.matches('input,textarea,select')) return;
  next?.scrollIntoView({ block: 'nearest' });
  field.scrollIntoView({ block: next ? 'nearest' : 'center' });
};
const fit = () => {
  // The keyboard makes the page shorter instead of covering the fields.
  const v = window.visualViewport;
  if (!v || v.scale > 1.01) return;       // two fingers: a closer look, not a smaller page
  $('#desk').style.height = v.height + 'px';
  scrollTo(0, 0);
};
(window.visualViewport || window).addEventListener('resize', fit);
/** The page has another size: turned, or shorter because of the keyboard. An iPhone says so before it has finished turning, so what counts is the page itself. */
new ResizeObserver(() => {
  if (!app.view) return;
  const typing = /INPUT|TEXTAREA|SELECT/.test(document.activeElement?.tagName);
  if (!typing && app.view === 'her' && app.tab === 'cycle' && !expecting() && S.her && $('.curve', app.ui)) app.cyc();
  app.stage();
  if (typing) reveal();
}).observe(app.el);
// From one field to the next the keyboard stays, so nothing changes its size.
app.ui.addEventListener('focusin', e => { if ($('.body .pill.main', app.ui) && e.target.matches('input')) reveal(); });
document.fonts?.ready.then(() => app.view && app.stage());
native('insets').then(i => i && inset(i.top, i.bottom, i.left, i.right)).catch(() => {});
/** Android tells how much of the screen its bars and the camera cover. On its side, that can be on the left or right too. */
function inset(top, bottom, left = 0, right = 0) { for (const [k, v] of Object.entries({ top, bottom, left, right })) document.documentElement.style.setProperty('--' + k, v + 'px'); if (app.view) app.stage(); }

/* Nobody is looking: the app is covered, or nothing was touched for a minute. Then nothing is drawn at all, and the battery rests. */
let last = 0, saved = 0, isDrawing = false, seen = 0;
/** Android's back: closes what is open, or goes one page back. False: there is nothing to go back to. */
window.back = () => {
  const b = $('.sheet [data-a=shut],.sheet [data-a=notyet],.sheet [data-a=hello]', app.ui) || $('.top .quiet:first-child:not(.wait):not([data-a=settings])', app.ui);
  b?.click();
  return !!b;
};
const isIdle = now => document.hidden || now - seen > (calm ? 3000 : 60000);
function wake() {
  seen = performance.now();
  app.el.classList.remove('rests');
  if (!isDrawing && !document.hidden) { isDrawing = true; requestAnimationFrame(loop); }
}
for (const e of ['pointerdown', 'pointermove', 'keydown', 'scroll', 'resize', 'focus']) window.addEventListener(e, wake, { capture: true, passive: true });
document.addEventListener('keydown', e => { if (e.key === 'Escape') $('.dim', app.ui)?.click(); });
function loop(ms) {
  if (isIdle(performance.now())) { isDrawing = false; app.el.classList.add('rests'); return; }
  const t = ms / 1000, real = Math.min(.2, t - last || .016);
  last = t;
  saved += real;
  // More than about 60 a second only costs battery.
  if (!window.still && saved > (app.restful ? .03 : .0105)) { app.frame(t, Math.min(.05, saved), real); saved = 0; }
  requestAnimationFrame(loop);
}
wake();

/** The phone's own settings: how large letters are, and whether it is evening. `night` is null where the page can see that by itself. */
function suit({ letters = 1, night = null } = {}) {
  const html = document.documentElement, z = Math.max(.85, Math.min(2, letters));
  EVENING.told = night;
  EVENING.matches = night ?? DUSK.matches;
  html.style.setProperty('--z', z);
  html.classList.toggle('big', z > 1.25);
  html.classList.toggle('night', EVENING.matches);
  app.wear(app.look);
  if (app.view === 'her' && app.tab === 'cycle' && S.her && !expecting() && $('.curve', app.ui)) app.cyc();
  if (app.view) app.stage();
  wake();
}
let phone = { letters: window.textSize || 1 };
window.looks = x => suit(phone = { ...phone, ...x });
DUSK.addEventListener('change', () => suit(phone));
suit(phone);
native('looks').then(x => x && window.looks(x)).catch(() => {});
/** Called when the app comes back to the front, and every 20 seconds while he is looking, she is waiting for him, or something is waiting to be sent. */
const awake = () => { if (document.hidden) return; wake(); told = null; newDay(); app.refresh(); };
/** Midnight has passed since the page was drawn. */
function newDay() {
  if (!app.shownDay || app.shownDay === iso(today())) return;
  app.day = null;
  if (app.view === 'feel') { app.f = null; app.go('her'); }       // yesterday's answer isn't today's
  else if (app.view === 'peek') app.go('her');       // that was yesterday's
  else if (['her', 'him', 'settings'].includes(app.view) && !$('.sheet', app.ui) && !/INPUT|TEXTAREA/.test(document.activeElement?.tagName)) app.draw();
}
document.addEventListener('visibilitychange', () => { document.hidden ? app.flush() : awake(); });
window.addEventListener('online', awake);
// Looking for news by itself doesn't count as a touch: Pip may fall asleep meanwhile.
setInterval(() => { if (document.hidden) return; newDay(); if (S.token || (isOpen() && !S.partner) || (waiting().length && Date.now() >= again.at)) app.refresh(); }, 20000);
app.go('waiting');
// Whoever has a login or a key is never sent back to the beginning.
app.start().catch(e => { console.error(e); app.go(api.session || S.token ? 'offline' : 'welcome'); });
