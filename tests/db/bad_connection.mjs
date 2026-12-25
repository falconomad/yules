// 1,000 times: one person, two phones with wrong clocks, and a connection that loses questions, loses answers, sends things twice
// and breaks off when the app is closed. In the end every entry has arrived exactly once, and every field holds what she wrote last.
import { spawn } from 'node:child_process';
import { randomUUID } from 'node:crypto';
import { readFileSync } from 'node:fs';
import vm from 'node:vm';

const RUNS = 1000, seed = Number(process.env.SEED) || Date.now() % 1e6;
let s = seed;
const rnd = () => { s = s + 0x6D2B79F5 | 0; let t = Math.imul(s ^ s >>> 15, 1 | s); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; };
const any = list => list[Math.floor(rnd() * list.length)];

/* ---- The real database ---- */
const psql = spawn('psql', ['-qXAt', '-d', process.argv[2]]), asked = [];
let text = '', errors = '';
psql.stdout.on('data', d => { text += d; for (let i; (i = text.indexOf('~~\n')) >= 0; text = text.slice(i + 3)) asked.shift()(text.slice(0, i).trim()); });
psql.stderr.on('data', d => { errors += d; });
const sql = q => new Promise(done => { asked.push(done); psql.stdin.write(q + "\n\\echo '~~'\n"); });
const apply = async (who, body) => JSON.parse((await sql(`begin; select set_config('request.jwt.claim.sub', '${who}', true);
set local role authenticated; select public.apply_changes($q$${JSON.stringify(body.p_changes)}$q$, ${body.p_now}); commit;`)).split('\n').pop());

/* ---- A phone: the real outbox.js. Closing the app throws everything away except what was saved. ---- */
const code = ['api.js', 'outbox.js'].map(name => new vm.Script(readFileSync(new URL(`../../web/${name}`, import.meta.url), 'utf8'), { filename: name }));
function open(store, off, net) {
  const life = { on: true };
  class Clock extends Date {
    constructor(...a) { if (a.length) super(...a); else super(Date.now() + off); }
    static now() { return Date.now() + off; }
  }
  const world = vm.createContext({
    AbortController, setTimeout: () => 0, clearTimeout() {}, Date: Clock, iso: () => 'today', today: () => 0,
    localStorage: { getItem: k => store.get(k) ?? null, setItem: (k, v) => life.on && store.set(k, v), removeItem: k => life.on && store.delete(k) },
    fetch: (url, o) => net(JSON.parse(o.body)),
  });
  world.window = world;
  for (const c of code) c.runInContext(world);
  return { life, native: (what, value) => { world.value = value; return vm.runInContext(`native('${what}', value)`, world); } };
}

const wrong = (n, why, more) => {
  console.log(`FAIL  bad_connection: run ${n}, SEED=${seed}: ${why}`);
  if (more) console.log('     ', more);
  if (errors) console.log('     ', errors.slice(0, 500));
  process.exit(1);
};
const FIELDS = { mood: () => any(['happy', 'calm', 'tired', null]), note: () => any(['a', 'b', 'c', null]), flow: () => any(['light', 'heavy', null]), weight: () => any([60, 61.5, null]), pill: () => rnd() < 0.5 };
let trouble = 0, closed = 0, entries = 0;
for (let n = 1; n <= RUNS; n++) {
  const who = randomUUID(), want = {}, ids = new Set(), old = [];
  await sql(`insert into auth.users values ('${who}'); insert into public.profiles (user_id, name) values ('${who}', 'Ana');`);
  let good = false;
  const net = async body => {
    const p = good ? 1 : rnd();
    if (p < 0.75) trouble++;
    if (p < 0.2) throw new TypeError('the question is lost');
    if (p < 0.3) return { ok: false, status: any([408, 429, 500, 503]), text: async () => '' };
    old.push(body);
    const data = await apply(who, body);
    if (p < 0.5) throw new TypeError('the answer is lost');
    if (p < 0.75) await apply(who, any(old));                        // something from before arrives once more
    return { ok: true, status: 200, text: async () => JSON.stringify(data) };
  };
  const phones = [0, 1].map(() => {
    const off = Math.round((rnd() - 0.5) * 4 * 864e5), store = new Map([['yules:session', JSON.stringify({ access: 'a', refresh: 'r', until: 9e15, id: who })]]);
    return { off, store, app: open(store, off, net) };
  });
  const count = 2 + Math.floor(rnd() * 7), begin = Date.now() - count * 60000;
  for (let i = 0; i < count; i++) {
    const p = any(phones), day = any(['2026-12-20', '2026-12-21']), set = {};
    for (const k in FIELDS) if (rnd() < 0.4) set[k] = FIELDS[k]();
    if (!Object.keys(set).length) set.note = 'z';
    const c = { id: randomUUID(), do: 'log', who, day, set, at: begin + i * 60000 + p.off };
    ids.add(c.id);
    entries++;
    want[day] = { ...want[day], ...set };
    const box = await p.app.native('queue', { add: [c] });
    if (!box.some(x => x.id === c.id)) wrong(n, 'an entry was not saved on the phone');
    if (rnd() < 0.6) {
      const round = p.app.native('sync').catch(() => {});
      if (rnd() < 0.35) {
        closed++;
        for (let k = Math.floor(rnd() * 25); k; k--) await null;
        p.app.life.on = false;
        p.app = open(p.store, p.off, net);
      } else if (rnd() < 0.7) await round;
    }
  }
  good = true;
  for (const p of phones) {
    await p.app.native('sync');                                      // this may still join a round that began while it was bad
    const r = await p.app.native('sync');
    if (r.state !== 'ok') wrong(n, 'the last round ends with ' + r.state);
    if (JSON.parse(p.store.get('yules:outbox') || '[]').length) wrong(n, 'something is still waiting');
  }
  const got = JSON.parse(await sql(`select jsonb_build_object('ids', (select coalesce(jsonb_agg(id), '[]') from public.changes where user_id = '${who}'), 'days', (select coalesce(jsonb_object_agg(day, jsonb_build_object('mood', mood, 'note', note, 'flow', flow, 'weight', weight, 'pill', pill)), '{}') from public.day_logs where user_id = '${who}'));`));
  if (got.ids.length !== ids.size || got.ids.some(x => !ids.has(x))) wrong(n, `${ids.size} entries were written, ${got.ids.length} arrived`);
  for (const d in want) for (const k in FIELDS) {
    const w = want[d][k] ?? (k === 'pill' ? false : null);
    if (got.days[d]?.[k] !== w) wrong(n, `${d} ${k} is ${got.days[d]?.[k]}, she wrote ${w}`, JSON.stringify(got.days));
  }
}
psql.stdin.end();
console.log(`ok    bad_connection (${RUNS} runs, ${entries} entries, ${trouble} faults, app closed ${closed} times)`);
