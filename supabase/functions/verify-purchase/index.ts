// A member sends the Play purchase token after buying Pro; we check it with
// Google, then store the result for the family. Pro is granted only from this
// verified record, never from what the app claims.
// Secrets (set by hand): PLAY_SERVICE_ACCOUNT (JSON). Package: app.priyanshnama.fairtrail.
import { createClient } from 'npm:@supabase/supabase-js@2';
import { cors, isUuid, json } from '../_shared/http.ts';
import { fetchSubscription, googleAccessToken } from '../_shared/google_auth.ts';
import { mapSubscription, type PlaySubscription } from './play.ts';

const PACKAGE = 'app.priyanshnama.fairtrail';
const url = Deno.env.get('SUPABASE_URL')!;
const admin = createClient(url, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!);

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response(null, { headers: cors });
  if (req.method !== 'POST') return json(405, { error: 'method_not_allowed' });
  try {
    const authorization = req.headers.get('authorization');
    const user = authorization
      ? (await createClient(url, Deno.env.get('SUPABASE_ANON_KEY')!, {
        global: { headers: { Authorization: authorization } },
      }).auth.getUser()).data.user
      : null;
    if (!user) return json(401, { error: 'unauthorized' });

    const { family_id, purchase_token } = await req.json().catch(() => ({}));
    if (!isUuid(family_id) || typeof purchase_token !== 'string' || purchase_token.length < 10) {
      return json(400, { error: 'invalid_request' });
    }
    const { data: member, error: memberError } = await admin.from('family_members').select('user_id')
      .eq('family_id', family_id).eq('user_id', user.id).maybeSingle();
    if (memberError) throw memberError;
    if (!member) return json(403, { error: 'not_a_member' });

    // A token already tied to another family is never re-assigned.
    const { data: existing, error: existingError } = await admin.from('family_entitlements').select('family_id')
      .eq('purchase_token', purchase_token).maybeSingle();
    if (existingError) throw existingError;
    if (existing && existing.family_id !== family_id) return json(409, { error: 'token_in_use' });

    const sa = JSON.parse(Deno.env.get('PLAY_SERVICE_ACCOUNT') ?? '{}');
    const access = await googleAccessToken(sa, 'https://www.googleapis.com/auth/androidpublisher');
    const play = await fetchSubscription(access, PACKAGE, purchase_token);
    if (play.status === 404 || play.status === 400) return json(422, { error: 'purchase_not_found' });
    if (play.status !== 200) return json(502, { error: 'play_unavailable' });

    const mapped = mapSubscription(play.body as PlaySubscription);
    if (!mapped) return json(422, { error: 'not_a_pro_subscription' });

    const { error } = await admin.from('family_entitlements').upsert({
      family_id,
      purchase_token,
      product_id: mapped.productId,
      state: mapped.state,
      expires_at: mapped.expiresAt,
      purchased_by: user.id,
      updated_at: new Date().toISOString(),
    }, { onConflict: 'purchase_token' });
    if (error) throw error;

    const { data: plan } = await admin.rpc('plan_status', { fid: family_id, as_of: new Date().toISOString() });
    return json(200, { state: mapped.state, plan });
  } catch (_) {
    return json(500, { error: 'server_error' });
  }
});
