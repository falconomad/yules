'use strict';
// The calendar, the diary of a day, the insights, pregnancy and the settings.

/* ---- Working out the cycle ---- */
const starts = () => S.her.periods.map(p => p.s), newest = () => S.her.periods[S.her.periods.length - 1].s, dayNow = () => diff(today(), newest()) + 1;
const expecting = () => !!S.her?.due;
// The rules themselves are in core.js, which counts in whole days.
const START = midnight(new Date(1970, 0, 1)), num = d => diff(d, START), asDay = n => plus(START, n);
const facts = () => ({ periods: S.her.periods.map(p => ({ s: num(p.s), e: p.e ? num(p.e) : null })), L: S.her.L, P: S.her.P, now: num(today()), expecting: expecting() });
/** What her own entries say about a day of the running cycle: {mood, hits, of}, or null. It is worked out once for every page. */
let learned = null;
const lessons = () => learned?.day === iso(today()) ? learned : learned = { day: iso(today()), ...Core.moods(Object.entries(S.days).map(([k, e]) => ({ day: num(day(k)), mood: e.sym?.includes('flirty') ? null : e.mood })), facts()) };
const guess = d => S.guess === false || expecting() ? null : lessons().mood(num(d));
const because = g => `You felt ${MOODS[g.mood].name.toLowerCase()} on ${g.hits} of ${g.of} similar days.`;
const due = () => plus(newest(), S.her.L);
const range = (a, b) => (a.getMonth() === b.getMonth() ? a.getDate() : short(a)) + '–' + short(b);
const leeway = () => Core.leeway(facts().periods);
const around = () => range(plus(due(), -leeway()), plus(due(), leeway()));

const kindOf = date => Core.kind(num(date), facts());
const common = k => k.kind === 'period' || k.kind === 'soon' ? (k.n <= 2 ? ['cramps', 'backache', 'fatigue'] : ['fatigue', 'headache']) : k.kind === 'pms' || k.late ? ['bloating', 'breasts', 'cravings'] : [];
const KIND = { period: 'Period', soon: 'Period expected', ovulation: 'Estimated ovulation', fertile: 'Estimated fertile day', pms: 'PMS is common now', plain: '' };

/* ---- Pregnancy: counted from the due date, 280 days ---- */
const SIZE = { 4: 'a poppy seed', 5: 'a sesame seed', 6: 'a lentil', 7: 'a blueberry', 8: 'a raspberry', 9: 'a cherry', 10: 'a strawberry', 11: 'a fig', 12: 'a lime', 13: 'a pea pod', 14: 'a lemon', 15: 'an apple', 16: 'an avocado', 17: 'a pear', 18: 'a sweet pepper', 19: 'a mango', 20: 'a banana', 21: 'a carrot', 22: 'a papaya', 23: 'a grapefruit', 24: 'a corn cob', 25: 'a cauliflower', 26: 'a lettuce', 27: 'a cabbage', 28: 'an aubergine', 29: 'a butternut squash', 30: 'a big cabbage', 31: 'a coconut', 32: 'a small pumpkin', 33: 'a pineapple', 34: 'a cantaloupe', 35: 'a honeydew melon', 36: 'a romaine lettuce', 37: 'a bunch of chard', 38: 'a leek', 39: 'a small watermelon', 40: 'a pumpkin' };
const pregnancy = () => { const left = diff(S.her.due, today()), days = 280 - left, week = Math.max(0, Math.floor(days / 7)); return { left, week, day: ((days % 7) + 7) % 7, third: week < 14 ? 'First trimester' : week < 28 ? 'Second trimester' : 'Third trimester' }; };
const CARE = ['Write your questions down as they come. Appointments go fast.', 'Bleeding, strong pain or a bad feeling: call your doctor or midwife straight away.', 'Small meals and something dry by the bed help many people with nausea.', 'Ask your doctor or pharmacist before taking any medicine, even a harmless-looking one.', 'Rest counts as doing something.', 'From around week 28, get to know your baby’s usual movements. If they slow down, call at once.'];

/* ---- Reminders ---- */
const REMIND = { morning: { on: true, at: '09:00' }, period: { on: true, days: 2 }, end: { on: true }, fertile: { on: true }, pms: { on: true }, pill: { on: false, at: '21:00' } };
const reminders = () => Object.fromEntries(Object.entries(REMIND).map(([k, v]) => [k, { ...v, ...S.her?.rem?.[k] }]));
const clock = at => { const [hour, minute] = at.split(':').map(Number); return { hour, minute }; };

