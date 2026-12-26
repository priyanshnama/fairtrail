// Issues a signed certificate for a family's ledger head. All I/O comes in
// through `deps` so the rules can be tested without a database or a key store.
import { isUuid, type Reply, reply } from '../_shared/http.ts';
import { signedString } from '../_shared/record_signing.ts';

export interface Head {
  seq: number;
  hash: string;
  periodStartMicros: number;
  periodEndMicros: number;
}

export interface IssueDeps {
  /** User id behind the bearer token, or null when it is not valid. */
  userId(authorization: string | null): Promise<string | null>;
  isMember(userId: string, familyId: string): Promise<boolean>;
  plan(familyId: string): Promise<'free' | 'trial' | 'pro'>;
  head(familyId: string): Promise<Head | null>;
  sign(text: string): Promise<string>;
  insert(row: StoredCertificate): Promise<void>;
  keyId: string;
  nowMicros(): number;
  newId(): string;
  verifyBaseUrl: string;
}

export interface StoredCertificate {
  id: string;
  familyId: string;
  headSeq: number;
  headHash: string;
  periodStartMicros: number;
  periodEndMicros: number;
  issuedAtMicros: number;
  keyId: string;
  signature: string;
  issuedBy: string;
}

export async function issueRecord(
  deps: IssueDeps,
  authorization: string | null,
  body: { family_id?: unknown; head_seq?: unknown },
): Promise<Reply> {
  const user = await deps.userId(authorization);
  if (!user) return reply(401, { error: 'unauthorized' });

  const familyId = body.family_id;
  const headSeq = body.head_seq;
  if (!isUuid(familyId) || !Number.isInteger(headSeq) || (headSeq as number) < 1) {
    return reply(400, { error: 'invalid_request' });
  }
  if (!(await deps.isMember(user, familyId))) return reply(403, { error: 'not_a_member' });
  if ((await deps.plan(familyId)) === 'free') return reply(402, { error: 'plan_required' });

  const head = await deps.head(familyId);
  if (!head) return reply(404, { error: 'no_events' });
  // Only the current head is certified, so a truncated record cannot be signed.
  if (head.seq !== headSeq) {
    // Sequence numbers only: enough to see which side is behind.
    console.warn(`issue-record stale head: asked ${JSON.stringify(headSeq)}, current ${JSON.stringify(head.seq)}`);
    return reply(409, { error: 'stale_head', current_head_seq: head.seq });
  }

  const cert = {
    id: deps.newId(),
    headSeq: head.seq,
    headHash: head.hash,
    periodStartMicros: head.periodStartMicros,
    periodEndMicros: head.periodEndMicros,
    issuedAtMicros: deps.nowMicros(),
    keyId: deps.keyId,
  };
  const text = signedString(cert);
  const signature = await deps.sign(text);
  await deps.insert({ ...cert, familyId, signature, issuedBy: user });

  return reply(200, {
    id: cert.id,
    head_seq: cert.headSeq,
    head_hash: cert.headHash,
    period_start_micros: cert.periodStartMicros,
    period_end_micros: cert.periodEndMicros,
    issued_at_micros: cert.issuedAtMicros,
    key_id: cert.keyId,
    signed_string: text,
    signature,
    verify_url: `${deps.verifyBaseUrl}/verify/?c=${cert.id}#${cert.headHash}`,
  });
}
