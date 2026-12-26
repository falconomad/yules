// Tells his phone at once that she has said how she feels. Called by her app, with her login.
// Secrets, set in the Supabase dashboard:
//   iPhone:  APNS_KEY (the whole .p8 file), APNS_KEY_ID, APNS_TEAM_ID, APNS_TOPIC (com.falconomad.yules)
//   Android: FCM_SERVICE_ACCOUNT (the whole JSON file of a Firebase service account)
// It answers with one word in `state`: sent, known, nobody, unreachable, nothing, night, busy, notready or failed.
import { ask, send, service, url } from '../_shared/push.ts';

const cors = { 'Access-Control-Allow-Origin': '*', 'Access-Control-Allow-Headers': 'authorization, apikey, content-type', 'Access-Control-Allow-Methods': 'POST, OPTIONS' };
const reply = (state: string, status = 200) => new Response(JSON.stringify({ state }), { status, headers: { ...cors, 'Content-Type': 'application/json' } });
Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: cors });
  if (req.method !== 'POST') return reply('failed', 405);
  try {
    // Who is asking? Only her own login counts, never an id from the request.
    const me = await fetch(`${url}/auth/v1/user`, { headers: { apikey: service, Authorization: req.headers.get('Authorization') ?? '' } });
    if (!me.ok) return reply('failed', 401);
    const { id } = await me.json();
    const { today } = await req.json().catch(() => ({}));
    const news = await ask('news_for', { p_owner: id, p_today: /^\d{4}-\d\d-\d\d$/.test(today) ? today : null });
    if (news.state !== 'send') return reply(news.state);
    const state = await send(news);
    if (state === 'sent') await ask('news_told', { p_owner: id, p_sign: news.sign });
    if (state === 'gone') { await ask('news_unreachable', { p_owner: id, p_push: news.token }); return reply('unreachable'); }
    return reply(state);
  } catch (e) {
    console.error(e instanceof Error ? e.message : 'unknown');
    return reply('failed', 500);
  }
});