/* ---- Units ---- */
const imperial = () => S.units === 'imperial';
const shown = (what, v) => v == null ? '' : +(what === 'weight' ? imperial() ? v * 2.20462 : v : imperial() ? v * 9 / 5 + 32 : v).toFixed(what === 'weight' ? 1 : 2);
const stored = (what, text) => { const v = parseFloat(String(text).replace(',', '.')); return Number.isFinite(v) ? +(what === 'weight' ? imperial() ? v / 2.20462 : v : imperial() ? (v - 32) * 5 / 9 : v).toFixed(2) : null; };
const unit = what => what === 'weight' ? imperial() ? 'lb' : 'kg' : imperial() ? '°F' : '°C';

const FLOW = { spotting: 'Spotting', light: 'Light', medium: 'Medium', heavy: 'Heavy' }, LOVE = { protected: 'Protected', unprotected: 'Unprotected' }, MUCUS = { dry: 'Dry', sticky: 'Sticky', creamy: 'Creamy', eggwhite: 'Like egg white' };
const EMPTY = () => ({ mood: null, sym: [], flow: null, intimacy: null, pill: false, mucus: null, weight: null, temperature: null, note: '' });
const isEmpty = e => !e || (!e.mood && !e.sym.length && !e.flow && !e.intimacy && !e.pill && !e.mucus && e.weight == null && e.temperature == null && !e.note);

/* ---- Syncing, in words ---- */
const entries = n => n === 1 ? '1 entry' : n + ' entries';
const syncText = () => refused().length ? `${refused().length} not saved` : waiting().length ? `${waiting().length} waiting` : 'All saved';
const FIELD = { mood: 'mood', symptoms: 'body', flow: 'flow', intimacy: 'intimacy', pill: 'pill', mucus: 'discharge', weight: 'weight', temperature: 'temperature', note: 'note' };
const inWords = c => c.do === 'log' ? `${fmt(day(c.day))}: ${Object.keys(c.set).map(k => FIELD[k]).join(', ')}` : `${c.do === 'unperiod' ? 'Period removed' : c.end ? 'Period ended' : 'Period started'}: ${fmt(day(c.end || c.start))}`;

/* ---- What she agreed to, and what he may see. The database decides; this only says the same in words. ---- */
/** Has she answered the text as it is now? */
const answered = what => S.consent?.[what]?.version === VERSION[what];
const agreed = what => answered(what) && S.consent[what].given;
/** `k`: "mood", or something under Body. */
const sees = k => !!S.partner && agreed('sharing') && !S.her.paused && (S.her.sees || []).includes(k);
function heSees(e) {
  if (!S.partner || (!e.mood && !e.sym.length)) return '';
  const p = esc(S.partner), all = [e.mood && sees('mood') && MOODS[e.mood].name, ...e.sym.filter(sees).map(k => SYM[k][0])].filter(Boolean);
  return !agreed('sharing') ? `${p} sees nothing until you choose what to share.` : S.her.paused ? `Sharing is paused. ${p} sees nothing of this.` : all.length ? `${p} sees: ${all.join(', ')}.` : `${p} sees nothing of this.`;
}
const ago = at => { const n = diff(today(), midnight(at)); return n <= 0 ? 'today' : n === 1 ? 'yesterday' : n + ' days ago'; };

/** What she may mark. The same words as in the database: his ideas are chosen from it. */
const LIKES = { tea: 'Hot drinks', quiet: 'Quiet time', walk: 'Walks', space: 'Time for myself', food: 'Good food and snacks', hugs: 'Hugs', help: 'Help at home', words: 'Kind words', film: 'Films and series', gifts: 'Small surprises' };

/** A new page starts at its normal size. Whatever two fingers enlarged belongs to the page before, and part of the new one would be off the screen. */
function unzoom() {
  const m = $('meta[name=viewport]'), usual = m.dataset.usual ??= m.content;
  if (!(window.visualViewport?.scale > 1.01)) return;
  m.content = usual + ',maximum-scale=1';
  setTimeout(() => { m.content = usual; }, 300);
}

