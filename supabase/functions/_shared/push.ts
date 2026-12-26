// Sends one push to an iPhone or an Android phone. Used by tell-partner and good-morning, and it never answers to the outside.

export const env = (name: string) => Deno.env.get(name) ?? '';
export const url = env('SUPABASE_URL'), service = env('SUPABASE_SERVICE_ROLE_KEY');

export async function ask(name: string, body: unknown) {
  const r = await fetch(`${url}/rest/v1/rpc/${name}`, { method: 'POST', headers: { apikey: service, Authorization: `Bearer ${service}`, 'Content-Type': 'application/json' }, body: JSON.stringify(body) });
  if (!r.ok) throw new Error(`${name}: ${r.status}`);
  const text = await r.text();
  return text ? JSON.parse(text) : null;
}

const b64 = (data: ArrayBuffer | string) => btoa(typeof data === 'string' ? unescape(encodeURIComponent(data)) : String.fromCharCode(...new Uint8Array(data))).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
const der = (pem: string) => Uint8Array.from(atob(pem.replace(/\\n/g, '\n').replace(/-----[^-]+-----/g, '').replace(/\s/g, '')), (c) => c.charCodeAt(0));

async function sign(head: object, claims: object, pem: string, kind: 'ES256' | 'RS256') {
  const how = kind === 'ES256' ? { name: 'ECDSA', namedCurve: 'P-256' } : { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' };
  const key = await crypto.subtle.importKey('pkcs8', der(pem), how, false, ['sign']);
  const text = `${b64(JSON.stringify({ alg: kind, ...head }))}.${b64(JSON.stringify(claims))}`;
  const proof = await crypto.subtle.sign(kind === 'ES256' ? { name: 'ECDSA', hash: 'SHA-256' } : how.name, key, new TextEncoder().encode(text));
  return `${text}.${b64(proof)}`;
}

/** Without a text it only wakes the app, which then fetches today's message itself. */
export type News = { kind: string; token: string; text?: string; day?: string };
export const send = (n: News) => n.kind === 'fcm' ? toGoogle(n) : toApple(n);

let apple: { jwt: string; at: number } | null = null;
let google: { token: string; until: number } | null = null;

async function toApple(n: News): Promise<string> {
  if (!env('APNS_KEY') || !env('APNS_KEY_ID') || !env('APNS_TEAM_ID')) return 'notready';
  const now = Math.floor(Date.now() / 1000);
  if (!apple || now - apple.at > 2400) apple = { jwt: await sign({ kid: env('APNS_KEY_ID') }, { iss: env('APNS_TEAM_ID'), iat: now }, env('APNS_KEY'), 'ES256'), at: now };
  const host = n.kind === 'apns-dev' ? 'api.sandbox.push.apple.com' : 'api.push.apple.com';
  const r = await fetch(`https://${host}/3/device/${encodeURIComponent(n.token)}`, {
    method: 'POST',
    headers: { authorization: `bearer ${apple.jwt}`, 'apns-topic': env('APNS_TOPIC') || 'com.falconomad.yules', 'apns-expiration': String(now + 6 * 3600),
      ...(n.text ? { 'apns-push-type': 'alert', 'apns-priority': '10', 'apns-collapse-id': `now-${n.day}` } : { 'apns-push-type': 'background', 'apns-priority': '5' }) },
    body: JSON.stringify({ aps: { ...(n.text && { alert: { title: 'Yules', body: n.text }, sound: 'default' }), 'content-available': 1 } }),
  });
  if (r.ok) return 'sent';
  const why = (await r.json().catch(() => ({}))).reason ?? '';
  console.error('Apple', r.status, why);
  return r.status === 410 || why === 'BadDeviceToken' || why === 'Unregistered' ? 'gone' : 'failed';
}

async function toGoogle(n: News): Promise<string> {
  if (!env('FCM_SERVICE_ACCOUNT')) return 'notready';
  const account = JSON.parse(env('FCM_SERVICE_ACCOUNT')), now = Math.floor(Date.now() / 1000);
  if (!google || google.until < now + 60) {
    const jwt = await sign({ typ: 'JWT' }, { iss: account.client_email, scope: 'https://www.googleapis.com/auth/firebase.messaging', aud: 'https://oauth2.googleapis.com/token', iat: now, exp: now + 3600 }, account.private_key, 'RS256');
    const r = await fetch('https://oauth2.googleapis.com/token', { method: 'POST', body: new URLSearchParams({ grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer', assertion: jwt }) });
    if (!r.ok) { console.error('Google login', r.status); return 'failed'; }
    const a = await r.json();
    google = { token: a.access_token, until: now + a.expires_in };
  }
  const r = await fetch(`https://fcm.googleapis.com/v1/projects/${account.project_id}/messages:send`, {
    method: 'POST', headers: { Authorization: `Bearer ${google.token}`, 'Content-Type': 'application/json' },
    body: JSON.stringify({ message: { token: n.token, data: n.text ? { text: n.text, day: n.day } : { wake: '1' }, android: { priority: 'HIGH', ttl: '21600s', collapse_key: n.text ? 'now' : 'wake' } } }),
  });
  if (r.ok) return 'sent';
  console.error('Google', r.status);
  return r.status === 404 ? 'gone' : 'failed';
}
