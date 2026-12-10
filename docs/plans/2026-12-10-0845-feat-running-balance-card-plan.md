---
title: Running Balance Card - Plan
type: feat
date: 2026-12-10
artifact_contract: ce-unified-plan/v1
product_contract_source: ce-plan-bootstrap
execution: code
---

# Running Balance Card - Plan

## Goal Capsule

- **Objective:** A parent opening Fairtrail sees at a glance who owes whom and how much, in each currency, and the figure stays correct as expenses are logged.
- **Means:** Derive the figure from the folded ledger on every read (KTD1) and show it as a card at the top of home (KTD4).
- **Authority:** `CLAUDE.md` hard rules, then `docs/FEATURES.md` section 4, then this plan.
- **Stop conditions:** Stop and ask before adding any stored balance, any new event type, or any scope from FEATURES.md "Later".
- **Execution profile:** Code. Test-first for the domain mapping; widget and app-flow tests follow the UI.
- **Finish and ship:** The implementing session commits on its worktree branch. Merge is left to the user.

## Product Contract

### Summary

Home shows a balance card. For each currency it states either "Other parent owes you X", "You owe the other parent X", or "All settled in <currency>". Amounts in dispute appear as a separate figure and are not counted.

### Problem Frame

Co-parents split child costs by an agreed percentage and lose track of the running total. FEATURES.md section 4 asks for who owes whom, calculated from the agreed split, updating as expenses are logged. The other parent may never join, so the card must read sensibly with one member.

### Requirements

**Balance meaning**
- R1. The balance is derived by folding the ledger and is never stored.
- R2. Amounts are grouped per currency; currencies are never summed or converted.
- R3. Disputed expenses are excluded from the balance and shown as a separate disputed figure per currency.
- R4. Paid expenses are excluded; expenses paid by either parent net against each other. Recording payments between parents is out of scope.

**Presentation**
- R5. The card is worded from the signed-in parent's point of view.
- R6. In solo mode the card reads "Other parent owes you X".
- R7. The card updates when an expense is added, without a manual refresh.
- R8. Wording never claims "court-approved" or "admissible".
- R9. The card is hidden when there are no expenses, while loading or on error, and while the signed-in user id is unknown.

### Acceptance Examples

- AE1. **Covers R5, R6.** Given a solo parent at a 60/40 split who logs $25.50, then the card says "Other parent owes you $10.20".
- AE2. **Covers R7.** Given AE1, when the parent logs another $25.50, then the card says "Other parent owes you $20.40".
- AE3. **Covers R3.** Given only a disputed $3.00 share in USD, then the card says "All settled in USD" and "$3.00 disputed, not counted yet".
- AE4. **Covers R2, R5.** Given USD owed to the viewer and EUR owed by the viewer, then two lines show, one per currency, each in its own direction.

### Scope Boundaries

**Deferred to Follow-Up Work**
- The approve, dispute and mark-paid UI actions (FEATURES.md sections 3 and 5). The card already reads the disputed and paid statuses the ledger folds.
- A balance breakdown or drill-down screen.

**Outside this feature**
- Stored or cached balances, offline sync, settle-up payments between parents.

## Planning Contract

### Key Technical Decisions

- KTD1. **Reuse `computeBalances`** in `app/lib/domain/services/balance_calculator.dart` rather than recompute. It already implements R1 to R4. Governs R1, R3, R4.
- KTD2. **Viewer-relative mapping is a separate pure function**, `summarizeBalances(balances, myUserId)` in `app/lib/domain/services/balance_summary.dart`. The creditor is the parent owed money; creditor equal to the viewer means owed to you, any other creditor means you owe, none means settled. In solo use the lone payer is the creditor, so no second member is needed. Governs R5, R6.
- KTD3. **Layering follows the repo.** A Riverpod provider in `features/balance/application` combines `ledgerStateProvider` and `authUserIdProvider`; `features/balance/presentation` formats money with `formatMinor`; the `BalanceCard` organism in `core/design_system/organisms` takes plain strings and a tone enum and imports neither domain nor features. Governs R7, R9.
- KTD4. **Home integration is one import and one widget line**, placing the card above the expense list, in `app/lib/features/home/presentation/home_page.dart`, to keep merges with sibling sessions trivial.
- KTD5. **Settled lines say the currency** ("All settled in USD") so multi-currency settled lines are distinguishable. Governs R2.

### Sequencing

U1 (mapping) first, then U2 (provider) and U3 (card) which are independent, then U4 (wiring and flow test).

## Implementation Units

### U1. Viewer-relative balance summary

- **Goal:** Map `List<Balance>` to per-currency lines from the viewer's side.
- **Requirements:** R2, R3, R5, R6.
- **Files:** `app/lib/domain/services/balance_summary.dart`; `app/test/domain/balance_summary_test.dart`.
- **Approach:** KTD2. Pure Dart, no Flutter or Supabase imports.
- **Test scenarios:** viewer is creditor; solo (creditor only); other parent is creditor; settled; disputed-only keeps the disputed figure; two currencies keep separate directions; empty input gives an empty summary.
- **Verification:** `cd app && flutter test test/domain/balance_summary_test.dart`.

### U2. Balance provider

- **Goal:** Expose the summary as an `AsyncValue`, recomputed when the ledger refetches.
- **Requirements:** R1, R4, R7, R9.
- **Dependencies:** U1.
- **Files:** `app/lib/features/balance/application/balance_providers.dart`.
- **Approach:** Watch `ledgerStateProvider` and `authUserIdProvider`; apply `computeBalances` then `summarizeBalances`. While the user id is null the provider stays loading, so a null viewer never yields a "You owe" line (R9).
- **Test expectation:** exercised through the U4 app-flow test; the logic worth isolating lives in U1.
- **Verification:** U4 passes.

### U3. BalanceCard organism

- **Goal:** Render the lines with tokens only.
- **Requirements:** R5, R8.
- **Files:** `app/lib/core/design_system/organisms/balance_card.dart`; `app/test/core/balance_card_test.dart`.
- **Approach:** KTD3. Tone colours come from `AppColors`, spacing from `AppSpacing`.
- **Test scenarios:** owes you; you owe; settled; disputed figure shown separately; multiple currencies give one row each.
- **Verification:** `cd app && flutter test test/core/balance_card_test.dart`.

### U4. Section wiring and app-flow test

- **Goal:** Show the card on home and prove it updates.
- **Requirements:** R6, R7, R9.
- **Dependencies:** U2, U3.
- **Files:** `app/lib/features/balance/presentation/balance_section.dart`; `app/lib/features/home/presentation/home_page.dart`; `app/test/features/balance/balance_flow_test.dart`.
- **Approach:** KTD3, KTD4, KTD5. The section returns an empty box when the summary is absent or empty.
- **Test scenarios:** AE1 and AE2 end to end through the add-expense form; no card before the first expense.
- **Verification:** `cd app && flutter test test/features/balance/balance_flow_test.dart`.

## Verification Contract

| Check | Command | Covers |
|---|---|---|
| Static analysis | `cd app && flutter analyze` | all units |
| Full suite | `cd app && flutter test` | all units, no regressions |

## Definition of Done

- All four units' tests pass and `flutter analyze` is clean.
- `home_page.dart` changes by one import and one widget line.
- No balance is stored; no new event type or migration.
- UI copy contains no "court-approved" or "admissible".
- No dead-end or experimental code is left in the diff.
