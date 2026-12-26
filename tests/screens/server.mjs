// An invented server for tests. It keeps what it is told, like the real one, but knows only one couple. The live one is never asked.
import { readFile } from 'node:fs/promises';

const VERSION = (await readFile(new URL('../../web/legal.js', import.meta.url), 'utf8')).match(/\d{4}-\d\d-\d\d/)[0], DAY = 864e5;
export const luck = seed => () => { seed = seed + 0x6D2B79F5 | 0; let t = Math.imul(seed ^ seed >>> 15, 1 | seed); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; };
export const ago = n => { const d = new Date(Date.now() - n * DAY); return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`; };
const MOODS = ['happy', 'energetic', 'calm', 'sensitive', 'irritated', 'tired'], EMPTY = { mood: null, symptoms: [], flow: null, intimacy: null, pill: false, mucus: null, weight: null, temperature: null, note: null };

export function world(rnd) {
  const pick = list => list[Math.floor(rnd() * list.length)], w = { bad: 0, days: new Map(), periods: [], profile: null, partner: null, consents: [], invite: null, seen: new Set() };
  const fresh = () => ({ name: 'Ana', cycle_length: 28, period_length: 5, cheeky: true, learns: true, reminders: {}, theme: 'mood', due_date: null, share_pregnancy: false, shares: ['mood'], paused: false, likes: [] });
  if (rnd() < .8) {
    w.profile = fresh();
    let d = Math.floor(rnd() * 50);
    for (let i = 0, n = 1 + Math.floor(rnd() * 25); i < n; i++) { w.periods.unshift({ start_date: ago(d), end_date: rnd() < .8 && d > 4 ? ago(d - 4) : null }); d += 21 + Math.floor(rnd() * 16) + (rnd() < .05 ? 80 : 0); }
    for (let i = 0; i < d; i++) if (rnd() < .6) w.days.set(ago(i), { ...EMPTY, mood: pick([...MOODS, null]), symptoms: rnd() < .3 ? ['cramps', pick(['flirty', 'headache', 'hot'])] : [], weight: rnd() < .2 ? 60 + rnd() * 5 : null, note: rnd() < .1 ? '<b>"quoted" & more</b>' : null });
    if (rnd() < .8) w.consents.push({ what: 'health', version: VERSION, given: true, at: new Date().toISOString() });
    if (rnd() < .7) w.partner = { name: pick(['Tom', '<i>O’Neil & "Co"</i>', 'A very long name that goes on and on and']), last_seen: new Date().toISOString(), joined_at: new Date(Date.now() - rnd() * 30 * DAY).toISOString() };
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
    create_invite: () => { w.invite = new Date(Date.now() + 3 * DAY).toISOString(); return 'ABCDE-FGH23'; },
    invites: (b, method) => { if (method === 'DELETE') w.invite = null; return w.invite ? [{ expires_at: w.invite }] : []; },
    his_screen: () => ({ ...view(), renew: undefined }), my_week: () => Array.from({ length: 14 }, (_, n) => ({ day: ago(-n), text: 'Hello.' })),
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
    partner_view: () => rnd() < .02 ? null : view(),
  };
  const view = () => { const e = log(ago(0)); return { name: 'Ana', mood: e.mood, from_her: !!e.mood, symptoms: e.symptoms, expecting: false, renew: rnd() < .1, ideas: pick([[], ['One.'], ['One.', 'Two.', 'Three.']]), week: [{ day: ago(0), text: pick(['Hello.', 'Small things count double.']) }] }; };
  const session = () => ({ access_token: 'a' + rnd(), refresh_token: 'r' + rnd(), expires_in: 3600, user: { id: 'u1' } });
  w.answers = answers;
  return w;
}

// node server.mjs 8787: the same one for the apps on simulated phones, see tests/phones.
if (process.argv[1]?.endsWith('server.mjs')) {
  const { createServer } = await import('node:http'), rnd = luck(5), w = world(luck(1)), head = { 'access-control-allow-origin': '*', 'access-control-allow-headers': '*', 'access-control-allow-methods': '*' };
  Object.assign(w.profile ??= {}, { name: 'Ana', due_date: null });
  createServer(async (ask, answer) => {
    let text = '';
    for await (const part of ask) text += part;
    if (ask.method === 'OPTIONS') return answer.writeHead(200, head).end();
    const name = new URL(ask.url, 'http://x').pathname.split('/').pop();
    if (/\.(ico|png)$/.test(name)) return answer.writeHead(404, head).end();      // a browser wants an icon
    const say = what => console.log(ask.method, name, what, new Date().toISOString().slice(11, 23));
    say('asked');
    await new Promise(done => setTimeout(done, rnd() * 300));
    if (rnd() < .08) { const cut = rnd() < .5; say(cut ? 'cut off' : 'ill'); return cut ? ask.socket.destroy() : answer.writeHead(503, head).end('ill'); }
    let said;
    try { said = JSON.stringify(w.answers[name](text ? JSON.parse(text) : null, ask.method) ?? null); }
    catch (e) { console.log('!!', name, e.message); return answer.writeHead(500, head).end(); }
    answer.writeHead(200, { ...head, 'content-type': 'application/json' }).end(said);
  }).listen(+process.argv[2] || 8787);
}
