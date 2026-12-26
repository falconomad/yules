// Wakes his phone shortly before his morning message, without a word, so that it can fetch today's. A clock in the database calls it every
// 15 minutes with the secret MORNING_KEY (see the README). The secrets for the pushes are the same as in tell-partner.
import { ask, env, send } from '../_shared/push.ts';

type Phone = { kind: string; token: string; owner: string };

Deno.serve(async (req) => {
  const key = env('MORNING_KEY');
  if (req.method !== 'POST' || key.length < 32 || req.headers.get('x-morning-key') !== key) return new Response('no', { status: 401 });
  try {
    const phones: Phone[] = await ask('mornings', {}), count: Record<string, number> = {};
    // A few at a time, and one phone that fails doesn't stop the others.
    for (let i = 0; i < phones.length; i += 20) {
      await Promise.all(phones.slice(i, i + 20).map(async ({ kind, token, owner }) => {
        const state = await send({ kind, token }).catch(() => 'failed');
        if (state === 'gone') await ask('news_unreachable', { p_owner: owner, p_push: token }).catch(() => {});
        count[state] = (count[state] ?? 0) + 1;
      }));
    }
    return Response.json(count);
  } catch (e) {
    console.error(e instanceof Error ? e.message : 'unknown');
    return new Response('failed', { status: 500 });
  }
});
