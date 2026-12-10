---
title: "feat: Running balance card (FEATURES.md section 4)"
type: feat
status: active
date: 2026-12-10
---

# Running balance card

## Goal
Home screen shows who owes whom from the signed-in parent's point of view, derived by folding the ledger (never stored), per currency, with disputed amounts shown separately.

## Decisions
- Reuse `computeBalances` (`app/lib/domain/services/balance_calculator.dart`). Paid excluded, disputed held out, two payers netted: all already done there.
- Pure mapping `summarizeBalances(balances, myUserId)` in `app/lib/domain/services/balance_summary.dart` -> `BalanceSummary` of `BalanceLine`s (currency, direction owedToYou | youOwe | settled, amountMinor, disputedMinor). Direction: creditor == me -> owedToYou; creditor is someone else -> youOwe; no creditor -> settled. Solo works because the lone payer is the creditor, so "Other parent owes you X" holds without a second member.
- `features/balance/application/balance_providers.dart`: `balanceSummaryProvider` watches `ledgerStateProvider` + `authUserIdProvider`; recomputes whenever the ledger is invalidated after an add.
- `features/balance/presentation/balance_section.dart`: ConsumerWidget formats strings (`formatMinor`) and feeds the card. Hides itself when there are no expenses / loading / error.
- `core/design_system/organisms/balance_card.dart`: `BalanceCard(lines: List<BalanceCardLine>)`, plain strings + tone enum, tokens only, no domain imports.
- Home: one additive line inserting `BalanceSection()`.
- Wording: "Other parent owes you $X", "You owe the other parent $X", "All settled", "$X disputed, not counted yet". No court claims.

## Tests
- domain: summary mapping (owed to you, you owe, settled, solo, disputed-only, multi-currency, netting, paid excluded).
- widget: card in all states.
- app flow: seeded ledger on home shows card; adding an expense updates it.
