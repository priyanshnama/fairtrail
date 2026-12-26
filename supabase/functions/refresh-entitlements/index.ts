// Daily job: re-checks every stored subscription with Google Play so renewals,
// cancellations and expiries are reflected. Schedule it (Supabase cron or an
// external scheduler) with the header x-webhook-secret = WEBHOOK_SECRET.
import { createClient } from 'npm:@supabase/supabase-js@2';
import { fetchSubscription, googleAccessToken } from '../_shared/google_auth.ts';
import { mapSubscription, type PlaySubscription } from '../verify-purchase/play.ts';

const PACKAGE = 'dev.priyanshnama.fairtrail';
const admin = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!);

Deno.serve(async (req) => {
  if (req.headers.get('x-webhook-secret') !== Deno.env.get('WEBHOOK_SECRET')) {
    return new Response('forbidden', { status: 403 });
  }
  const sa = JSON.parse(Deno.env.get('PLAY_SERVICE_ACCOUNT') ?? '{}');
  const access = await googleAccessToken(sa, 'https://www.googleapis.com/auth/androidpublisher');

  // Anything not already expired more than a day ago can still change.
  const since = new Date(Date.now() - 86_400_000).toISOString();
  const { data: rows, error: readError } = await admin.from('family_entitlements')
    .select('purchase_token').or(`state.neq.expired,expires_at.gt.${since}`);
  if (readError) return new Response('could not read entitlements', { status: 500 });

  let updated = 0;
  let failed = 0;
  for (const { purchase_token } of rows ?? []) {
    try {
      const play = await fetchSubscription(access, PACKAGE, purchase_token);
      if (play.status !== 200) {
        failed++;
        continue;
      }
      const mapped = mapSubscription(play.body as PlaySubscription);
      if (!mapped) continue;
      const { error } = await admin.from('family_entitlements').update({
        state: mapped.state,
        expires_at: mapped.expiresAt,
        updated_at: new Date().toISOString(),
      }).eq('purchase_token', purchase_token);
      if (error) throw error;
      updated++;
    } catch (_) {
      failed++;
    }
  }
  return new Response(JSON.stringify({ updated, failed }), { headers: { 'content-type': 'application/json' } });
});