class Tracker extends Phone {
  /** Draws a page. Whoever moves by keyboard or screen reader stays where they were, or starts at the title of a new page. */
  html(x) {
    const was = this.ui.contains(document.activeElement) ? { ...document.activeElement.dataset } : {}, page = [this.view, this.tab, this.page].join(), y = page === this.shownPage && $('.body', this.ui)?.scrollTop || 0;
    this.ui.innerHTML = x;
    // The same page once more: it stays where it was, and doesn't come floating in again.
    if (page === this.shownPage) { const body = $('.body', this.ui); body?.classList.remove('fade'); if (y) body.scrollTop = y; }
    const same = was.a && [...this.ui.querySelectorAll('[data-a]')].find(b => b.dataset.a === was.a && b.dataset.v === was.v && b.dataset.f === was.f);
    if (page === this.shownPage || !this.shownPage) same?.focus({ preventScroll: true });
    else { this.toTitle(); unzoom(); }
    this.shownPage = page;
    wake();
  }
  toTitle(box = this.ui) {
    const title = $('h1,.top span:not(:empty),.word', box);
    if (title) { title.tabIndex = -1; title.focus({ preventScroll: true }); }
  }
  head(title, back) { return `<div class="top">${back ? `<button class="quiet" data-a="${back}">Back</button>` : ''}<span>${esc(title)}</span>${back ? '<span style="width:44px"></span>' : `${S.her ? `<button class="quiet wait" data-a="syncing"${S.outbox.length ? '' : ' hidden'}>${syncText()}</button>` : ''}<button class="quiet" data-a="settings">Settings</button>`}</div>`; }
  tabs() { return `<nav class="tabs">${[['cycle', 'Today'], ['calendar', 'Calendar'], ['insights', 'Insights'], ['partner', 'Partner']].map(([k, n]) => `<button data-a="tab" data-v="${k}" aria-pressed="${k === this.tab}">${n}</button>`).join('')}</nav>`; }
  chips(field, all, value) { return `<div class="opts">${Object.entries(all).map(([k, n]) => `<button class="chip" data-a="set" data-f="${field}" data-v="${k}" aria-pressed="${value === k}">${n}</button>`).join('')}</div>`; }
  toggle(action, name, on, note = '') { return `<button class="row" role="switch" aria-checked="${!!on}" data-a="${action}">${name}${note}<i class="sw"></i></button>`; }

  /** One switch for everything he could see. */
  choices(action, on) {
    const line = (k, t) => this.toggle(action, t, on(k)).replace(`data-a="${action}"`, `data-a="${action}" data-v="${k}"`);
    return `<div class="card">${line('mood', 'My mood today')}</div><div class="card"><h2>Body, today</h2>${Object.entries(SYM).map(([k, x]) => line(k, x[0])).join('')}</div>${expecting() ? `<div class="card">${line('pregnancy', 'My pregnancy')}</div>` : ''}<p class="facts" style="margin:0 4px 12px">He never sees your dates, estimates, flow, intimacy, discharge, pill, weight, temperature or notes. What you share can still hint at your cycle, for example cramps every month.</p>`;
  }

  /* ---- Calendar ---- */
  calendar() {
    this.wear(HELLO);
    const now = today(), m = this.month ??= new Date(now.getFullYear(), now.getMonth(), 1, 12), first = plus(m, -((m.getDay() + 6) % 7)), last = new Date(m.getFullYear(), m.getMonth() + 1, 0, 12);
    const rows = Math.ceil((diff(last, first) + 1) / 7), pick = this.picked ??= now;
    const cells = Array.from({ length: rows * 7 }, (_, i) => {
      const d = plus(first, i), k = kindOf(d), key = iso(d), log = !isEmpty(S.days[key]);
      return `<button class="d ${k.kind}${d.getMonth() !== m.getMonth() ? ' out' : ''}${diff(d, now) ? '' : ' today'}${log ? ' has' : ''}" data-a="date" data-v="${key}" aria-pressed="${!diff(d, pick)}" aria-label="${fmt(d)}${KIND[k.kind] ? ', ' + KIND[k.kind] : ''}${log ? ', has entries' : ''}"><span>${d.getDate()}</span></button>`;
    }).join('');
    this.html(`${this.head('Calendar')}<div class="gap small"></div><div class="body long"><div class="card"><div class="month"><button data-a="month" data-v="-1" aria-label="Month before">‹</button>${m.toLocaleDateString('en-GB', { month: 'long', year: 'numeric' })}<button data-a="month" data-v="1" aria-label="Next month">›</button></div><div class="cal">${['Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su'].map(x => `<b>${x}</b>`).join('')}${cells}</div><div class="legend"><span><i style="background:var(--acc)"></i>Period</span>${expecting() ? '' : '<span><i style="border:2px dashed var(--acc)"></i>Expected</span><span><i class="fertile"></i>Fertile</span><span><i class="ovulation"></i>Ovulation</span>'}</div></div><div class="card" id="picked"></div><p class="facts center" style="font-size:.8125rem;padding-bottom:8px">Everything ahead is an estimate. Please don’t use it as contraception.</p></div>${this.tabs()}`);
    this.pickedDay();
    this.stage();
  }
  pickedDay() {
    const d = this.picked, k = kindOf(d), e = S.days[iso(d)], box = $('#picked', this.ui), ahead = d > today(), period = S.her.periods.find(p => d >= p.s && diff(d, p.s) < 15 && (!p.e || d <= p.e || diff(d, p.s) < 15) && (k.kind === 'period' || !p.e));
    const maybe = guess(d);
    const usual = common(k), parts = e ? [e.mood && MOODS[e.mood].name, ...e.sym.map(x => SYM[x][0]), e.flow && FLOW[e.flow] + ' flow', e.intimacy && 'Intimacy', e.pill && 'Pill taken', e.weight != null && shown('weight', e.weight) + ' ' + unit('weight'), e.temperature != null && shown('temperature', e.temperature) + ' ' + unit('temperature'), e.note && 'Note'].filter(Boolean) : [];
    const b = (a, t) => `<button class="chip" data-a="${a}">${t}</button>`;
    box.innerHTML = `<h2>${diff(d, today()) ? fmt(d) : 'Today'}${KIND[k.kind] ? `<small>${KIND[k.kind]}</small>` : ''}</h2>${parts.length ? `<p>${esc(parts.join(' · '))}</p>` : `<p>${maybe ? `Maybe ${MOODS[maybe.mood].name.toLowerCase()}. ${because(maybe)}` : ahead ? 'Nothing to say about this day yet.' : 'Nothing written down.'}${usual.length ? ` Common: ${usual.map(x => SYM[x][0].toLowerCase()).join(', ')}.` : ''}</p>`}${ahead ? '' : `<div class="opts" style="margin-top:12px">${b('open-day', parts.length ? 'Change entries' : 'Write something down')}${S.her.periods.some(p => !diff(p.s, d)) ? (S.her.periods.length > 1 ? b('unperiod', 'Remove this period') : '') : diff(today(), d) < 799 ? b('start-here', 'Period started') : ''}${period && diff(d, period.s) > 0 && (!period.e || diff(period.e, d)) ? b('end-here', 'Period ended') : ''}</div>`}`;
  }

