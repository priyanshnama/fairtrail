import { assert, assertEquals } from 'jsr:@std/assert@1';
import { type IssueDeps, issueRecord, type StoredCertificate } from './logic.ts';
import { importPrivateKey, importPublicKey, signText, verifyText } from '../_shared/record_signing.ts';

const FAMILY = '11111111-2222-4333-8444-555555555555';
const head = { seq: 7, hash: 'ab'.repeat(32), periodStartMicros: 1_780_000_000_000_000, periodEndMicros: 1_790_000_000_000_000 };

async function setup(over: Partial<IssueDeps> = {}) {
  const pair = (await crypto.subtle.generateKey({ name: 'Ed25519' }, true, ['sign', 'verify'])) as CryptoKeyPair;
  const priv = await importPrivateKey(await crypto.subtle.exportKey('jwk', pair.privateKey));
  const pub = await importPublicKey(await crypto.subtle.exportKey('jwk', pair.publicKey));
  const stored: StoredCertificate[] = [];
  const deps: IssueDeps = {
    userId: (a) => Promise.resolve(a === 'Bearer good' ? 'user-1' : null),
    isMember: (_u, f) => Promise.resolve(f === FAMILY),
    plan: () => Promise.resolve('pro'),
    head: () => Promise.resolve(head),
    sign: (t) => signText(priv, t),
    insert: (row) => {
      stored.push(row);
      return Promise.resolve();
    },
    keyId: 'k1',
    nowMicros: () => 1_790_000_100_000_000,
    newId: () => '6f1f0d2e-6b7c-4a0e-9d57-0c2a8f6f1c11',
    verifyBaseUrl: 'https://fairtrail.ganax.app',
    ...over,
  };
  return { deps, stored, pub };
}

const ask = (deps: IssueDeps, seq: unknown = 7, auth: string | null = 'Bearer good') =>
  issueRecord(deps, auth, { family_id: FAMILY, head_seq: seq });

Deno.test('a Pro family gets a certificate that verifies and is stored once', async () => {
  const { deps, stored, pub } = await setup();
  const r = await ask(deps);
  assertEquals(r.status, 200);
  const b = r.body as Record<string, string>;
  assertEquals(b.head_hash, head.hash);
  assertEquals(b.verify_url, `https://fairtrail.ganax.app/verify/?c=${b.id}#${head.hash}`);
  assert(await verifyText(pub, b.signed_string, b.signature));
  assertEquals(stored.length, 1);
  assertEquals(stored[0].issuedBy, 'user-1');
});

Deno.test('a trial family is treated like Pro', async () => {
  const { deps } = await setup({ plan: () => Promise.resolve('trial') });
  assertEquals((await ask(deps)).status, 200);
});

Deno.test('a free family is refused and nothing is stored', async () => {
  const { deps, stored } = await setup({ plan: () => Promise.resolve('free') });
  assertEquals((await ask(deps)).status, 402);
  assertEquals(stored.length, 0);
});

Deno.test('a stale head is refused so the app rebuilds against the new head', async () => {
  const { deps, stored } = await setup();
  const r = await ask(deps, 5);
  assertEquals(r.status, 409);
  assertEquals((r.body as { current_head_seq: number }).current_head_seq, 7);
  assertEquals(stored.length, 0);
});

Deno.test('callers who are signed out, not members, or send junk are refused', async () => {
  const { deps } = await setup();
  assertEquals((await ask(deps, 7, null)).status, 401);
  assertEquals((await issueRecord(deps, 'Bearer good', { family_id: 'nope', head_seq: 7 })).status, 400);
  assertEquals((await ask(deps, 0)).status, 400);
  assertEquals((await ask(deps, 'x')).status, 400);
  const other = await setup({ isMember: () => Promise.resolve(false) });
  assertEquals((await ask(other.deps)).status, 403);
});

Deno.test('a family with no events has nothing to certify', async () => {
  const { deps } = await setup({ head: () => Promise.resolve(null) });
  assertEquals((await ask(deps)).status, 404);
});
