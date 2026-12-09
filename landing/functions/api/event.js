// Cloudflare Pages Function: POST /api/event
// Counts anonymous events (view, cta_click, price_click:<plan>, survey_start).
// Needs a KV namespace bound as FAIRTRAIL.
const ALLOWED = new Set(['view', 'cta_click', 'price_click', 'survey_start']);
const PLANS = new Set(['free', 'single', 'pro']);

export async function onRequestPost({ request, env }) {
  if (!env.FAIRTRAIL) return new Response(null, { status: 204 });
  let data;
  try { data = await request.json(); } catch { return new Response(null, { status: 400 }); }
  if (!ALLOWED.has(data.event)) return new Response(null, { status: 400 });

  let key = 'count:' + data.event;
  if (data.event === 'price_click' && PLANS.has(data.detail)) key += ':' + data.detail;

  // Simple counter; fine at early-validation traffic levels.
  const n = parseInt((await env.FAIRTRAIL.get(key)) || '0', 10) + 1;
  await env.FAIRTRAIL.put(key, String(n));
  return new Response(null, { status: 204 });
}