  /* ---- The diary of one day ---- */
  diary() {
    const d = this.on, e = this.draft ??= { ...EMPTY(), ...structuredClone(this.base = structuredClone(S.days[iso(d)] || {})) }, isToday = !diff(d, today()), y = $('.body', this.ui)?.scrollTop || 0;
    this.wear(e.sym.includes('flirty') ? MOODS.flirty : MOODS[e.mood] || HELLO);
    const field = (what, name) => `<label>${name} (${unit(what)})<input name="${what}" inputmode="decimal" autocomplete="off" value="${esc(e['typed_' + what] ?? String(shown(what, e[what])))}"></label>`;
    this.html(`${this.head(isToday ? 'Today' : fmt(d), 'close-day')}<div class="gap small"></div><div class="body long"><div class="card"><h2>Mood</h2><div class="opts">${PICK.map(k => `<button class="chip" data-a="set" data-f="mood" data-v="${k}" aria-pressed="${e.mood === k}">${MOODS[k].name}</button>`).join('')}</div></div>
<div class="card"><h2>Body</h2><div class="opts">${Object.entries(SYM).filter(([k]) => k !== 'flirty' || isToday).map(([k, x]) => `<button class="chip" data-a="body" data-v="${k}" aria-pressed="${e.sym.includes(k)}">${x[0]}</button>`).join('')}</div></div>
<p class="facts" style="margin:4px 4px 8px">${S.partner && isToday ? `<span class="sees">${heSees(e)}</span> ` : ''}Everything below always stays with you${S.partner ? '' : ', even if you add a partner'}.</p>
<div class="card"><h2>Flow</h2>${this.chips('flow', FLOW, e.flow)}</div><div class="card"><h2>Intimacy</h2>${this.chips('intimacy', LOVE, e.intimacy)}</div><div class="card"><h2>Discharge</h2>${this.chips('mucus', MUCUS, e.mucus)}</div>
<div class="card">${this.toggle('pill', 'Pill taken', e.pill)}</div><div class="card two2">${field('weight', 'Weight')}${field('temperature', 'Temperature')}</div><div class="card"><h2>Note</h2><textarea name="note" maxlength="2000" aria-label="Note" placeholder="Anything you want to remember">${esc(e.note || '')}</textarea></div></div><div class="foot" style="padding-top:8px"><button class="pill main" data-a="save-day">Save</button></div>`);
    const body = $('.body', this.ui);
    body.scrollTop = y;
    body.addEventListener('input', x => { const n = x.target.name; if (n === 'note') e.note = x.target.value; else if (n) e['typed_' + n] = x.target.value; });
    this.stage();
  }

