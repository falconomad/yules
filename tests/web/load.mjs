// Runs the real files of the page without a screen: everything up to the class App, with a phone and a server we control.
import { readFileSync } from 'node:fs';
import vm from 'node:vm';

const read = name => readFileSync(new URL(`../../web/${name}`, import.meta.url), 'utf8');

/** `answer(path, options)` is the server. It returns [status, data], or throws when there is no connection. */
export function load(answer, kept = {}, clock = Date) {
  const phone = new Map(Object.entries(kept).map(([k, v]) => ['yules:' + k, JSON.stringify(v)])), calls = [];
  const world = vm.createContext({
    console, setTimeout, clearTimeout, AbortController, structuredClone, Date: clock, crypto,
    matchMedia: () => ({ matches: false }),
    document: { querySelector: () => ({ textContent: '' }) },
    localStorage: { getItem: k => phone.get(k) ?? null, setItem: (k, v) => phone.set(k, v), removeItem: k => phone.delete(k) },
    fetch: async (url, options) => {
      const path = url.replace(/^https:\/\/[^/]+/, '');
      calls.push([options.method, path, options.body && JSON.parse(options.body)]);
      const [status, data] = await answer(path, options);
      return { ok: status < 300, status, text: async () => data === undefined ? '' : JSON.stringify(data) };
    },
  });
  world.window = world;
  for (const name of ['api.js', 'outbox.js', 'core.js', 'legal.js', 'engine.js', 'tracker.js']) vm.runInContext(read(name), world, { filename: name });
  const [logic, app] = read('screens.js').split('/* ---- The app ---- */');
  if (!app) throw new Error('screens.js has lost its mark "The app"');
  vm.runInContext(logic, world, { filename: 'screens.js' });
  return { run: code => vm.runInContext(code, world), calls, phone, kept: key => JSON.parse(phone.get('yules:' + key) ?? 'null'), source: app };
}
export const session = { access: 'a', refresh: 'r', until: 9e15, id: 'u1' };
