'use strict';
// Everything outside the page: the phone itself (native) and the server (api).

const SERVER = 'https://zxsysxgihnlxcgnanhbu.supabase.co';
const KEY = 'sb_publishable_c8yKtoC_rlskNOnyUYsvkQ_C9H5QW61'; // made to be public: the database rules protect the data

/* ---- The phone. iOS answers with a promise, Android at once, or for slow things through `answer`. In a browser there is a small stand-in for testing. ---- */
const ios = window.webkit?.messageHandlers?.yules, droid = window.YulesNative;
const asked = new Map();
let asks = 0;
/** Android calls this when something slow is done. */
function answer(id, value) { asked.get(id)?.(value); asked.delete(id); }
async function native(what, value = null) {
  if (ios) return ios.postMessage({ what, value });
  if (droid && (what === 'sync' || what === 'token' || what === 'plan')) return new Promise(done => { asked.set(++asks, done); droid.start(what, JSON.stringify(value), asks); });
  if (droid) return JSON.parse(droid.call(what, JSON.stringify(value)) || 'null');
  if (what === 'load') return JSON.parse(localStorage.getItem('yules:' + value) || 'null');
  if (what === 'save') { value.data === null ? localStorage.removeItem('yules:' + value.key) : localStorage.setItem('yules:' + value.key, JSON.stringify(value.data)); return null; }
  if (what === 'queue' || what === 'sync' || what === 'token') return outbox[what](value);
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
/** The server is busy or ill. That passes, so it counts like a missing connection: nothing is thrown away and nobody is signed out. */
const passes = status => status >= 500 || [408, 425, 429].includes(status);
const api = {
  session: null,        // who is signed in. The keys themselves are renewed by the phone, see outbox.js

  /** The plain answer, or null if there is no connection. */
  async raw(path, { method = 'GET', body, token, prefer } = {}) {
    const stop = new AbortController(), timer = setTimeout(() => stop.abort(), 15000);
    try {
      const answer = await fetch(SERVER + path, {
        method, signal: stop.signal, body: body === undefined ? undefined : JSON.stringify(body),
        headers: { apikey: KEY, 'Content-Type': 'application/json', ...(token && { Authorization: 'Bearer ' + token }), ...(prefer && { Prefer: prefer }) },
      });
      const text = await answer.text();
      let data = null;
      try { data = text ? JSON.parse(text) : null; } catch { if (answer.ok) return null; /* that wasn't our server, for example a hotel's Wi-Fi */ }
      return { ok: answer.ok, status: answer.status, data };
    } catch { return null; } finally { clearTimeout(timer); }
  },
  async send(path, options) {
    const answer = await this.raw(path, options), data = answer?.data;
    if (!answer) throw new Trouble('offline', 'No connection. Try again in a moment.');
    if (answer.ok) return data;
    const code = data?.error_code || data?.code || '', words = {
      invalid_credentials: 'That email and password don’t match.',
      email_not_confirmed: 'Open the link in the email we sent you, then sign in.',
      user_already_exists: 'You already have an account. Sign in instead.',
      otp_expired: 'That code is wrong or too old. You can ask for a new one.',
      same_password: 'That is your old password. Choose a new one.',
      weak_password: 'Choose a longer password, at least 8 characters.',
      email_address_invalid: 'That email address doesn’t look right.',
      validation_failed: 'That email address doesn’t look right.',
      over_email_send_rate_limit: 'Too many emails for now. Try again in an hour.',
      over_request_rate_limit: 'Too many tries. Wait a minute.',
    };
    const later = passes(answer.status);
    throw new Trouble(later ? 'offline' : answer.status === 401 ? 'signedout' : 'server', words[code] || (later ? 'Yules can’t reach its server right now. Try again in a moment.' : 'Something went wrong. Please try again.'));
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
  /** Sends an email with a code, if there is an account. Yules never says whether there is one. */
  forgot(email) { return this.send('/auth/v1/recover', { method: 'POST', body: { email } }); },
  /** The code works once. If only the new password is refused, the second try goes on from there. */
  async reset(email, code, password) {
    if (this.proof?.email !== email) this.proof = { email, answer: await this.send('/auth/v1/verify', { method: 'POST', body: { type: 'recovery', email, token: code } }) };
    const { answer } = this.proof, token = answer.access_token;
    await this.send('/auth/v1/user', { method: 'PUT', body: { password }, token });
    this.proof = null;
    await this.keep(answer);
    this.send('/auth/v1/logout?scope=others', { method: 'POST', token }).catch(() => {}); // whoever knew the old one is out
  },
  async signOut() {
    const token = await this.token().catch(() => null);
    await this.keep(null);
    if (token) this.send('/auth/v1/logout?scope=local', { method: 'POST', token }).catch(() => {});
  },
  async token(stale = null) {
    const key = await native('token', stale);
    if (key?.access) return key.access;
    if (key?.state === 'offline') throw new Trouble('offline', 'Yules can’t reach its server right now. Try again in a moment.');
    this.session = null;
    throw new Trouble('signedout', 'Please sign in again.');
  },

  async hers(path, options = {}) {
    const token = await this.token(), go = token => this.send('/rest/v1/' + path, { ...options, token });
    try { return await go(token); } catch (e) {
      if (e.kind !== 'signedout') throw e;
      return go(await this.token(token));      // the key ran out early: once more with a new one
    }
  },
  /** Tells his phone at once. Answers with one word: sent, known, nobody, unreachable, nothing, busy, notready or failed. */
  async tell(today) {
    try { return (await this.send('/functions/v1/tell-partner', { method: 'POST', body: { today }, token: await this.token() })).state; } catch { return 'failed'; }
  },
  // He has no account. His long key is checked inside the database function.
  his(name, body) { return this.send('/rest/v1/rpc/' + name, { method: 'POST', body }); },
};