  /* ---- Insights ---- */
  insights() {
    this.wear(HELLO);
    const all = S.her.periods, gaps = all.slice(1).map((p, i) => ({ from: all[i].s, days: diff(p.s, all[i].s), flow: all[i].e ? diff(all[i].e, all[i].s) + 1 : null })).filter(g => g.days >= 20 && g.days <= 90), recent = gaps.slice(-8), since = plus(today(), -90);
    const logs = Object.entries(S.days).map(([k, e]) => ({ d: day(k), ...e })).sort((a, b) => a.d - b.d), late = logs.filter(e => e.d >= since);
    const count = list => Object.entries(list.reduce((n, k) => ({ ...n, [k]: (n[k] || 0) + 1 }), {})).sort((a, b) => b[1] - a[1]).slice(0, 5);
    const bars = (rows, name) => { const top = rows[0]?.[1] || 1; return rows.map(([k, n]) => `<div class="bar"><span>${name(k)}</span><i style="width:${n / top * 100}%"></i><em>${n}</em></div>`).join(''); };
    const moods = count(late.map(e => e.mood).filter(Boolean)), body = count(late.flatMap(e => e.sym).filter(k => k !== 'flirty'));
    const card = (t, small, inner) => `<div class="card"><h2>${t}<small>${small}</small></h2>${inner}</div>`, days = gaps.map(g => g.days);
    this.html(`${this.head('Insights')}<div class="gap small"></div><div class="body long"><div class="card stats"><div><b>${S.her.L}</b><span>days, your cycle</span></div><div><b>${S.her.P}</b><span>days, your period</span></div><div><b>${days.length > 1 ? Math.min(...days) + '–' + Math.max(...days) : '…'}</b><span>shortest to longest</span></div></div>
${card('Cycles', recent.length ? 'days, period in colour' : '', recent.length ? this.cycles(recent) : '<p>Record one more period and your first cycle appears here.</p>')}
${card('Moods', 'last 90 days', moods.length ? bars(moods, k => MOODS[k].name) : '<p>When you tell Yules how you really feel, it adds up here.</p>')}
${S.guess === false || expecting() ? '' : card('Mood and cycle', '', lessons().worth ? '<p>Your moods seem to follow your cycle. Estimates from your own entries have been right more often than simply naming your usual mood, so Yules shows them. They are still guesses.</p>' : `<p>${lessons().entries < lessons().least ? `Not enough to go on yet: ${entries(lessons().entries)} from finished cycles. Yules starts looking at ${lessons().least}.` : `${entries(lessons().entries)} from finished cycles, and no clear pattern so far.`} It only estimates a mood once your own entries show one. That takes several cycles, and some people have none.</p>`)}
${card('Body', 'last 90 days', body.length ? bars(body, k => SYM[k][0]) : '<p>Nothing written down yet.</p>')}
${['weight', 'temperature'].map(w => { const pts = logs.filter(e => e[w] != null).slice(-40); return pts.length > 1 ? card(w === 'weight' ? 'Weight' : 'Temperature', unit(w), this.line(pts.map(e => ({ d: e.d, v: shown(w, e[w]) })))) : ''; }).join('')}
${card('History', `${all.length} ${all.length === 1 ? 'period' : 'periods'}`, [...all].reverse().slice(0, 24).map((p, i, list) => `<button class="row" data-a="jump" data-v="${iso(p.s)}">${p.s.toLocaleDateString('en-GB', { day: 'numeric', month: 'short', year: 'numeric' })}<span>${p.e ? diff(p.e, p.s) + 1 + ' days' : ''}${i ? `${p.e ? ' · ' : ''}cycle ${diff(list[i - 1].s, p.s)}` : ''}</span></button>`).join(''))}
<div class="card"><p>Periods that suddenly change a lot, stay away for three months or hurt badly are worth a visit to your doctor. You can show them your data: Settings, then Save my data.</p></div></div>${this.tabs()}`);
    this.stage();
  }
  cycles(list) {
    const W = 320, H = 150, top = Math.max(...list.map(g => g.days)), w = Math.min(30, W / list.length - 10), y = v => v / top * (H - 36);
    return `<svg class="chart" viewBox="0 0 ${W} ${H}" role="img" aria-label="Cycle lengths: ${list.map(g => g.days).join(', ')} days">${list.map((g, i) => { const x = (i + .5) * W / list.length, h = y(g.days), f = y(g.flow || 0); return `<rect x="${x - w / 2}" y="${H - 18 - h}" width="${w}" height="${h}" rx="${w / 3}" fill="var(--soft)"/>${f ? `<rect x="${x - w / 2}" y="${H - 18 - f}" width="${w}" height="${f}" rx="${Math.min(w / 3, f / 2)}" fill="var(--acc)"/>` : ''}<text x="${x}" y="${H - 23 - h}" text-anchor="middle">${g.days}</text><text x="${x}" y="${H - 3}" text-anchor="middle">${g.from.toLocaleDateString('en-GB', { month: 'short' })}</text>`; }).join('')}</svg>`;
  }
  line(pts) {
    const W = 320, H = 130, v = pts.map(p => p.v), lo = Math.min(...v), hi = Math.max(...v), span = hi - lo || 1, days = diff(pts[pts.length - 1].d, pts[0].d) || 1, x = p => 12 + diff(p.d, pts[0].d) / days * (W - 24), y = p => 22 + (hi - p.v) / span * (H - 56), end = pts[pts.length - 1];
    return `<svg class="chart" viewBox="0 0 ${W} ${H}" role="img" aria-label="From ${pts[0].v} to ${end.v}"><polyline points="${pts.map(p => x(p).toFixed(1) + ',' + y(p).toFixed(1)).join(' ')}" fill="none" stroke="var(--acc)" stroke-width="4" stroke-linejoin="round" stroke-linecap="round"/><circle cx="${x(end)}" cy="${y(end)}" r="6" fill="var(--acc)"/><text x="${W - 12}" y="${y(end) - 11}" text-anchor="end">${end.v}</text><text x="12" y="${H - 4}">${short(pts[0].d)} · ${lo} to ${hi}</text><text x="${W - 12}" y="${H - 4}" text-anchor="end">${short(end.d)}</text></svg>`;
  }

