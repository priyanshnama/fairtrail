// Issues a signed record certificate (Pro or trial families only).
// Secrets (set by hand, never committed): RECORD_SIGNING_KEY (Ed25519 private
// key as JWK JSON), RECORD_KEY_ID, PUBLIC_SITE_URL (default https://fairtrail.ganax.app).
// SUPABASE_URL, SUPABASE_ANON_KEY and SUPABASE_SERVICE_ROLE_KEY come from the platform.
import { createClient } from 'npm:@supabase/supabase-js@2';
import { cors, json } from '../_shared/http.ts';
import { importPrivateKey, signText } from '../_shared/record_signing.ts';
import { type IssueDeps, issueRecord } from './logic.ts';

const url = Deno.env.get('SUPABASE_URL')!;
const admin = createClient(url, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!);
const keyPromise = importPrivateKey(JSON.parse(Deno.env.get('RECORD_SIGNING_KEY') ?? '{}'));

const deps: IssueDeps = {
  async userId(authorization) {
    if (!authorization) return null;
    const client = createClient(url, Deno.env.get('SUPABASE_ANON_KEY')!, {
      global: { headers: { Authorization: authorization } },
    });
    const { data } = await client.auth.getUser();
    return data.user?.id ?? null;
  },
  async isMember(userId, familyId) {
    const { data, error } = await admin.from('family_members').select('user_id')
      .eq('family_id', familyId).eq('user_id', userId).maybeSingle();
    if (error) throw error;
    return data != null;
  },
  async plan(familyId) {
    const { data, error } = await admin.rpc('plan_status', { fid: familyId, as_of: new Date().toISOString() });
    if (error) throw error;
    return data.plan;
  },
  async head(familyId) {
    const { data, error } = await admin.rpc('record_head', { fid: familyId });
    if (error) throw error;
    if (!data) return null;
    return {
      seq: Number(data.seq),
      hash: data.hash,
      periodStartMicros: Number(data.period_start_micros),
      periodEndMicros: Number(data.period_end_micros),
    };
  },
  async sign(text) {
    return signText(await keyPromise, text);
  },
  async insert(c) {
    const { error } = await admin.from('record_certificates').insert({
      id: c.id,
      family_id: c.familyId,
      head_seq: c.headSeq,
      head_hash: c.headHash,
      period_start_micros: c.periodStartMicros,
      period_end_micros: c.periodEndMicros,
      issued_at_micros: c.issuedAtMicros,
      key_id: c.keyId,
      signature: c.signature,
      issued_by: c.issuedBy,
    });
    if (error) throw error;
  },
  keyId: Deno.env.get('RECORD_KEY_ID') ?? 'k1',
  nowMicros: () => Date.now() * 1000,
  newId: () => crypto.randomUUID(),
  verifyBaseUrl: Deno.env.get('PUBLIC_SITE_URL') ?? 'https://fairtrail.ganax.app',
};

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response(null, { headers: cors });
  if (req.method !== 'POST') return json(405, { error: 'method_not_allowed' });
  try {
    const body = await req.json().catch(() => ({}));
    const r = await issueRecord(deps, req.headers.get('authorization'), body);
    return json(r.status, r.body);
  } catch (_) {
    return json(500, { error: 'server_error' });
  }
});
