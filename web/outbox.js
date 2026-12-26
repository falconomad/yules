'use strict';
// The changes that wait for the server, and her login. On a phone the app itself does this, also while the page is closed:
// ios/Yules/Outbox.swift and app/src/main/java/com/yules/app/Outbox.kt. This is the same thing for a browser, and the measure for both.
//   queue  puts changes on the list (add), takes some off (drop: IDs, "old" or "all") or lets refused ones try again (again: IDs)
//   sync   sends what is waiting. Something only leaves the list after the server has said "ok" to it
//   token  hands out her key, and renews it when needed. Only here, because each refresh key works once
// A tap on a face in a notification or widget is held back for ten seconds (hold: until when), so that she can take it back.
const isHeld = c => c.hold > Date.now() && c.hold - Date.now() <= 60000;
/** What may be sent. Everything after something held waits too, so that the order stays. */
const ready = list => { const n = list.findIndex(isHeld); return n < 0 ? list : list.slice(0, n); };
const outbox = {
  turn: Promise.resolve(), sending: null, renewing: null,

  /** One change to the list at a time. */
  edit(how) {
    const mine = this.turn.then(async () => { const next = how(await native('load', 'outbox') || []); await native('save', { key: 'outbox', data: next }); return next; });
    this.turn = mine.catch(() => {});
    return mine;
  },
  queue({ add = [], drop = [], again = [] }) {
    return this.edit(box => [...(drop === 'all' ? [] : box.filter(c => drop === 'old' ? c.id : !drop.includes(c.id))).map(c => again.includes(c.id) ? { ...c, no: undefined } : c), ...add]);
  },

  sync() { return this.sending ??= this.send().finally(() => { this.sending = null; }); },
  async send() {
    let told = null, stale = null;
    const end = async state => ({ state, told, box: await native('load', 'outbox') || [] });
    for (;;) {
      const who = (await native('load', 'session'))?.id;
      if (!who) return end('signedout');
      const list = ready((await native('load', 'outbox') || []).filter(c => c.id && c.who === who && !c.no)).slice(0, 50);
      if (!list.length) return end('ok');
      const key = await this.token(stale);
      if (key.state !== 'ok') return end(key.state);
      if (key.id !== who) continue;
      const r = await api.raw('/rest/v1/rpc/apply_changes', { method: 'POST', token: key.access, body: { p_changes: list, p_now: Date.now() } });
      if (r?.status === 401 && !stale) { stale = key.access; continue; }   // the key ran out early, for example because the clock is wrong
      stale = null;
      const said = new Map(r?.ok && Array.isArray(r.data) ? r.data.map(a => [a.id, a.state]) : []);
      if (!list.some(c => said.has(c.id))) return end('offline');
      await this.edit(box => box.filter(c => said.get(c.id) !== 'ok').map(c => said.get(c.id) === 'rejected' ? { ...c, no: true } : c));
      const now = iso(today());
      if (list.some(c => c.tell && c.day === now && said.get(c.id) === 'ok')) told = (await api.raw('/functions/v1/tell-partner', { method: 'POST', token: key.access, body: { today: now } }))?.data?.state || 'failed';
    }
  },

  /** `stale`: a key the server has just refused. */
  token(stale) { return this.renewing ??= this.renew(stale).finally(() => { this.renewing = null; }); },
  async renew(stale) {
    const s = await native('load', 'session');
    if (!s) return { state: 'signedout' };
    if (s.access !== stale && s.until - Date.now() > 60000) return { state: 'ok', access: s.access, id: s.id };
    const r = await api.raw('/auth/v1/token?grant_type=refresh_token', { method: 'POST', body: { refresh_token: s.refresh } });
    const isSame = (await native('load', 'session'))?.refresh === s.refresh;   // she may have signed out meanwhile
    if (r?.ok && r.data?.access_token) {
      if (!isSame) return { state: 'signedout' };
      await native('save', { key: 'session', data: { access: r.data.access_token, refresh: r.data.refresh_token, until: Date.now() + r.data.expires_in * 1000, id: r.data.user?.id || s.id } });
      return { state: 'ok', access: r.data.access_token, id: r.data.user?.id || s.id };
    }
    if (!r || r.ok || passes(r.status)) return { state: 'offline' };
    if (isSame) await native('save', { key: 'session', data: null });
    return { state: 'signedout' };
  },
};