  /* ---- Pregnancy, in place of the day ---- */
  baby() {
    this.wear(logged() ? MOODS[logged().mood] : HELLO);
    const p = pregnancy(), over = p.left < 0;
    this.html(`${this.head(S.her.name)}<div class="gap"></div><div class="body center"><p class="facts">${p.third}</p>${word('Week ' + p.week)}<p class="quip">${over ? 'Any day now.' : SIZE[p.week] ? `About the size of ${SIZE[p.week]}.` : 'So tiny, and already here.'}</p><p class="facts">${over ? `Due date was ${short(S.her.due)}` : `${p.left} ${p.left === 1 ? 'day' : 'days'} to go  ·  Due ${short(S.her.due)}`}</p><div class="hold" style="height:14px;margin:12px 0;--h:${Math.min(1, Math.max(.02, (280 - p.left) / 280))}" role="img" aria-label="${Math.round((280 - p.left) / 2.8)} percent"></div><div class="tip">${CARE[p.week % CARE.length]}</div>${p.left < -14 ? '<button class="pill" style="margin-top:8px" data-a="page" data-v="pregnancy">Update Yules</button>' : ''}<button class="pill" style="margin-top:8px" data-a="today-diary">Write today down</button></div>${this.tabs()}`);
    this.stage();
  }

