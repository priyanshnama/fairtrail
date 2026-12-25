// Public (verify_jwt = false in supabase/config.toml): returns what the
// verification page needs to check a certificate. No secrets beyond the
// platform-provided ones.
import { createClient } from 'npm:@supabase/supabase-js@2';
import { cors, json } from '../_shared/http.ts';
import { signedString } from '../_shared/record_signing.ts';
import { type StoredRow, verifyRecord } from './logic.ts';

const admin = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!);

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response(null, { headers: cors });
  const id = new URL(req.url).searchParams.get('id');
  try {
    const r = await verifyRecord({
      async certificate(cid) {
        // A database error must surface as 500, never as "not found": the page
        // tells people a missing certificate may mean the record is not genuine.
        const { data, error } = await admin.from('record_certificates').select('*').eq('id', cid).maybeSingle();
        if (error) throw error;
        return (data as StoredRow | null) ?? null;
      },
      async eventsSince(familyId, headSeq) {
        const { count, error } = await admin.from('events').select('id', { count: 'exact', head: true })
          .eq('family_id', familyId).gt('seq', headSeq);
        if (error) throw error;
        return count ?? 0;
      },
      signedString: (r) =>
        signedString({
          id: r.id,
          headSeq: Number(r.head_seq),
          headHash: r.head_hash,
          periodStartMicros: Number(r.period_start_micros),
          periodEndMicros: Number(r.period_end_micros),
          issuedAtMicros: Number(r.issued_at_micros),
          keyId: r.key_id,
        }),
    }, id);
    return json(r.status, r.body);
  } catch (_) {
    return json(500, { error: 'server_error' });
  }
});
