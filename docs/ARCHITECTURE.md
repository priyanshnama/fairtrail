# Fairtrail – Architecture

Decisions here are locked unless marked open. Scope comes from [BRIEF.md](BRIEF.md) and [FEATURES.md](FEATURES.md).

## Decisions

| Area | Decision |
| --- | --- |
| Backend | **Supabase** (Postgres, auth, storage). Locked. |
| Data model | Append-only event log; state is derived, never stored |
| Integrity | Row-level security allows INSERT and SELECT only; server timestamps; hash chain per family |
| App | Flutter, Android first |
| State management | Riverpod |
| Routing | `go_router` (invite links are deep links) |
| Models | `freezed` + `json_serializable` |
| UI structure | Atomic design: atoms, molecules, organisms |
| Connectivity | Online-only for V1 (no offline queue) |
| Corrections | A correction is a new event and returns to pending approval |
| PDF | Generated on-device with the `pdf` package for V1 |
| Billing and plans | Google Play Billing via `in_app_purchase` behind `BillingStore` (Pro subscriptions only). The plan is a server fact: `verify-purchase` checks the token with Google Play, `family_entitlements` stores it, `family_plan` RPC tells the app, DB triggers enforce free limits. Supersedes the on-device entitlement in `docs/plans/2026-12-10-paywall.md`; see `docs/plans/2026-12-11-2307-feat-freemium-signed-record-plan.md` |
| Signed record | `issue-record` Edge Function signs the ledger head with Ed25519 (secret `RECORD_SIGNING_KEY`), stored append-only in `record_certificates`; public `verify-record` and the static page `landing/verify` check it. PDF still built on-device |
| Push notifications | FCM as delivery transport only (proposed, needs owner approval). Supabase trigger -> `notification_outbox` -> Edge Function -> FCM. Text never carries amounts. See `docs/plans/2026-12-10-notifications.md` |
| Crash reporting | Firebase Crashlytics (decided 2026-12-26), alongside Supabase and never as a database. Active only in builds that include `google-services.json`; collection is off in debug builds; no user id, names or amounts are attached. Firebase project `fairtrail-2026`, Android app `dev.priyanshnama.fairtrail` |
| Account deletion | In-app (Profile > Delete account) through the `delete-account` Edge Function. If another parent remains, only the leaver's sign-in, profile and membership go and the shared ledger stays intact. If they are the last parent, the whole family is erased by a service-role function: the single exception to the append-only rule. Certificates are kept with family and user references cleared. See `docs/plans/2026-12-26-production-readiness-changes.md` |

### Why Supabase over Firebase

- The "no edit, no delete" guarantee is enforced by Postgres row-level security, which is auditable and testable. Firestore rules can do it, but with less integrity between events.
- Balances and history are SQL queries and views. Firestore has no joins or aggregations.
- Server timestamps and the hash chain are Postgres triggers; Firebase would need Cloud Functions.
- Standard Postgres: exportable, self-hostable, no proprietary lock-in. Flat predictable pricing instead of per-read billing.

## Core principle: the ledger is an event log

An expense is not a row that changes. It is the result of folding its events.

Event types (V1): `expense_created`, `expense_corrected`, `approved`, `disputed`, `marked_paid`.

- The balance is computed from events plus the family's split. It is never stored, so it cannot drift from the record.
- A correction references the original event. Both stay visible; the folded view shows the latest values and the history shows every version.
- A disputed or refused item stays in the record, labelled as such.
- Timestamps are set by the database (`default now()`), never by the client.
- **Hash chain:** each event stores `prev_hash` and `hash = sha256(prev_hash || canonical payload)`, scoped per family. Tampering becomes detectable, and the PDF prints the chain head as an integrity reference. Do not claim "court-approved" or "admissible" anywhere until the lawyer confirms wording.

### Supabase schema sketch (to become migrations in `supabase/migrations/`)

- `profiles`: user id, display name
- `families`: id, split_percent_parent_a, created_by
- `family_members`: family_id, user_id, role (parent a or b)
- `children`: id, family_id, name
- `invites`: id, family_id, token, status
- `events`: id, family_id, type, actor_id, ref_event_id (nullable), payload jsonb, receipt_path, prev_hash, hash, created_at
- Storage bucket `receipts`: insert and read only, scoped to family members

Row-level security on `events` and the receipts bucket: policies for SELECT and INSERT only. No UPDATE or DELETE policy exists, and a trigger rejects them as a second guard.

## App layout

```
app/lib/
  main.dart
  core/
    design_system/
      tokens/       colors, spacing, typography, radii
      atoms/        AppButton, AppText, AppTextField, AppIcon, AppAvatar, AppChip
      molecules/    LabeledField, AmountField, CategoryChip, ReceiptThumb, StatusBadge
      organisms/    ExpenseCard, ExpenseForm, BalanceSummary, EventTimeline, InviteCard
    routing/        go_router config, deep links
    supabase/       client init, auth session
    errors/         failure types
    utils/
  domain/           pure Dart, no Flutter or Supabase imports
    events/         event types, hash chain
    models/         Family, Child, Split, Expense (folded view)
    services/       fold events into expenses, balance calculator
  features/
    auth/           data/ application/ presentation/
    family/         setup, split, children, invite
    ledger/         add expense, history, detail, corrections
    review/         approve, dispute, mark paid
    balance/        who owes whom
    export/         PDF and paywall
supabase/
  migrations/       SQL schema, RLS policies, triggers
```

### Layers inside a feature

- `data/`: Supabase repositories; the only code that talks to the backend.
- `application/`: Riverpod providers and controllers; turn domain logic into UI state.
- `presentation/`: screens and pages; compose organisms and handle navigation.

## Atomic design rules

- **Tokens:** the only source of colours, spacing and type. Seed colour `#0F4C4A` matches the landing page.
- **Atoms:** single-purpose widgets, no business logic, read only theme tokens.
- **Molecules:** a few atoms combined into one small unit.
- **Organisms:** larger self-contained blocks. They take plain data in and callbacks out; they never call providers or Supabase.
- **Screens** (in `features/*/presentation`) wire providers into organisms.

Dependencies point only downward: organism → molecule → atom → tokens. `core/design_system` must never import from `features/` or `domain/`.

## Testing priorities

1. `domain/` unit tests: fold logic, corrections, balance maths, hash chain. This is the part that must be right.
2. RLS tests against a local Supabase: UPDATE and DELETE are rejected for every role.
3. Widget tests for organisms; golden tests optional.

## Open items

- Offline support (deliberately deferred; revisit after V1 validation).
- Whether corrections need explicit approval from the other parent, or only return to pending (current default: return to pending).
- Region-specific privacy handling for children's data (lawyer and research items in the brief).
