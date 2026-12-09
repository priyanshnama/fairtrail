// Cloudflare Pages Function: POST /api/submit
// Stores one survey response + email. Needs a KV namespace bound as FAIRTRAIL.
const FIELDS = ['tracking', 'disagreement', 'paid_app', 'ex_use', 'price'];

export async function onRequestPost({ request, env }) {
  if (!env.FAIRTRAIL) return new Response('Storage not configured', { status: 503 });

  let data;
  try { data = await request.json(); } catch { return new Response('Bad JSON', { status: 400 }); }

  // Honeypot: bots fill the hidden field. Pretend success.
  if (data.company) return new Response(null, { status: 204 });

  const email = String(data.email || '').trim().toLowerCase().slice(0, 254);
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) return new Response('Bad email', { status: 400 });

  const record = { email, at: new Date().toISOString() };
  for (const f of FIELDS) record[f] = String(data[f] || '').slice(0, 1000);

  // One record per email: resubmitting overwrites rather than duplicates.
  await env.FAIRTRAIL.put('signup:' + email, JSON.stringify(record));

  for (const k of ['count:signup', 'count:survey_complete']) {
    const n = parseInt((await env.FAIRTRAIL.get(k)) || '0', 10) + 1;
    await env.FAIRTRAIL.put(k, String(n));
  }
  return new Response(null, { status: 204 });
}
