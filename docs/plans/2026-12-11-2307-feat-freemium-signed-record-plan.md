---
title: Freemium model with a signed court record - Plan
type: feat
date: 2026-12-11
topic: freemium-signed-record
artifact_contract: ce-unified-plan/v1
product_contract_source: ce-brainstorm
execution: code
---

# Freemium model with a signed court record - Plan

## Goal Capsule

- **Objective:** A parent who needs a record for court has a clear reason to pay for Fairtrail, because the paid document is cryptographically signed and independently verifiable, which a screenshot is not. Families who don't need that still get a useful free tier that stops at a clear limit.
- **Product authority:** The user's decisions in the brainstorm dialogue (Key Decisions below). Billing mechanics, the signing scheme and the verification page are decided in planning.
- **Open blockers:** None.

---

## Product Contract

### Summary

Fairtrail moves to a per-family Pro plan. Free families keep their full history, one child and 5 receipts per calendar month; when the fifth receipt is used, new logging stops until next month or until either parent starts the trial or buys Pro. Pro ($3.99 monthly or $29.99 yearly) removes the limits and unlocks the signed court PDF and the extra tools. Every family gets one 7-day trial. The single-export purchase is retired.

**Product Contract preservation:** clarified, no scope change: the Summary and R2 name the trial as an unlock path, matching R5 and F1.

### Problem Frame

The only paid feature today is the PDF export, and a parent can screenshot the same screen for free. The PDF is meant to be submitted to a court as a supporting document, where a screenshot is easy to fake or challenge. What the court-bound parent needs, and cannot make alone, is proof that the record was not changed after the fact. Fairtrail already keeps a hash-chained, append-only ledger (`app/lib/domain/events/hash_chain.dart`, `supabase/migrations/20261209000002_events_ledger.sql`) but exports nothing a third party can check. Free logging also gives families no reason to upgrade until the moment they need the PDF, and that single moment is a thin base for revenue.

### Actors

- A1. Setup parent: created the family; is usually the first to hit the limits or need the PDF.
- A2. Invited parent: joined by invite; shares the family's limits and may also buy Pro.
- A3. Court reader: a judge, lawyer or mediator who receives the PDF and checks it, without a Fairtrail account.

### Key Decisions

