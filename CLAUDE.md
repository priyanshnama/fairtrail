# Fairtrail

Shared expense ledger for separated co-parents: log child expenses, attach receipts, split by agreed percentage, keep a record neither parent can secretly change. Android first.

Read before big changes: `docs/BRIEF.md` (idea), `docs/FEATURES.md` (scope), `docs/ARCHITECTURE.md` (locked decisions), `docs/environments.md` (dev and prod backends).

## Repo layout

- `app/` Flutter app (package `fairtrail`, org `dev.priyanshnama`)
- `landing/` static landing page + Cloudflare Pages Functions (`functions/api/`), KV binding `FAIRTRAIL`
- `supabase/migrations/` SQL schema, RLS, triggers
- `docs/` brief, feature list, architecture

## Hard rules

- **Append-only ledger.** Never add UPDATE or DELETE for expenses/events, in code, SQL or RLS. Fixes are new `expense_corrected` events. State is derived by folding events; never store balances. The single exception, approved by the owner on 2026-12-26: when the last parent in a family deletes their account, the server erases that whole family (`delete-account` Edge Function, service role only). Never widen it: no per-entry delete, nothing callable from the app.
- **Server timestamps only.** Never trust client time for events.
- **Supabase is locked** as the backend. Do not introduce Firebase as a database.
- **Wording:** never claim "court-approved" or "admissible" in UI, PDF or copy until the lawyer confirms.
- **Free tier:** reading history and the balance, and approve / dispute / mark-paid, are always free, and the invited parent is never required to pay. A free family gets 5 receipt photos per UTC calendar month and one child; at the limit new expenses are blocked for both parents (hard block). Pro (Play subscription, $3.99/mo or $29.99/yr, bought by either parent, covers the family) or the once-per-family 7-day trial lifts it and unlocks the signed record, search, new recurring reminders and custom categories. Limits are enforced in database triggers; plan state is server-side (`family_plan` RPC). Never describe the signed record as court-approved or admissible: it is tamper-evident and independently verifiable. Details in `docs/plans/2026-12-11-2307-feat-freemium-signed-record-plan.md`.
- **Two backends, dev and prod** (`docs/environments.md`). The app has two flavours: `dev` (the default; package `dev.priyanshnama.fairtrail.dev`, dev backend) and `prod` (`--flavor prod`; package `dev.priyanshnama.fairtrail`, prod backend, the one for Google Play). `flutter run`, flavourless builds and tests are dev. The repo is linked to prod, so a bare `supabase ... --remote` is prod: name dev by its ref (`--remote=jacairgvuaoinavczodb`). Every backend change goes local tests, then dev, then prod. Never create test users, run experiments or hand-edit data on prod.
- The app must work solo (other parent never joins).
- V1 is online-only. Don't build offline sync. Respect the "Cut from V1" list in `docs/FEATURES.md`.

## Architecture conventions (app/)

- Feature-first: `features/<name>/{data,application,presentation}`.
- `domain/` is pure Dart: no Flutter or Supabase imports. Fold and balance logic live here and need unit tests.
- Riverpod for state, `go_router` for routing, `freezed` + `json_serializable` for models.
- Atomic design in `core/design_system/{tokens,atoms,molecules,organisms}`. Dependencies point downward only (organism → molecule → atom → tokens); design system never imports `features/` or `domain/`. Organisms take data and callbacks, never providers or Supabase.
- All colours, spacing and type come from tokens (seed colour `#0F4C4A`).
- Only `data/` repositories talk to Supabase.

## Commands

```bash
cd app && flutter pub get
cd app && flutter analyze
cd app && flutter test
cd app && flutter run                                  # dev app, dev backend
cd app && flutter build apk --release --flavor prod    # the real app, prod backend
```

Database migrations + ledger integrity tests (throwaway local Postgres, no Docker needed):

```bash
supabase/tests/run_local.sh
```

The hash recipe lives in three places that must stay identical: `supabase/migrations/*_events_ledger.sql`, `app/lib/domain/events/hash_chain.dart` and `landing/verify/recompute.js` (the public verify page). Change all three together and update `landing/verify/vector.json`, which the Dart and Node tests both read.

Edge Function tests: `deno test supabase/functions`. Verify-page recompute tests: `node --test landing/verify/recompute.test.mjs`.

Landing preview: `cd landing && npx wrangler pages dev . --kv FAIRTRAIL`

## Deployment

- `landing/` deploys automatically via Cloudflare Pages Git integration on push to `main` (root dir `landing`, no build command) at https://fairtrail.ganax.app. Do not add GitHub Actions for it.
- The git repo uses SHA-1 object format. Don't recreate it with SHA-256; Cloudflare cannot clone those.

## Working style

- Commit only when asked. Commit messages end with the Co-Authored-By trailer.
- Keep changes minimal and within the V1 scope; ask before adding features from "Later".
- Never commit secrets (`.env*`, keystores, `google-services.json`); see `.gitignore`.
