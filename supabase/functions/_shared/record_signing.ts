// Signing for court records: Ed25519 over a fixed-format line (WebCrypto).
//
// The signed line binds the ledger fingerprint (head hash), its size, the
// covered period, the issue time and the key id. It never carries the family
// id, names or amounts. Layout is versioned so it can change later without
// breaking old certificates.

export const SIGNED_VERSION = 'fairtrail-record-v1';

export interface CertificateFields {
  id: string;
  headSeq: number;
  headHash: string;
  periodStartMicros: number;
  periodEndMicros: number;
  issuedAtMicros: number;
  keyId: string;
}

export function signedString(c: CertificateFields): string {
  return [
    SIGNED_VERSION,
    c.id,
    c.headSeq,
    c.headHash,
    c.periodStartMicros,
    c.periodEndMicros,
    c.issuedAtMicros,
    c.keyId,
  ].join('|');
}

const toB64u = (bytes: ArrayBuffer): string =>
  btoa(String.fromCharCode(...new Uint8Array(bytes)))
    .replace(/\+/g, '-')
    .replace(/\//g, '_')
    .replace(/=+$/, '');

const fromB64u = (s: string): Uint8Array<ArrayBuffer> => {
  const pad = '='.repeat((4 - (s.length % 4)) % 4);
  const bin = atob(s.replace(/-/g, '+').replace(/_/g, '/') + pad);
  const out = new Uint8Array(new ArrayBuffer(bin.length));
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
};

export function importPrivateKey(jwk: JsonWebKey): Promise<CryptoKey> {
  return crypto.subtle.importKey('jwk', jwk, { name: 'Ed25519' }, false, ['sign']);
}

export function importPublicKey(jwk: JsonWebKey): Promise<CryptoKey> {
  return crypto.subtle.importKey('jwk', jwk, { name: 'Ed25519' }, false, ['verify']);
}

export async function signText(key: CryptoKey, text: string): Promise<string> {
  const sig = await crypto.subtle.sign({ name: 'Ed25519' }, key, new TextEncoder().encode(text));
  return toB64u(sig);
}

export async function verifyText(key: CryptoKey, text: string, signature: string): Promise<boolean> {
  try {
    return await crypto.subtle.verify(
      { name: 'Ed25519' },
      key,
      fromB64u(signature),
      new TextEncoder().encode(text),
    );
  } catch {
    return false;
  }
}
