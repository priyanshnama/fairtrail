# Full history search: plan

Goal: search and filter the family's whole expense history on-device. Listed as a Pro benefit in `docs/FEATURES.md` ("Later").

## Decisions

**Pure Dart over the folded state.** V1 is online-only and `ledgerStateProvider` already folds all events client-side, so search is a pure function over `List<Expense>` in `domain/services/expense_search.dart`. No SQL, no new table, no ledger change (append-only rule untouched; read only).

**Matching.**
- Query is split on whitespace; every token must match (AND), case-insensitive.
- A token matches one *version's* searchable text: description, category label and wire value, child name, and the amount as plain ("12.50"), grouped ("1,250.50") and symbol ("$12.50") text.
- An expense matches if any version satisfies all tokens. The current version is tried first, so a result is "earlier-value only" only when the current values do not match. That result carries `matchedVersion` and `viaEarlierVersion`, so the UI can say "Matched an earlier value ($12.00); corrected".
- Structured filters (child, category, date range, status, payer) apply to the expense's *current* values and status. Rationale: filters answer "what does the ledger say now"; only free text reaches into history.
- Results keep newest-logged first, like home.

**Filters.** child (id), category (wire), statuses (set; empty = any), date range inclusive (UTC date), payer (user id; UI offers "Paid by me" / "Paid by other parent").

**Gating: free for now, one switch.** `features/search/application/search_access.dart` exposes `canSearchHistoryProvider` (`Provider<bool>`), returning `true`. To make it Pro, change that one body to `ref.watch(billingControllerProvider).entitlement.isPro` (billing feature owns entitlement). `SearchPage` shows a locked state with an "Unlock" button to `/paywall` when it is false (tested with an override). Logging, receipts, balance, approve, dispute and the home list stay free regardless.

**UI.** Search icon in the home app bar (one additive line + one import) pushes `/search`. `SearchPage` (features/search/presentation): text field, filter chip rows (new `FilterChipRow` molecule in the design system, plain values and callbacks), result list using the existing `ExpenseRow` (subtitle gets an extra "Earlier value matched" line), empty states (no expenses yet / nothing matches, with "Clear filters"). Ephemeral filter state lives in the page; the pure logic is in domain.

**Wording.** No "court" claims.

## Files
- `app/lib/domain/services/expense_search.dart` + `test/domain/expense_search_test.dart`
- `app/lib/core/design_system/molecules/filter_chip_row.dart`
- `app/lib/features/search/application/search_access.dart`
- `app/lib/features/search/presentation/search_page.dart` + `test/features/search/search_page_test.dart`
- small edits: `home_page.dart` (action), `app_router.dart` (route), `docs/FEATURES.md` (tick)

## Tests
Domain: empty query, token AND, description/category/child/amount forms, old amount via correction (flag), current wins over old, each filter, combined, date inclusivity, ordering. Widget/app-flow: home -> search, type text, chips narrow, old amount shows "corrected" note, empty states, locked state via override.
