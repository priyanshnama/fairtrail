// Run: node --test landing/verify/recompute.test.mjs
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import { GENESIS, recomputeChain } from './recompute.js';

const vector = JSON.parse(readFileSync(new URL('./vector.json', import.meta.url), 'utf8'));
const lines = vector.events.map((e) => e.input);

test('matches the hashes Postgres produced', async () => {
  assert.equal(GENESIS, vector.genesis);
  const one = await recomputeChain(lines.slice(0, 1));
  assert.equal(one.headHash, vector.events[0].hash);
  const two = await recomputeChain(lines);
  assert.deepEqual([two.ok, two.count, two.headHash], [true, 2, vector.events[1].hash]);
});

test('a changed payload changes the head hash', async () => {
  const r = await recomputeChain([lines[0].replace('5000', '1')]);
  assert.notEqual(r.headHash, vector.events[0].hash);
});

test('a removed, reordered or edited-link line is reported', async () => {
  assert.equal((await recomputeChain([lines[1]])).brokenAtLine, 1); // first event missing
  assert.equal((await recomputeChain([lines[1], lines[0]])).ok, false);
  const relinked = lines[1].replace('fe76c67f', '00000000');
  assert.equal((await recomputeChain([lines[0], relinked])).brokenAtLine, 2);
  assert.equal((await recomputeChain(['not a line'])).ok, false);
});

test('blank lines and CRLF are ignored', async () => {
  const r = await recomputeChain([lines[0] + '\r', '', lines[1] + '\r', '']);
  assert.equal(r.ok, true);
});

test('lines split with a trailing backslash are joined back exactly', async () => {
  const split = [];
  for (const input of lines) {
    for (let i = 0; i < input.length; i += 40) {
      const end = Math.min(i + 40, input.length);
      split.push(input.slice(i, end) + (end < input.length ? '\\' : ''));
    }
  }
  const r = await recomputeChain(split);
  assert.equal(r.ok, true);
  assert.equal(r.headHash, vector.events[1].hash);
});

test('a payload that itself ends a piece with a backslash survives', async () => {
  // Piece ends with an escaped quote inside JSON; the marker is added after it.
  const input = lines[0].replace('"school"', '"sch\\\\ool"');
  const split = [input.slice(0, 120) + '\\', input.slice(120)];
  const r = await recomputeChain(split);
  assert.equal(r.ok, true);
});
