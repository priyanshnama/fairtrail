import { assertEquals, assert } from 'jsr:@std/assert@1';
import { buildMessage } from './message.ts';

const base = { id: 'o', recipient_id: 'r', expense_id: 'e' };

Deno.test('dispute text says a reason was given, not what it was', () => {
  const m = buildMessage({ ...base, kind: 'disputed', has_reason: true });
  assertEquals(m.body, 'An expense was disputed. A reason was given.');
});

Deno.test('every kind avoids money and legal wording', () => {
  for (const kind of ['expense_created', 'approved', 'disputed', 'marked_paid'] as const) {
    const m = buildMessage({ ...base, kind, has_reason: false });
    assert(!/[$€£\d]|court|admissible/i.test(m.body));
    assertEquals(m.data.expense_id, 'e');
  }
});
