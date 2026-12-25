// Public lookup behind the verification page. Returns what the page needs to
// check a certificate; never the family id, names or amounts.
import { isUuid, type Reply, reply } from '../_shared/http.ts';

export interface StoredRow {
  id: string;
  /** Null once the family was erased (account deletion); the certificate stays. */
  family_id: string | null;
  head_seq: number;
  head_hash: string;
  period_start_micros: number;
  period_end_micros: number;
  issued_at_micros: number;
  key_id: string;
  signature: string;
}

export interface VerifyDeps {
  certificate(id: string): Promise<StoredRow | null>;
  /** Events added to the family's ledger after the certified head. */
  eventsSince(familyId: string, headSeq: number): Promise<number>;
  signedString(row: StoredRow): string;
}

const notFound = () => reply(404, { error: 'not_found' });

export async function verifyRecord(deps: VerifyDeps, id: unknown): Promise<Reply> {
  // Malformed and unknown ids get the same answer.
  if (!isUuid(id)) return notFound();
  const row = await deps.certificate(id.toLowerCase());
  if (!row) return notFound();

  return reply(200, {
    id: row.id,
    head_seq: row.head_seq,
    head_hash: row.head_hash,
    event_count: row.head_seq,
    period_start_micros: row.period_start_micros,
    period_end_micros: row.period_end_micros,
    issued_at_micros: row.issued_at_micros,
    key_id: row.key_id,
    signed_string: deps.signedString(row),
    signature: row.signature,
    // An erased family has no ledger left to compare against.
    events_added_since: row.family_id == null ? 0 : await deps.eventsSince(row.family_id, row.head_seq),
  });
}
