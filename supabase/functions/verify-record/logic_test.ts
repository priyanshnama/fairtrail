import { assert, assertEquals } from 'jsr:@std/assert@1';
import { type StoredRow, verifyRecord } from './logic.ts';
import { signedString } from '../_shared/record_signing.ts';

const ID = '6f1f0d2e-6b7c-4a0e-9d57-0c2a8f6f1c11';
const row: StoredRow = {
  id: ID,
  family_id: '11111111-2222-4333-8444-555555555555',
  head_seq: 7,
  head_hash: 'ab'.repeat(32),
  period_start_micros: 1,
  period_end_micros: 2,
  issued_at_micros: 3,
  key_id: 'k1',
  signature: 'sig',
};
const deps = {
  certificate: (id: string) => Promise.resolve(id === ID ? row : null),
  eventsSince: (_f: string, seq: number) => Promise.resolve(seq === 7 ? 2 : 0),
  signedString: (r: StoredRow) =>
    signedString({
      id: r.id,
      headSeq: r.head_seq,
      headHash: r.head_hash,
      periodStartMicros: r.period_start_micros,
      periodEndMicros: r.period_end_micros,
      issuedAtMicros: r.issued_at_micros,
      keyId: r.key_id,
    }),
};

Deno.test('a known certificate returns its fields and how many events came after', async () => {
  const r = await verifyRecord(deps, ID);
  assertEquals(r.status, 200);
  const b = r.body as Record<string, unknown>;
  assertEquals(b.event_count, 7);
  assertEquals(b.events_added_since, 2);
  assertEquals(b.signature, 'sig');
  assert(String(b.signed_string).startsWith('fairtrail-record-v1|'));
});

Deno.test('the public response has no family id, names or amounts', async () => {
  const r = await verifyRecord(deps, ID);
  const keys = Object.keys(r.body as object);
  assert(!keys.includes('family_id'));
  assert(!JSON.stringify(r.body).includes(row.family_id as string));
});

Deno.test('unknown and malformed ids get the same not-found', async () => {
  const unknown = await verifyRecord(deps, '00000000-0000-4000-8000-000000000000');
  const malformed = await verifyRecord(deps, 'not-an-id');
  const missing = await verifyRecord(deps, undefined);
  assertEquals(unknown, { status: 404, body: { error: 'not_found' } });
  assertEquals(malformed, unknown);
  assertEquals(missing, unknown);
});

Deno.test('a database failure is an error, never a "not found"', async () => {
  const failing = { ...deps, certificate: () => Promise.reject(new Error('db down')) };
  let threw = false;
  try {
    await verifyRecord(failing, ID);
  } catch {
    threw = true;
  }
  assert(threw);
});

Deno.test('a certificate whose family was erased still verifies, with nothing added since', async () => {
  const erased = {
    ...deps,
    certificate: () => Promise.resolve({ ...row, family_id: null }),
    eventsSince: () => Promise.reject(new Error('must not be called')),
  };
  const r = await verifyRecord(erased, ID);
  assertEquals(r.status, 200);
  assertEquals((r.body as Record<string, unknown>).events_added_since, 0);
  assertEquals((r.body as Record<string, unknown>).signature, 'sig');
});