  /* ---- Settings ---- */
  settings() {
    this.wear(HELLO);
    const him = !!S.him, page = this.page, go = (v, t, x = '') => `<button class="row" data-a="page" data-v="${v}">${t}<span>${x} ›</span></button>`, plain = (a, t) => `<button class="row" data-a="${a}">${t}</button>`, y = $('.body', this.ui)?.scrollTop || 0;
    let title = 'Settings', inside;
    if (page === 'reminders') {
      title = 'Reminders';
      const r = reminders(), line = (k, t) => this.toggle('remind', t, r[k].on).replace('data-a="remind"', `data-a="remind" data-v="${k}"`), time = k => r[k].on ? `<label class="row">at<input type="time" name="${k}" value="${r[k].at}"></label>` : '';
      inside = `<div class="card">${line('morning', 'Ask me each morning')}${time('morning')}</div><p class="facts" style="margin:0 4px 12px">Pip asks how you are, in a notification and in the widget. One tap on a face is enough, and you have ten seconds to take it back.</p>${expecting() ? '' : `<div class="card">${line('period', 'Period is coming')}${r.period.on ? `<div class="row">Days before<span class="step" style="background:none;margin:0;padding:0;height:44px;opacity:1"><button data-a="ahead" data-v="-1" aria-label="Fewer">−</button>${r.period.days}<button data-a="ahead" data-v="1" aria-label="More">+</button></span></div>` : ''}${line('end', 'Has my period ended?')}${line('pms', 'PMS days ahead')}${line('fertile', 'Estimated fertile days')}</div>`}<div class="card">${line('pill', 'Take my pill, every day')}${time('pill')}</div><p class="facts" style="margin:0 4px">Your phone may deliver a reminder a few minutes late to save battery. Don’t rely on it alone for your pill.</p>`;
    } else if (page === 'cycle') {
      title = 'My cycle';
      const step = (k, t) => `<div class="row">${t}<span class="step" style="background:none;margin:0;padding:0;height:44px;opacity:1"><button data-a="length" data-f="${k}" data-v="-1" aria-label="Less">−</button>${S.her[k]} days<button data-a="length" data-f="${k}" data-v="1" aria-label="More">+</button></span></div>`;
      inside = `<div class="card">${this.toggle('learns', 'Learn from my dates', S.her.learns)}${step('L', 'Cycle')}${step('P', 'Period')}</div><div class="card">${this.toggle('guess', 'Mood estimates', S.guess !== false)}</div><p class="facts" style="margin:0 4px 12px">Worked out on this phone from your own entries, and only shown if they are better than a simple guess. Nobody else ever gets them.</p><p class="facts" style="margin:0 4px">Changing a number yourself switches learning off. Cycles from 20 to 90 days work.</p>`;
    } else if (page === 'pregnancy') {
      title = 'Pregnancy';
      inside = expecting() ? `<div class="card"><label class="row">Due date<input type="date" name="due" value="${iso(S.her.due)}"></label>${S.partner && agreed('sharing') ? this.toggle('share-baby', `Tell ${esc(S.partner)}`, S.her.shares) : ''}</div><p class="facts" style="margin:0 4px 12px">Nobody hears about a pregnancy from Yules until you switch it on.</p><button class="pill" data-a="end-baby">Go back to my cycle</button><p class="facts" style="margin:8px 4px">Whatever the reason, your entries stay. Pip will simply follow your cycle again.</p>`
        : `<div class="card"><p>Yules counts the weeks to your due date and pauses all period and fertility estimates.</p><label class="row" style="margin-top:8px">Due date<input type="date" name="due" value="${this.dueDraft || iso(plus(newest(), 280))}"></label></div><p class="facts" style="margin:0 4px 12px">Suggested from your last period. Your doctor’s date is better.</p>${'<p class="err" role="alert"></p>'}<button class="pill main" data-a="start-baby">Start counting</button>`;
    } else if (page === 'sync') {
      title = 'Syncing';
      const bad = refused(), late = waiting();
      inside = `${bad.length ? `<div class="card"><h2>Not saved online</h2><p>Your account didn’t accept ${bad.length === 1 ? 'this' : 'these'}. Nothing is deleted until you say so.</p>${bad.map(c => `<div class="row">${esc(inWords(c))}</div><div class="opts"><button class="chip" data-a="retry" data-v="${c.id}">Try again</button><button class="chip" data-a="discard" data-v="${c.id}">Delete</button></div>`).join('')}</div>` : ''}
${late.length ? `<div class="card"><h2>Waiting<small>${entries(late.length)}</small></h2>${late.map(c => `<div class="row">${esc(inWords(c))}</div>`).join('')}</div><p class="facts" style="margin:0 4px 12px">Safe on this phone. Yules keeps trying, also while it’s closed.</p><button class="pill main" data-a="send-now">Send now</button>` : ''}
${S.outbox.length ? '' : '<div class="card"><p>Everything is saved in your account.</p></div>'}`;
    } else if (page === 'sharing') {
      title = S.partner ? `What ${S.partner} sees` : 'Sharing';
      inside = `<div class="card">${this.toggle('pause', 'Pause sharing', S.her.paused)}</div><p class="facts" style="margin:0 4px 12px">He isn’t told. For him a pause looks like a day without an entry.</p>${this.choices('see', k => k === 'pregnancy' ? S.her.shares : S.her.sees.includes(k))}`;
    } else if (page === 'likes') {
      title = 'What I like';
      inside = `<p class="lead" style="margin:0 4px 12px">Bo turns this into small ideas for ${S.partner ? esc(S.partner) : 'him'}. He doesn’t see the list.</p><div class="card">${Object.entries(LIKES).map(([k, t]) => this.toggle('like', t, S.her.likes.includes(k)).replace('data-a="like"', `data-a="like" data-v="${k}"`)).join('')}</div><p class="facts" style="margin:0 4px">Nothing marked? Then he gets a bit of everything. A change counts from tomorrow.</p>`;
    } else if (page === 'privacy') {
      title = 'Privacy';
      const text = (v, t) => `<button class="row" data-a="legal" data-v="${v}">${t}<span>›</span></button>`, yes = what => new Date(S.consent[what].at).toLocaleDateString('en-GB', { day: 'numeric', month: 'long', year: 'numeric' });
      inside = `<div class="card">${text('privacy', 'Privacy policy')}${text('terms', 'Terms')}</div><p class="facts" style="margin:0 4px 12px">${agreed('health') ? `On ${yes('health')} you agreed that Yules stores what you write about your health. To take that back, delete your account. Save your data first if you want to keep it.` : ''}</p>${S.partner && agreed('sharing') ? `<p class="facts" style="margin:0 4px 12px">On ${yes('sharing')} you agreed to share with ${esc(S.partner)}. To take that back, pause sharing or remove him under Partner.</p>` : ''}`;
    } else if (page === 'looks') {
      title = 'Colours';
      inside = `<div class="card"><div class="swatches">${[['mood', 'Follow Pip', '#ffb5cb'], ...Object.entries(THEMES).map(([k, t]) => [k, k[0].toUpperCase() + k.slice(1), t[0]])].map(([k, n, c]) => `<button data-a="theme" data-v="${k}" aria-pressed="${(S.theme || 'mood') === k}" style="background:${k === 'mood' ? 'linear-gradient(90deg,#ffb5cb,#eac3f0,#ff94bd)' : c};color:#4a1030">${n}</button>`).join('')}</div></div>`;
    } else if (him) {
      inside = `<div class="card">${this.toggle('his-morning', 'Idea each morning', S.his.on)}${S.his.on ? `<label class="row">at<input type="time" name="his" value="${S.his.at}"></label>` : ''}${this.toggle('quiet', 'Hide text in notifications', S.quiet !== false)}${this.toggle('lock', 'Lock Yules', S.lock)}</div><div class="card"><button class="row" data-a="legal" data-v="privacy">Privacy policy<span>›</span></button><button class="row" data-a="legal" data-v="terms">Terms<span>›</span></button>${plain('sure', 'Leave ' + esc(S.him.name))}</div>`;
    } else {
      inside = `<div class="card">${go('reminders', 'Reminders')}${go('cycle', 'My cycle', expecting() ? '' : S.her.L + ' days')}${go('pregnancy', 'Pregnancy', expecting() ? 'week ' + pregnancy().week : '')}${go('looks', 'Colours')}</div><div class="card">${this.toggle('lock', 'Lock Yules', S.lock)}${this.toggle('quiet', 'Hide text in notifications', S.quiet !== false)}<button class="row" data-a="units">Units<span>${imperial() ? 'lb, °F' : 'kg, °C'}</span></button></div><div class="card">${S.partner && agreed('sharing') ? go('sharing', `What ${esc(S.partner)} sees`, S.her.paused ? 'paused' : '') + go('likes', 'What I like', S.her.likes.length || '') : S.invite ? go('likes', 'What I like', S.her.likes.length || '') : ''}${go('privacy', 'Privacy')}${go('sync', 'Syncing', syncText())}${plain('export', 'Save my data')}${plain('out', 'Sign out')}${plain('sure', 'Delete my account')}</div>`;
    }
    this.html(`${this.head(title, page ? 'page' : 'done')}<div class="gap small"></div><div class="body long">${inside}${page ? '' : `<p class="facts center" style="font-size:.8125rem;margin:4px 8px">Yules has no ads and no trackers. It isn’t a medical device or a contraceptive.</p><p class="facts center" style="font-size:.75rem;opacity:.88">Pip and Bo: ${this.flat ? `painted (${this.flat})` : '3D'}${this.chip ? ' · ' + esc(this.chip.replace(/^ANGLE \(|\)$/g, '').slice(0, 60)) : ''}</p>`}</div>`);
    const body = $('.body', this.ui);
    body.scrollTop = this.samePage === page ? y : 0;
    this.samePage = page;
    body.addEventListener('change', e => this.typed(e.target.name, e.target.value));
    this.stage();
  }

  /** Everything she has written down, as a table any spreadsheet can open. */
  table() {
    const q = v => v == null || v === false ? '' : /[",\n]/.test(v) ? `"${String(v).replace(/"/g, '""')}"` : /^[=+\-@]/.test(v) ? `'${v}` : v, days = new Set(Object.keys(S.days)), rows = [];
    for (const p of S.her.periods) { days.add(iso(p.s)); if (p.e) days.add(iso(p.e)); }
    for (const k of [...days].sort()) {
      const e = { ...EMPTY(), ...S.days[k] }, d = day(k), p = S.her.periods.find(p => !diff(p.s, d)) ? 'started' : S.her.periods.find(p => p.e && !diff(p.e, d)) ? 'ended' : '';
      rows.push([k, p, e.mood ? MOODS[e.mood].name : '', e.sym.map(x => SYM[x][0]).join('; '), e.flow, e.intimacy, e.pill ? 'yes' : '', e.mucus && MUCUS[e.mucus], e.weight, e.temperature, e.note].map(q).join(','));
    }
    return '\ufeff' + ['date,period,mood,body,flow,intimacy,pill,discharge,weight kg,temperature C,note', ...rows].join('\r\n');
  }
}
