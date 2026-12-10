// Sends one push through FCM for a notification_outbox row.
// Invoked by a Supabase Database Webhook (INSERT on notification_outbox).
// Secrets (set by hand, never committed): FCM_SERVICE_ACCOUNT (service account
// JSON), WEBHOOK_SECRET. SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY are
// provided by the platform.
import { createClient } from 'npm:@supabase/supabase-js@2';
import { buildMessage, type OutboxRow } from './message.ts';

const supabase = createClient(
  Deno.env.get('SUPABASE_URL')!,
  Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!,
);
const sa = JSON.parse(Deno.env.get('FCM_SERVICE_ACCOUNT') ?? '{}');

const b64url = (b: ArrayBuffer | string) =>
  btoa(typeof b === 'string' ? b : String.fromCharCode(...new Uint8Array(b)))
    .replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');

async function accessToken(): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  const head = b64url(JSON.stringify({ alg: 'RS256', typ: 'JWT' }));
  const claims = b64url(JSON.stringify({
    iss: sa.client_email,
    scope: 'https://www.googleapis.com/auth/firebase.messaging',
    aud: 'https://oauth2.googleapis.com/token',
    iat: now,
    exp: now + 3600,
  }));
  const pem = (sa.private_key as string).replace(/-----[^-]+-----|\s/g, '');
  const key = await crypto.subtle.importKey(
    'pkcs8',
    Uint8Array.from(atob(pem), (c) => c.charCodeAt(0)),
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  const sig = await crypto.subtle.sign('RSASSA-PKCS1-v1_5', key, new TextEncoder().encode(`${head}.${claims}`));
  const res = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'content-type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion: `${head}.${claims}.${b64url(sig)}`,
    }),
  });
  if (!res.ok) throw new Error(`token exchange failed: ${res.status}`);
  return (await res.json()).access_token;
}

Deno.serve(async (req) => {
  if (req.headers.get('x-webhook-secret') !== Deno.env.get('WEBHOOK_SECRET')) {
    return new Response('forbidden', { status: 403 });
  }
  const { record } = await req.json();
  const row = record as OutboxRow;
  if (!row?.recipient_id) return new Response('ignored');

  const { data: tokens } = await supabase
    .from('device_tokens').select('token').eq('user_id', row.recipient_id);
  if (!tokens?.length) return new Response('no tokens');

  const msg = buildMessage(row);
  const bearer = await accessToken();
  for (const { token } of tokens) {
    const res = await fetch(`https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`, {
      method: 'POST',
      headers: { authorization: `Bearer ${bearer}`, 'content-type': 'application/json' },
      body: JSON.stringify({
        message: {
          token,
          notification: { title: msg.title, body: msg.body },
          data: msg.data,
          android: { priority: 'HIGH' },
        },
      }),
    });
    if (res.status === 404 || res.status === 400) {
      // Token no longer valid (app uninstalled or token rotated).
      await supabase.from('device_tokens').delete().eq('token', token);
    }
  }
  await supabase.from('notification_outbox')
    .update({ sent_at: new Date().toISOString() }).eq('id', row.id);
  return new Response('sent');
});
