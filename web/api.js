'use strict';
// Everything outside the page: the phone itself (native) and the server (api).

const SERVER = 'https://zxsysxgihnlxcgnanhbu.supabase.co';
const KEY = 'sb_publishable_c8yKtoC_rlskNOnyUYsvkQ_C9H5QW61'; // made to be public: the database rules protect the data

/* ---- The phone. iOS answers with a promise, Android at once. In a browser there is a small stand-in for testing. ---- */
const ios = window.webkit?.messageHandlers?.yules, droid = window.YulesNative;
async function native(what, value = null) {
  if (ios) return ios.postMessage({ what, value });
  if (droid) return JSON.parse(droid.call(what, JSON.stringify(value)) || 'null');
  if (what === 'load') return JSON.parse(localStorage.getItem('yules:' + value) || 'null');
  if (what === 'save') { value.data === null ? localStorage.removeItem('yules:' + value.key) : localStorage.setItem('yules:' + value.key, JSON.stringify(value.data)); return null; }
  (window.nativeCalls ??= []).push([what, value]);
  return null;
}
const load = key => native('load', key);
const save = (key, data) => native('save', { key, data });
const buzz = kind => { native('haptic', kind).catch(() => {}); };

/* ---- The server ---- */
class Trouble extends Error {
  constructor(kind, text) { super(text); this.kind = kind; }
}
const api = {
  session: null,
  refreshing: null,

  async send(path, { method = 'GET', body, token, prefer } = {}) {
    let answer;
    const stop = new AbortController(), timer = setTimeout(() => stop.abort(), 15000);
    try {
      answer = await fetch(SERVER + path, {
        method, signal: stop.signal, body: body === undefined ? undefined : JSON.stringify(body),
        headers: { apikey: KEY, 'Content-Type': 'application/json', ...(token && { Authorization: 'Bearer ' + token }), ...(prefer && { Prefer: prefer }) },
      });
    } catch { throw new Trouble('offline', 'No connection. Try again in a moment.'); } finally { clearTimeout(timer); }
    const text = await answer.text();
    let data = null;
    try { data = text ? JSON.parse(text) : null; } catch { /* not JSON */ }
    if (answer.ok) return data;
    const code = data?.error_code || data?.code || '', words = {
      invalid_credentials: 'That email and password don’t match.',
      email_not_confirmed: 'Open the link in the email we sent you, then sign in.',
      user_already_exists: 'You already have an account. Sign in instead.',
      weak_password: 'Choose a longer password, at least 8 characters.',
      email_address_invalid: 'That email address doesn’t look right.',
      validation_failed: 'That email address doesn’t look right.',
      over_email_send_rate_limit: 'Too many emails for now. Try again in an hour.',
      over_request_rate_limit: 'Too many tries. Wait a minute.',
    };
    // The server is busy or ill. That passes, so it counts like a missing connection: nothing is thrown away and nobody is signed out.
    const passes = answer.status >= 500 || [408, 425, 429].includes(answer.status);
    throw new Trouble(passes ? 'offline' : answer.status === 401 ? 'signedout' : 'server', words[code] || (passes ? 'Yules can’t reach its server right now. Try again in a moment.' : 'Something went wrong. Please try again.'));
  },

  async keep(answer) {
    this.session = answer && { access: answer.access_token, refresh: answer.refresh_token, until: Date.now() + answer.expires_in * 1000, id: answer.user.id };
    await save('session', this.session);
  },
  async signUp(email, password) {
    const a = await this.send('/auth/v1/signup', { method: 'POST', body: { email, password } });
    if (!a.access_token) return false;          // the email has to be confirmed first
    await this.keep(a);
    return true;
  },
  async signIn(email, password) { await this.keep(await this.send('/auth/v1/token?grant_type=password', { method: 'POST', body: { email, password } })); },
  async signOut() {
    const token = this.session?.access;
    await this.keep(null);
    if (token) this.send('/auth/v1/logout?scope=local', { method: 'POST', token }).catch(() => {});
  },
  // Only one refresh at a time: each refresh key works once.
  async token() {
    if (!this.session) throw new Trouble('signedout', 'Please sign in again.');
    if (this.session.until - Date.now() > 60000) return this.session.access;
    this.refreshing ??= this.send('/auth/v1/token?grant_type=refresh_token', { method: 'POST', body: { refresh_token: this.session.refresh } })
      .then(a => this.keep(a))
      .catch(async e => {
        if (e.kind === 'offline') throw e;
        await this.keep(null);
        throw new Trouble('signedout', 'Please sign in again.');
      })
      .finally(() => { this.refreshing = null; });
    await this.refreshing;
    return this.session.access;
  },

  async hers(path, options = {}) { return this.send('/rest/v1/' + path, { ...options, token: await this.token() }); },
  /** Tells his phone at once. Answers with one word: sent, known, nobody, unreachable, nothing, busy, notready or failed. */
  async tell(today) {
    try { return (await this.send('/functions/v1/tell-partner', { method: 'POST', body: { today }, token: await this.token() })).state; } catch { return 'failed'; }
  },
  // He has no account. His long key is checked inside the database function.
  his(name, body) { return this.send('/rest/v1/rpc/' + name, { method: 'POST', body }); },
};
