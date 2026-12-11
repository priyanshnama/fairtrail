// Generates the Ed25519 key pair used to sign record certificates.
//   deno run supabase/scripts/gen_record_key.ts k1
// Prints the PRIVATE key (secret RECORD_SIGNING_KEY: store it in a password manager
// and set it with `supabase secrets set`; never commit it) and the PUBLIC key
// entry to add to landing/keys/record-keys.json.
const keyId = Deno.args[0] ?? 'k1';
const pair = (await crypto.subtle.generateKey({ name: 'Ed25519' }, true, ['sign', 'verify'])) as CryptoKeyPair;
const priv = await crypto.subtle.exportKey('jwk', pair.privateKey);
const pub = await crypto.subtle.exportKey('jwk', pair.publicKey);
console.log(`RECORD_KEY_ID=${keyId}\n`);
console.log(`RECORD_SIGNING_KEY (secret, back it up):\n${JSON.stringify(priv)}\n`);
console.log(`Public entry for landing/keys/record-keys.json:\n"${keyId}": ${JSON.stringify({ kty: pub.kty, crv: pub.crv, x: pub.x })}`);
