// Recomputes a Fairtrail hash chain from the "hash input" lines printed in the
// PDF's verification appendix. Third copy of the hash recipe (the others: the
// Postgres trigger and app/lib/domain/events/hash_chain.dart); all three are
// pinned by vector.json.
//
// A line is the exact text that gets hashed:
//   prev_hash|seq|id|family_id|type|actor_id|ref_event_id|created_at_micros|payload
// In the PDF a long line is split in pieces; every piece but the last ends with
// one backslash, which is removed and the next piece appended. (A hash input
// always ends with `}`, so the last piece never carries the marker.)
// Result: the chain is intact when every line's seq counts 1..n, every prev_hash
// equals the previous line's computed hash, and the first prev_hash is 64 zeros.

export const GENESIS = '0'.repeat(64);

async function sha256Hex(text) {
  const buf = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(text));
  return [...new Uint8Array(buf)].map((b) => b.toString(16).padStart(2, '0')).join('');
}

/** @returns {Promise<{ok: boolean, count: number, headHash: string|null, brokenAtLine: number|null, reason: string|null}>} */
export function joinContinuations(lines) {
  const out = [];
  let open = '';
  for (const raw of lines) {
    const line = raw.replace(/\r$/, '');
    if (line.endsWith('\\')) {
      open += line.slice(0, -1);
    } else if (open !== '') {
      out.push(open + line);
      open = '';
    } else if (line.trim() !== '') {
      out.push(line);
    }
  }
  if (open !== '') out.push(open);
  return out;
}

export async function recomputeChain(lines) {
  const clean = joinContinuations(lines);
  let previous = GENESIS;
  for (let i = 0; i < clean.length; i++) {
    const parts = clean[i].split('|');
    const bad = (reason) => ({ ok: false, count: clean.length, headHash: null, brokenAtLine: i + 1, reason });
    if (parts.length < 9) return bad('line is not a hash input');
    if (parts[0] !== previous) return bad('previous hash does not match the line before it');
    if (parts[1] !== String(i + 1)) return bad(`expected sequence ${i + 1}`);
    previous = await sha256Hex(clean[i]);
  }
  return { ok: true, count: clean.length, headHash: previous, brokenAtLine: null, reason: null };
}
