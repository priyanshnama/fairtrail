import { assert, assertEquals } from 'jsr:@std/assert@1';
import {
  type CertificateFields,
  importPrivateKey,
  importPublicKey,
  signedString,
  signText,
  verifyText,
} from './record_signing.ts';

const cert: CertificateFields = {
  id: '6f1f0d2e-6b7c-4a0e-9d57-0c2a8f6f1c11',
  headSeq: 42,
  headHash: 'ab'.repeat(32),
  periodStartMicros: 1_780_000_000_000_000,
  periodEndMicros: 1_790_000_000_000_000,
  issuedAtMicros: 1_790_000_100_000_000,
  keyId: 'k1',
};

async function keyPair() {
  const pair = (await crypto.subtle.generateKey({ name: 'Ed25519' }, true, ['sign', 'verify'])) as CryptoKeyPair;
  const priv = await importPrivateKey(await crypto.subtle.exportKey('jwk', pair.privateKey));
  const pub = await importPublicKey(await crypto.subtle.exportKey('jwk', pair.publicKey));
  return { priv, pub };
}

Deno.test('signed line has a fixed layout and no identity fields', () => {
  assertEquals(
    signedString(cert),
    `fairtrail-record-v1|${cert.id}|42|${cert.headHash}|1780000000000000|1790000000000000|1790000100000000|k1`,
  );
});

Deno.test('a signature verifies with the matching public key', async () => {
  const { priv, pub } = await keyPair();
  const sig = await signText(priv, signedString(cert));
  assert(await verifyText(pub, signedString(cert), sig));
});

Deno.test('changing any signed field breaks the signature', async () => {
  const { priv, pub } = await keyPair();
  const sig = await signText(priv, signedString(cert));
  const changed: CertificateFields[] = [
    { ...cert, id: '00000000-0000-4000-8000-000000000000' },
    { ...cert, headSeq: 43 },
    { ...cert, headHash: 'cd'.repeat(32) },
    { ...cert, periodStartMicros: cert.periodStartMicros + 1 },
    { ...cert, periodEndMicros: cert.periodEndMicros + 1 },
    { ...cert, issuedAtMicros: cert.issuedAtMicros + 1 },
    { ...cert, keyId: 'k2' },
  ];
  for (const c of changed) assert(!(await verifyText(pub, signedString(c), sig)), JSON.stringify(c));
});

Deno.test('another key does not verify, and garbage does not throw', async () => {
  const a = await keyPair();
  const b = await keyPair();
  const sig = await signText(a.priv, signedString(cert));
  assert(!(await verifyText(b.pub, signedString(cert), sig)));
  assert(!(await verifyText(a.pub, signedString(cert), '%%%not-base64%%%')));
});
