# Fairtrail – Feature List

Derived from [BRIEF.md](BRIEF.md). Priorities: **V1** = build first, **Later** = after V1 validates, **Cut** = deliberately excluded from V1.

Guiding rules from the brief:
- Reading history and approve/dispute/mark-paid are always free and the invited parent is never required to pay. Money comes from Pro (per family): the signed record, no monthly receipt limit, and extras.
- The app must work even if the other parent never joins.
- Expenses are never edited or deleted. Every change is a new entry.

## V1

### 1. Account and family setup
- [ ] Sign up and sign in (Supabase auth)
- [ ] Create a family: parent name, children's names
- [ ] Set the split percentage: 50/50, 60/40, or custom
- [ ] Solo mode: a parent can use the app fully with no other parent joined

### 2. Add an expense
- [ ] Amount, date, child
- [ ] Category from a short fixed list (e.g. school, medical, clothing, activities, other)
- [ ] Receipt photo (camera or gallery), stored in Supabase storage
- [ ] Server-side timestamp on every entry

### 3. Permanent history
- [ ] Append-only ledger: no edit, no delete
- [ ] Mistakes are fixed with a correction entry; the original stays visible and is linked to it
- [ ] Per-expense detail view showing its full event trail (created, corrected, approved, disputed, paid)
- [ ] Backend enforcement: events table with row-level security blocking UPDATE and DELETE

### 4. Running balance
- [ ] Who owes whom, calculated from the agreed split
- [ ] Balance updates as expenses, corrections and payments are logged

### 5. Invite the other parent
- [ ] Invite by shareable link
- [ ] Other parent can **approve**, **dispute with a written reason**, or **mark as paid**
- [ ] Disputed and refused items stay in the record, clearly labelled
- [ ] Invited parent can use the app free

### 6. PDF export
- [ ] One PDF containing all expenses, receipts, and the full timestamped history
- [ ] Disclaimer wording: no "court-approved" or "admissible" claims until the lawyer confirms

### 7. Plans and the signed record
- [x] Free family: 1 child, 5 receipt photos per UTC calendar month, counted across both parents; at the limit new expenses are blocked for both (approve, dispute and mark-paid never are). History and balance always free.
- [x] Pro per family, either parent can buy: $3.99/month or $29.99/year; removes the limit, more than one child, signed record, search, new recurring reminders, custom categories. One 7-day trial per family.
- [x] Plan and limits live on the server (`family_plan`, DB triggers); purchases are verified with Google Play by the `verify-purchase` function and re-checked daily by `refresh-entitlements`.
- [x] Signed record: the PDF carries a certificate (Fairtrail's Ed25519 signature over the ledger fingerprint), a QR code to the public verify page `/verify`, and a verification appendix anyone can paste into that page to recompute the chain. Certificates stay valid after Pro ends.
- [ ] Owner setup and a real Play purchase / signed export test (see `docs/release.md`)

## Later

- [x] Full history search (text, child, category, status, date, payer; matches corrected values; Pro or trial, one switch in `search_access.dart`)
- [x] Notifications (new expense, approval, dispute, paid): built; needs owner setup and approval of FCM as transport, see `docs/plans/2026-12-10-notifications.md`
- [ ] Multiple currencies
- [x] Custom categories (inline in expense payloads, no migration; see docs/plans/2026-12-10-dark-mode-and-custom-categories.md)
- [x] Recurring expenses and reminders (templates are append-only config; on-device reminder + one-tap "Log this now"; nothing auto-logs). See docs/plans/2026-12-10-recurring-expenses.md
- [ ] Charts and summaries
- [ ] iPhone version (Flutter project already includes iOS)
- [x] Dark mode
- [ ] Lawyer / mediator paid view of a client's record
- [ ] Couples and flatmates mode: recurring rent and bills, no daily limits, private spending mode

## Cut from V1

In-app payments, messaging, calendar, and everything under "Later" above. (First-run intro, tooltips and in-app guide were pulled into V1 on 2026-12-11; see `docs/plans/2026-12-11-launch-readiness.md`.)

## Non-functional requirements

- **Integrity:** append-only data model enforced at the database, not just the UI.
- **Privacy:** family and children's financial data; check regional rules (US, UK, Canada, Australia) before launch.
- **Platform:** Android first; Flutter app in `app/`. Backend: Supabase (Postgres, auth, storage).
- **Reliability and price are the main complaints about competitors**: keep sign-in simple and the app fast.

## Open questions affecting scope

- Target region first: US, UK, Canada, or Australia (affects currency and privacy rules).
- Which receipt and history details a court or mediator finds credible (lawyer meeting).