- **The paid centrepiece is a signed, verifiable court PDF, not extra limits.** (session-settled: user-directed — chosen over limits-only and a plain PDF: a screenshot can copy a plain PDF but not a signature.) Governs R8, R9, R10, R11.
- **Free tier limits extras, receipts and children; history is always free.** (session-settled: user-directed — chosen over capping visible history: hiding a parent's own record would look like holding it hostage.) Governs R1, R7.
- **A full free allowance blocks new logging for the whole family.** (session-settled: user-directed — chosen over a soft block and over leaving the invited parent uncapped: strongest upgrade pressure, and either parent can unlock it.) This reverses the old rule "logging is free forever; the invited parent never pays". Governs R2, R3, R14.
- **Pro is per family and either parent can buy it.** (session-settled: user-directed — chosen over per-parent and setup-parent-only: one purchase should unblock both people.) Governs R3.
- **Pro only, no single-export purchase.** (session-settled: user-directed — chosen over keeping the $4.99 export: the signed document is worth a subscription, and a single export would let court-only buyers skip it.) Governs R4.
- **The free allowance is 5 receipts per calendar month.** (session-settled: user-directed — chosen over 30 lifetime and 50 lifetime receipts.) Governs R1, R2.
- **A 7-day Pro trial instead of a watermarked preview.** (session-settled: user-directed — chosen over a preview PDF and a sample document: strongest conversion; the known cost is that someone can export one signed PDF during the trial and cancel.) Governs R5.

### Requirements

**Free tier and limits**

- R1. A free family has one child and 5 receipt photos per calendar month, counted across both parents.
- R2. When a family has used its 5 receipts in a month, new expenses cannot be logged by either parent until the next calendar month or until the family has Pro or an active trial. Approve, dispute and mark-as-paid are never blocked.
- R3. Either parent can buy Pro, and it covers the whole family; the invited parent is never required to pay.
- R4. Pro (monthly or yearly) removes the receipt limit and the block, allows more than one child, unlocks the signed court PDF, and unlocks search, recurring reminders, custom categories, summaries and backup.
- R5. Each family gets one 7-day Pro trial, started by either parent.
- R6. When Pro ends, the family returns to the free rules in R1 and R2; nothing already logged is hidden or removed.
- R7. Reading the full history, receipts, balance, and approve, dispute and mark-as-paid are always free.

**Signed court record**

- R8. The Pro PDF carries a signature from Fairtrail over the ledger's integrity fingerprint, along with the issue time, the number of events and the covered period, and lists every event with its server timestamp, receipt hash and approval status.
- R9. A public verification page needs no sign-in: given what the PDF carries (a link or QR code), it confirms the signature and that the record matches what Fairtrail holds, and shows only the fingerprint, event count and timestamps, not names or amounts.
- R10. A signed PDF stays verifiable after Pro ends and for as long as the service runs.
- R11. A free family cannot produce a signed PDF, and the paywall explains in plain words what the signed document proves and what a screenshot cannot.
- R12. Copy never calls the record or the PDF court-approved or admissible; it says tamper-evident and independently verifiable.

**Messaging and trust**

- R13. The block screen states why logging is stopped, how many receipts were used, the date it resets, and that either parent can unlock it; the invited parent sees the same and can buy Pro or ask the setup parent.
- R14. Every place that says logging is free forever, or that the invited parent never pays, is rewritten to match R1 to R4. These are `CLAUDE.md`, `docs/FEATURES.md`, `docs/BRIEF.md`, the intro, guide and welcome copy (`app/lib/features/guide/presentation/intro_page.dart`, `guide_page.dart`, `app/lib/features/invite/presentation/joined_welcome.dart`), the paywall, the invite text, and the landing and terms pages.

### Key Flows

- F1. Reaching the limit
  - **Trigger:** A parent attaches the family's 5th receipt of the month.
  - **Actors:** A1 or A2.
  - **Steps:** The 5th expense saves; the next attempt to add an expense shows the block screen; the parent can start the trial, buy Pro, or wait for the reset.
  - **Outcome:** Logging resumes after Pro or the new month; history stayed visible throughout.
  - **Covered by:** R1, R2, R3, R5, R13

- F2. Producing and checking a signed PDF
  - **Trigger:** A parent with Pro exports the record.
  - **Actors:** A1 or A2, then A3.
  - **Steps:** The PDF is generated with its signature and verification link; the parent submits it; the reader opens the verification page and confirms the match.
  - **Outcome:** The reader can confirm the record without trusting either parent.
  - **Covered by:** R8, R9, R10

### Acceptance Examples

- AE1. **Covers R2, R7.** Given a free family has used 5 receipts this month, when either parent tries to log a new expense, it is refused with the block screen; when the other parent opens an existing expense, they can still approve it.
- AE2. **Covers R3.** Given the invited parent is blocked, when they buy Pro, then the setup parent's app also shows Pro and logging works for both.
- AE3. **Covers R6, R10.** Given a family's Pro has lapsed, when a reader opens the verification page for a PDF signed during Pro, it still verifies, and the family is blocked again if it is over the monthly limit.
- AE4. **Covers R1, R4.** Given a free family has one child, when a parent adds a second, they are offered Pro instead.
- AE5. **Covers R5, R8.** Given a family is in its trial, when they export, the PDF is signed like any other Pro export.
- AE6. **Covers R11.** Given a free family opens Export PDF, no PDF is produced; they see the explanation and the trial and purchase options.

### Success Criteria

- A court-bound parent can tell, without help, what the signed PDF gives them that a screenshot does not.
- Paying families cover the running cost, which takes about 12 to 14 yearly subscribers at current prices and the 15% Play fee.

### Scope Boundaries

**Deferred for later**

- A mediator or lawyer view of a client's record.
- Per-parent pricing and per-parent trials.
- New summary and chart features: R4 lists summaries only as something Pro unlocks if and when they exist.
- Hiding or limiting visible history.

**Outside this product's identity**

- Selling the single export or any pay-per-document model.
- Charging the invited parent as a condition of using the app.

### Dependencies / Assumptions

- Assumes notifications stay free, so the other parent still hears about approvals and disputes.
- Assumes the block applies to all new expenses, with or without a photo.
- Assumes a solo parent faces the same limits.
- Assumes corrections are not blocked unless they attach a new receipt beyond the limit.
- Assumes the wording in R12 is acceptable to the user's lawyer friend before launch.
- Pro is bought through Google Play Billing, with 15% platform fee.

### Outstanding Questions

**Deferred to Planning**

- Exact Google Play Developer API response fields for subscription state, settled when building `verify-purchase` against real responses.
- Whether Deno's WebCrypto Ed25519 signs and verifies identically in the Edge runtime and the verification function, settled by the signing unit's first test.

### Sources / Research

- `docs/FEATURES.md` section 7 (current paywall) and `docs/BRIEF.md` (original positioning).
- `docs/plans/2026-12-10-paywall.md` (the on-device entitlement decision this plan replaces, and its own "revisit when the record needs proof of purchase" note).
- `app/lib/features/billing/data/billing_store.dart`, `app/lib/features/billing/application/billing_controller.dart`, `app/lib/features/billing/application/entitlement.dart` (current Play-only entitlement, `export_single`, consume logic).
- `app/lib/features/export/application/export_access.dart`, `export_service.dart`, `pdf_export_builder.dart` (current export gate and on-device PDF build).
- `app/lib/features/search/application/search_access.dart` (single switch for search).
- `supabase/migrations/20261209000002_events_ledger.sql`, `20261209000003_rls_and_rpc.sql`, `20261210000007_recurring_templates.sql` (hash chain, append-only guard, RLS and RPC shape to mirror).
- `supabase/functions/notify-outbox/index.ts` (existing Edge Function pattern: service-role client, secrets set by hand, Deno tests).
- `supabase/tests/run_local.sh` (throwaway-Postgres test runner the new SQL tests join).

---

## Planning Contract

### Assumptions

- Search, recurring reminders and custom categories are the only paid extras that exist today. Summaries and backup are not built, so R4 gates nothing for them yet.
- The app has no screen for adding a child after setup. The smallest one (a Profile row) is added so R4's "more than one child" has an effect; this is the one addition beyond the contract.
- Both parents can see and use the family's plan because it is a server fact keyed by family, not by Google account.
- The app is not yet in production use, so no live subscribers exist to migrate off `export_single` or the on-device entitlement.

### Key Technical Decisions

- KTD1. **A family's plan is a server fact, read through one RPC.** `families` gains a trial start, a new `family_entitlements` table holds verified Pro purchases (written only by service-role functions), and `family_plan(fid)` returns plan, limits, usage and reset date to either parent. This replaces the on-device Play entitlement decided in `docs/plans/2026-12-10-paywall.md`. Governs R3, R4, R6.
- KTD2. **Limits are enforced by database triggers, not only the app.** A `BEFORE INSERT` trigger on `events` and one on `children` raise a named error when a free family is over its limit. The events trigger is named so it fires before the hash trigger. Receipts count as `expense_created` or `expense_corrected` events with a receipt path in the current UTC calendar month; `expense_created` is refused for any new expense once the count reaches 5, `expense_corrected` only when it adds a receipt, and approve, dispute and mark-paid are never checked. Both triggers take the same per-family advisory lock as the hash trigger before counting and take the month from the server clock, not the row's `created_at`, so two parents saving together cannot both pass at 4 of 5. Governs R1, R2, R7.
- KTD3. **The month is the UTC calendar month.** There is no family time zone in the schema, and adding one is not requested; the app shows the reset moment in the device's local time. Governs R1, R13.
- KTD4. **The trial is a Fairtrail-side, per-family, card-free 7 days.** `start_trial(fid)` stamps the family once using the server clock; a second call is refused. Members can update only `default_split_a` on `families` (column-level grant), so the stamp cannot be reset from a client. It is not a Google Play free trial, because Play eligibility is per Google account and would allow two trials per family. (session-settled: user-approved — chosen over a Play-native trial: one per family and no card, accepting the known export-and-cancel leak.) Governs R5.
- KTD5. **Pro is verified server-side against Google Play.** After a purchase the app sends the purchase token to the `verify-purchase` Edge Function, which calls the Play Developer API (`subscriptionsv2`), upserts `family_entitlements` with the expiry, and only then does the app acknowledge the purchase to Play. A purchase token can back one family. A scheduled `refresh-entitlements` function re-checks subscriptions nearing or past expiry daily, so renewals and cancellations may show up to a day late. Governs R3, R4, R6.
- KTD6. **Signing uses Ed25519 with a server-held key and a key id on every certificate.** `issue-record(family_id, head_seq)` confirms the caller is a member of a Pro or trial family, refuses a `head_seq` that is not the family's current head (so a truncated record cannot be certified and the app rebuilds against the new head), reads that event from the ledger itself, and stores an append-only `record_certificates` row with the signature. The private key is the `RECORD_SIGNING_KEY` function secret, generated and backed up by the owner; public keys for every `key_id` ever used are published on the landing site. The server certifies the head hash it already holds, so the hash recipe is not duplicated a third time. Governs R8, R10.
- KTD7. **The signed text binds fingerprint, size, period and issue time, and omits identity.** The signed string is a fixed-format line of version, certificate id, head sequence, head hash, period start and end, issue time and key id. The family id, names and amounts never enter it or the public response. Certificate ids are random UUIDs. Governs R8, R9.
- KTD8. **Verification is a public Edge Function plus a static landing page.** `verify-record` needs no sign-in, returns the stored certificate fields, the signed string and signature, and how many events were added after the certified head (a count only), and gives the same not-found for malformed and unknown ids. `landing/verify/index.html` checks the Ed25519 signature in the browser against the published key, compares the fingerprint in the link's fragment, and offers a recompute check (KTD9) so the listing, not only the head, is tied to the signature. Certificates are never deleted, so verification outlives Pro. Governs R9, R10.
- KTD9. **The PDF stays built on-device and gains the certificate.** The export flow first asks the server for a certificate, then builds the PDF with a signature block: QR code and link to the verify page, certificate id, the full fingerprint, event count, covered period, issue time, the signed string with its signature, and a short "tamper-evident" explanation. It also prints a verification appendix with, per event, the fields of the ledger's hash input and the event hash, so the chain can be recomputed to the signed head hash; an amount edited in the listing then fails the recompute. The `pdf` package's bundled barcode support draws the QR. Governs R8, R12.
- KTD10. **Locked extras follow the existing single-switch pattern.** Search, creating recurring reminders and custom categories each read the plan through one provider; existing recurring reminders keep running and nothing logged is hidden when Pro lapses. Governs R4, R6, R7.

### Considered and Not Built

- Rate limiting on `verify-record`: certificate ids are random, so enumeration is not practical; add Cloudflare limits if abuse shows up.
- A revocation status for signing keys: a leaked key would need a published status the verifier honours; add it with the first rotation, since the key file can carry the field later at no cost to old certificates.
- A warning at 4 of 5 receipts: the first notice is the block itself; revisit if blocked parents report surprise.

### High-Level Technical Design

Plan states and what each gates:

```mermaid
stateDiagram-v2
  [*] --> Free
  Free --> Trial: start_trial (once per family)
  Trial --> Free: 7 days pass
  Free --> Pro: purchase verified
  Trial --> Pro: purchase verified
  Pro --> Free: subscription expires
  note right of Free: 5 receipts per month, 1 child, extras locked, no signed PDF
  note right of Trial: Pro features, no card
  note right of Pro: no receipt limit, more children, extras, signed PDF
```

Signed export, from tap to reader:

```mermaid
sequenceDiagram
  participant P as Parent app
  participant S as issue-record
  participant DB as Postgres
  participant R as Court reader
  participant V as verify-record + landing page
  P->>DB: fetch events, note head seq
  P->>S: family id, head seq
  S->>DB: Pro or trial? read event at head seq
  S->>DB: store certificate (append-only)
  S-->>P: certificate id, signature, key id
  P->>P: build PDF with QR, fingerprint, signature
  P-->>R: PDF
  R->>V: scan link with fingerprint
  V->>DB: read certificate
  V-->>R: signature valid, fingerprint, event count, dates
```

---

## Implementation Units

Dependency order: U1 first; U2 and U3 can follow in either order; U4 after U3; U5 after U1 and U2; U6 and U7 after U5 (U7 also after U3); U8 last.

### U1. Plan state, limits and trial in the database

- **Goal:** One server source of truth for plan, usage and limits, enforced on insert.
- **Requirements:** R1, R2, R5, R6, R7. Covers AE1, AE4, AE5.
- **Dependencies:** none.
- **Files:** `supabase/migrations/20261211000008_plans_and_limits.sql` (new), `supabase/tests/50_plans.sql` (new), `supabase/tests/run_local.sh`.
- **Approach:**
  - Add `families.trial_started_at` and restrict client updates on `families` to `default_split_a` with a column-level grant; create `family_entitlements` (family, purchase token unique, product, expiry, state, timestamps) with no client policy at all, so members read plan state only through `family_plan` and never see the purchase token.
  - Add `family_plan(fid)` returning plan (free, trial or pro), pro-until or trial end, receipts used and limit, reset instant, child count and limit; callable by members only.
  - Add `start_trial(fid)` (member only, refuses a second use) per KTD4.
  - Add the two enforcement triggers per KTD2; the children trigger allows the first child and refuses any further child for a free family, leaving existing rows untouched.
  - Raise recognisable error messages the app can map (`plan_limit_receipts`, `plan_limit_children`).
- **Patterns to follow:** `supabase/migrations/20261209000002_events_ledger.sql` (security-definer triggers, per-family advisory lock), `supabase/migrations/20261210000007_recurring_templates.sql` (RLS and mutation guard style).
- **Test scenarios:**
  - Covers AE1. A free family with 5 receipts this month: inserting `expense_created` fails with `plan_limit_receipts`; inserting `approved` succeeds.
  - A free family with 4 receipts: the 5th succeeds, the next `expense_created` without a photo fails.
  - A free family at the limit: `expense_corrected` without a receipt succeeds, with a receipt fails.
  - Covers AE5. After `start_trial`, the same family can log past 5 receipts; `family_plan` reports trial with an end 7 days out; a second `start_trial` is refused.
  - After the trial's end instant, the family is free again and blocked if over the limit.
  - A family with a non-expired entitlement row is pro and unlimited; an expired row is free.
  - Covers AE4. A free family with one child cannot add a second; a pro family can; a free family that already has 3 children keeps them but cannot add a fourth.
  - A member's direct update of `families.trial_started_at` fails; updating `default_split_a` still works.
  - A member cannot select from `family_entitlements`.
  - Two concurrent transactions at 4 receipts cannot both succeed, and a client-supplied `created_at` does not change which month an insert counts in.
  - Non-members cannot call `family_plan` or `start_trial` for another family.
  - The reset instant is the first moment of next UTC month, including across a December to January boundary.
  - Append-only ledger tests in `supabase/tests/10_ledger_integrity.sql` still pass unchanged.
- **Verification:** `supabase/tests/run_local.sh` passes including the new file.

### U2. Purchase verification and entitlement refresh

- **Goal:** A Google Play subscription makes the whole family Pro, and lapses are noticed.
- **Requirements:** R3, R4, R6. Covers AE2, AE3.
- **Dependencies:** U1.
- **Files:** `supabase/functions/verify-purchase/index.ts`, `supabase/functions/verify-purchase/play.ts`, `supabase/functions/verify-purchase/play_test.ts`, `supabase/functions/refresh-entitlements/index.ts`, `docs/release.md`.
- **Approach:**
  - `verify-purchase` authenticates the caller, confirms family membership, queries `subscriptionsv2` with a service account held in a function secret, then upserts the entitlement with expiry and state; it refuses a token already bound to another family.
  - Pure Play-response interpretation lives in `play.ts` so it can be tested without network.
  - `refresh-entitlements` re-queries entitlements that expire within a day or have expired in the last week and updates them; scheduling is a one-time owner step recorded in `docs/release.md` with the secrets list (service account JSON, package name).
- **Patterns to follow:** `supabase/functions/notify-outbox/index.ts` and `message.ts` / `message_test.ts` (secrets via env, pure logic split out and tested).
- **Test scenarios:**
  - Covers AE2. An active subscription response yields an entitlement for the family and the response tells the app the family is Pro.
  - A cancelled-but-unexpired response keeps Pro until the expiry; an expired one yields free.
  - A pending or on-hold state does not grant Pro.
  - A token already used by another family is refused.
  - A caller who is not a member of the family is refused.
  - Covers AE3. The refresh run moves a lapsed entitlement to expired and leaves a renewed one extended.
  - A Play API failure leaves the stored entitlement unchanged and returns an error, not Free.
- **Verification:** Deno tests for `play.ts` pass; an owner-run check with a Play test purchase is recorded in `docs/release.md` as a manual step.

### U3. Certificate issuing and public verification

- **Goal:** A Pro or trial family can obtain a signed fingerprint, and anyone can check it.
- **Requirements:** R8, R9, R10, R12. Covers AE3, AE5, AE6.
- **Dependencies:** U1.
- **Files:** `supabase/migrations/20261211000009_record_certificates.sql`, `supabase/functions/_shared/record_signing.ts`, `supabase/functions/issue-record/index.ts`, `supabase/functions/verify-record/index.ts`, `supabase/functions/_shared/record_signing_test.ts`, `supabase/tests/60_certificates.sql`, `supabase/tests/run_local.sh`.
- **Approach:**
  - `record_certificates` mirrors the events table's append-only guard (no update, delete or truncate) and has no client write policy.
  - `record_signing.ts` builds the fixed signed string from KTD7, signs, and verifies with a key looked up by `key_id`; `issue-record` and `verify-record` both use it.
  - `issue-record` refuses free families and any `head_seq` other than the family's current head; it takes period start and end from the family's events up to that sequence.
  - `verify-record` is public and returns only fingerprint, event count (the head sequence), period, issue time, key id, the signed string and signature, and a count of events added since; it returns the same not-found for unknown and malformed ids.
- **Patterns to follow:** `supabase/migrations/20261209000002_events_ledger.sql` (mutation guards), `supabase/functions/notify-outbox/index.ts` (secret handling).
- **Test scenarios:**
  - Covers AE5. A trial family receives a certificate; a free family gets a refusal and no row.
  - A signature verifies with the matching public key and fails after any field of the signed string changes.
  - A certificate signed under an old `key_id` still verifies when that key remains in the published set.
  - Covers AE3. After the family's Pro lapses, `verify-record` still returns valid for an existing certificate.
  - A stale `head_seq` (events added since) is refused so the app rebuilds; an unknown certificate id and a malformed id return the same not-found.
  - After events are added past a certified head, `verify-record` reports the newer-event count.
  - Certificate ids are not sequential.
  - The public response contains no family id, names or amounts (assert on keys).
  - Updating or deleting a certificate row fails in the database test.
- **Verification:** `supabase/tests/run_local.sh` and the Deno tests pass. Real signing with the production key is an owner-run step recorded in `docs/release.md`.

### U4. Verification page and published keys

- **Goal:** A court reader can check a PDF without an account.
- **Requirements:** R9, R10, R12.
- **Dependencies:** U3.
- **Files:** `landing/verify/index.html`, `landing/verify/recompute.js`, `landing/keys/record-keys.json`, `landing/style.css`, `landing/_redirects`, `app/test/domain/hash_chain_test.dart` (shared test vector).
- **Approach:**
  - The page reads the certificate id from the query and the expected fingerprint from the URL fragment, calls `verify-record`, checks the signature in the browser against `record-keys.json`, and shows one of three plain results: matches Fairtrail's record, does not match, or not found, plus how many events were added since.
  - A recompute tool takes the PDF's appendix text, recomputes the hash chain in the browser, and compares it with the signed head hash. This adds a third copy of the hash recipe, kept identical to the other two by a shared test vector.
  - It shows fingerprint, event count, period and issue time only, and states what a match means in "tamper-evident, independently verifiable" terms, never "court-approved" or "admissible".
  - `record-keys.json` lists `key_id` and public key; it is append-only in practice and carries the first key once the owner generates it.
- **Patterns to follow:** existing static pages `landing/privacy/index.html` and `landing/join/index.html`; landing deploys by Cloudflare Pages Git integration, with no workflow added.
- **Test scenarios:** The recompute code is tested against the same hash-chain test vector the app and SQL tests use; a changed amount in the appendix text makes it fail. The page itself is manual. Preview with `cd landing && npx wrangler pages dev . --kv FAIRTRAIL` against a certificate from U3: match, mismatch (edit one hex character), and unknown id each show the right result.
- **Verification:** the three manual cases above behave as stated.

### U5. App plan layer and purchase flow

- **Goal:** The app reads the family's plan from the server and buys Pro through verification.
- **Requirements:** R3, R4, R5, R6. Covers AE2.
- **Dependencies:** U1, U2.
- **Files:** `app/lib/domain/models/family_plan.dart` (new), `app/lib/features/billing/data/family_plan_repository.dart` (new), `app/lib/features/billing/application/plan_providers.dart` (new), `app/lib/features/billing/application/billing_controller.dart`, `app/lib/features/billing/application/entitlement.dart` (remove), `app/lib/features/billing/data/billing_store.dart`, `app/lib/features/billing/data/play_billing_store.dart`, `app/lib/features/billing/application/play_billing_export_access.dart` (remove), `app/test/features/billing/billing_test.dart`, `app/test/domain/family_plan_test.dart` (new).
- **Approach:**
  - `FamilyPlan` is a pure Dart value (plan kind, until, receipts used and limit, reset instant, child count and limit) with helpers such as "can log", "can export", "extras unlocked".
  - The repository wraps `family_plan`, `start_trial` and `verify-purchase`; it is the only place that talks to Supabase here.
  - `BillingController` keeps buy and restore but a purchase now finishes with `verify-purchase`, then acknowledges to Play, then refreshes the plan; `export_single`, `consume` and credit logic are removed from the store interface and its fake.
  - Plan refreshes on app start, on return to the app, and after any purchase or trial.
- **Patterns to follow:** `app/lib/features/family/data/family_repository.dart` (repository over Supabase), existing Notifier providers in `app/lib/features/billing/application/billing_controller.dart`.
- **Test scenarios:**
  - `FamilyPlan` parsed from RPC output: free, trial and pro cases; limit and remaining helpers at 0, 4, 5 and 6 receipts.
  - A fake store purchase triggers verification, then acknowledgement, then a plan refresh to Pro; the acknowledgement is not sent when verification fails.
  - Covers AE2. After either parent's purchase, a fresh plan read for the same family returns Pro.
  - A pending purchase shows the pending message and does not grant Pro.
  - Restore re-verifies owned subscriptions and reports "nothing to restore" when none exist.
  - Starting a trial updates the plan; a refused second trial shows a plain message.
  - Unavailable store and unavailable server both degrade to the last known plan with a message.
- **Verification:** `cd app && flutter analyze && flutter test` pass.

### U6. Limit screens and locked extras

- **Goal:** Free families hit a clear, kind limit instead of an error, and locked extras point to the paywall.
- **Requirements:** R1, R2, R4, R7, R13. Covers AE1, AE4.
- **Dependencies:** U5.
- **Files:** `app/lib/core/design_system/organisms/plan_limit_panel.dart` (new), `app/lib/features/expenses/presentation/add_expense_page.dart`, `app/lib/features/home/presentation/home_page.dart`, `app/lib/features/search/application/search_access.dart`, `app/lib/features/recurring/presentation/new_recurring_page.dart`, `app/lib/features/recurring/presentation/recurring_section.dart`, `app/lib/features/family/presentation/family_setup_page.dart`, `app/lib/features/profile/presentation/profile_page.dart`, `app/lib/features/family/data/family_repository.dart`, tests under `app/test/features/` for each touched feature, `app/test/design_system/plan_limit_panel_test.dart` (new).
- **Approach:**
  - `PlanLimitPanel` is an organism taking plain data and callbacks (title, receipts used, reset date, "start trial", "buy Pro", "ask the other parent" as share text); the feature layer fills it from `FamilyPlan`.
  - The add-expense entry checks the plan first and shows the panel when blocked; the database error from KTD2 is mapped to the same panel as a backstop.
  - Search, new recurring reminders and custom categories read one provider each (KTD10); locked states link to the paywall.
  - Family setup accepts one child with a short note that more children come with Pro; Profile gets an "Add a child" row (Pro or trial adds, free goes to the paywall) and the repository gains the child insert.
  - Invited-parent wording stays friendly and states that either parent can unlock.
- **Patterns to follow:** `app/lib/core/design_system/molecules/empty_state_card.dart` and `info_sheet_content.dart` (design-system pieces with plain-data inputs), the locked state already in the search page.
- **Test scenarios:**
  - Covers AE1. With 5 of 5 receipts, tapping Add expense shows the panel with "5 of 5", the reset date and both actions, and does not open the form.
  - With 4 of 5, Add expense opens the form.
  - The invited parent sees the same panel; approve, dispute and mark-paid on an existing expense still work while blocked.
  - A database `plan_limit_receipts` error on save shows the panel and keeps the form's content.
  - Covers AE4. A free family's Add a child row goes to the paywall; a Pro family's adds a child; setup shows a single child field and the Pro note.
  - Search shows its locked state for free and opens for trial and Pro; creating a recurring reminder and a custom category follow the same rule; an existing reminder still appears and fires for a lapsed family.
  - The panel organism renders from plain data and imports nothing from `features/` or `domain/`.
- **Verification:** `cd app && flutter analyze && flutter test` pass; design-system import rule holds.

### U7. Signed export and paywall

- **Goal:** Pro and trial families export a signed PDF; free families see why and how to get it.
- **Requirements:** R4, R5, R8, R9, R11, R12. Covers AE5, AE6.
- **Dependencies:** U3, U5.
- **Files:** `app/lib/features/export/application/export_access.dart`, `app/lib/features/export/application/export_service.dart`, `app/lib/features/export/application/export_data.dart`, `app/lib/features/export/application/pdf_export_builder.dart`, `app/lib/features/export/data/certificate_repository.dart` (new), `app/lib/features/export/presentation/export_pdf_action.dart`, `app/lib/features/billing/presentation/paywall_page.dart`, tests `app/test/features/export/*` and `app/test/features/billing/paywall_debug_tools_test.dart`.
- **Approach:**
  - `ExportAccess` now answers from the family plan; the export action requests a certificate for the current head sequence before building, and shows the paywall for free families.
  - The PDF builder takes an optional certificate and draws the signature block (KTD9); with none it is not offered, because free families cannot export.
  - The paywall is rewritten around the signed record: what the signature proves and what a screenshot cannot, the 7-day trial button, and the monthly and yearly plans; the single-export option and its copy are removed.
  - The debug "Test: export" unlock is removed; a debug-only trial shortcut is not needed because the trial itself is the test path.
- **Patterns to follow:** `app/lib/features/export/application/pdf_export_builder.dart` (layout helpers), `app/test/features/export/pdf_export_builder_test.dart`.
- **Test scenarios:**
  - Covers AE6. A free family tapping Export PDF reaches the paywall and no PDF is produced.
  - Covers AE5. A trial family export requests a certificate, then builds a PDF containing the certificate id, fingerprint and verify link.
  - A certificate request failure shows a plain error and produces no PDF.
  - The PDF text contains "tamper-evident" wording and never "court-approved" or "admissible".
  - The signature block carries event count, period start and end, the signed string and signature, and the appendix has one line per event with its hash input fields and hash; recomputing the chain from the appendix reproduces the head hash.
  - The fingerprint in the PDF equals the head hash of the events it lists.
  - Paywall: free state shows trial and both plans; trial state shows days left; Pro state shows active; no `$4.99` text remains.
- **Verification:** `cd app && flutter analyze && flutter test` pass; an owner-run export on a device confirms the QR opens the verify page.

### U8. Copy and docs sweep

- **Goal:** Nothing still promises free logging forever or a free invited parent.
- **Requirements:** R14, R12.
- **Dependencies:** U6, U7.
- **Files:** `CLAUDE.md` (also the hash-recipe note, now three places), `docs/FEATURES.md`, `docs/BRIEF.md`, `docs/ARCHITECTURE.md`, `docs/release.md`, `app/lib/features/guide/presentation/intro_page.dart`, `app/lib/features/guide/presentation/guide_page.dart`, `app/lib/features/invite/presentation/joined_welcome.dart`, `app/lib/features/invite/presentation/invite_section.dart`, `app/lib/core/design_system/gallery/design_gallery_page.dart`, `landing/index.html`, `landing/join/index.html`, `landing/terms/index.html`, plus matching tests.
- **Approach:**
  - Replace the rule in `CLAUDE.md` with the new one: history and approvals are always free; logging is free up to the monthly limit; Pro is per family and unlocks the signed record.
  - Update `docs/FEATURES.md` section 7 and the open question about who pays; update `docs/ARCHITECTURE.md` billing row to server-verified entitlement and the signed-record services; record Play Console changes (remove `export_single`, no trial offers) and owner secrets in `docs/release.md`.
  - Reword the intro, guide, welcome sheet, invite text, landing and terms to say what is free for both parents (read, approve, dispute, mark paid, history) and what the free tier limits.
- **Patterns to follow:** current plain-language copy in `app/lib/features/invite/presentation/joined_welcome.dart`.
- **Test scenarios:**
  - Updated welcome-sheet and intro tests assert the new lines and the absence of "free forever" and "never pays".
  - A repo-wide text check finds no remaining "free forever", "invited parent never pays" or "Free to log".
  - No copy anywhere contains "court-approved" or "admissible".
- **Verification:** `cd app && flutter analyze && flutter test` pass; the text checks above return nothing.

---

## Verification Contract

| Check | Command | Applies to |
|---|---|---|
| App analysis and tests | `cd app && flutter analyze && flutter test` | U5, U6, U7, U8 |
| Database and ledger tests | `supabase/tests/run_local.sh` | U1, U3 |
| Edge Function tests | `deno test supabase/functions` | U2, U3 |
| Landing preview | `cd landing && npx wrangler pages dev . --kv FAIRTRAIL` | U4 |
| Copy sweep | search the repo for "free forever", "never pays", "court-approved", "admissible" | U8 |

Manual, owner-run on a Play-installed build (cannot be done here): a real subscription purchase unlocking the family for both parents, a real signed export, and scanning its QR to the verify page.

## Definition of Done

- Every unit's test scenarios exist and pass, and the three automated checks above are green.
- The ledger and certificate tables accept inserts only; the existing append-only tests still pass.
- Free families are blocked at 5 receipts in a month with the clear panel, and either parent can unlock; approvals, disputes and history are never blocked.
- A trial or Pro family exports a PDF carrying a certificate that the public page verifies, and it still verifies after Pro lapses.
- No copy or doc promises free logging forever or a free invited parent, and none claims "court-approved" or "admissible".
- The signing key, the Play service account and the cron schedule are documented as owner steps in `docs/release.md`; no secret is committed.
- Dead code from the removed on-device entitlement, `export_single` and the debug export unlock is deleted, not left in the diff.
