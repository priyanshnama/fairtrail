// Builds the notification text. Deliberately knows nothing but the kind and
// whether a dispute reason was given: no amounts, names or free text, and no
// legal claims. Keep in step with docs/plans/2026-12-10-notifications.md.

export type OutboxKind = 'expense_created' | 'approved' | 'disputed' | 'marked_paid';

export interface OutboxRow {
  id: string;
  recipient_id: string;
  expense_id: string;
  kind: OutboxKind;
  has_reason: boolean;
}

export function buildMessage(row: OutboxRow): { title: string; body: string; data: Record<string, string> } {
  const body = {
    expense_created: 'New expense logged.',
    approved: 'An expense was approved.',
    disputed: row.has_reason
      ? 'An expense was disputed. A reason was given.'
      : 'An expense was disputed.',
    marked_paid: 'An expense was marked paid.',
  }[row.kind];
  return {
    title: 'Fairtrail',
    body,
    data: { expense_id: row.expense_id, kind: row.kind },
  };
}
