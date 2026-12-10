# Plan: Permanent history (FEATURES.md section 3)

## Scope
Expense detail page, correction flow, generic `appendEvent`. No approve/dispute/paid actions.

## Decisions
- `LedgerRepository.appendEvent({familyId, actorId, type, refEventId, payload, receipt})`; `addExpense` delegates to it. Only `data/` talks to Supabase; ledger stays insert-only.
- A correction without a new photo keeps the current receipt: the fold carries `receiptPath` forward (domain change, tested). Removing a receipt is not supported (append-only spirit).
- Pure-Dart `changedFields(before, after)` in `domain/services/version_diff.dart` drives the "what changed" lines in the trail.
- Design system: `EventTrail` organism + `EventTrailTile` molecule take plain strings/callbacks (no providers).
- `AddExpensePage` gains optional `correcting` expense: prefilled form, submit appends `expense_corrected` with `ref_event_id` = expense id. Routes: `/expenses/:id` (detail), `/expenses/:id/correct`; `/expenses/new` stays first.
- Receipt dialog moves from home to detail page; home row always taps through to detail.
- Correct button only for the payer while status != paid (mirrors fold rules; fold still enforces).

## Tests
- Domain: fold carries receipt forward; version diff.
- Widget: detail shows values, trail with You/Other parent + timestamps, original version kept; correction flow appends a linked event and the trail grows; no correct button for non-payer.
- Fake repo extended with `appendEvent`.
