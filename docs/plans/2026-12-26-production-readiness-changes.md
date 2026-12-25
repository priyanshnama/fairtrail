# Production readiness: code changes

Date: 2026-12-26. Scope agreed with the owner: **no new features and no
notifications**. Only what a production release cannot go without: the defects
found in the 26 December review, account deletion, crash reporting (Firebase
Crashlytics) and working backups. Legal text (privacy policy, terms, wording
sign-off) is being written by the owner's lawyer and is not part of this list.

Status key: `[ ]` to do, `[x]` done, `[-]` deliberately not doing now.

## Status on 2026-12-26

Everything below is built on branch `fix/production-readiness` and its tests
pass (Flutter, Deno, Node and the database suite). The account-deletion
migration and all five Edge Functions are deployed to the live Supabase
project. Backups ran green twice from the branch.

Still open, and not code:

- `google-services.json` is in `app/android/app/` on the build machine
  (gitignored; Firebase project `fairtrail-2026`, app
  `app.priyanshnama.fairtrail`). A release APK built with it carries the
  Firebase app id and the Crashlytics mapping id and starts on droidsim. No
  crash has been sent yet, so the Crashlytics dashboard is still empty.
- The renamed package needs its own Android OAuth client in Google Cloud
  before Google sign-in works on a device.
- None of this has been used on a phone yet: account deletion, the plan
  refresh and a forced test crash all still need a device run.
- A contact address for `landing/delete-account/index.html`.
- The daily backup only runs on its schedule once this branch is merged to
  `main`.

## A. Defects in the freemium work

### A1. Receipt count is stale after a save

- **Problem.** `familyPlanProvider` is fetched once and never refreshed after a
  successful save. A free family at 5 of 5 still gets the form, the photo is
  uploaded, and only then does the database refuse the event. The receipts
  bucket is insert-only, so that photo stays in storage for good.
- **Change.**
  - [x] `app/lib/features/expenses/presentation/add_expense_page.dart`: after a
        successful save, invalidate `familyPlanProvider` as well as
        `ledgerStateProvider`.
  - [x] Same file, before uploading anything for a new expense: read a fresh
        plan (`ref.refresh(familyPlanProvider.future)`); if it is at the limit,
        show the limit panel and upload nothing.
  - [x] Keep the existing `plan_limit_receipts` catch as the last line of
        defence (two phones saving at once).
- **Tests.** `app/test/features/expenses/add_expense_test.dart`: saving the
  fifth receipt then tapping Add shows the panel; a save attempted when the
  fresh plan is at the limit uploads no receipt (`ledger.lastReceipt` stays
  null).

### A2. The plan goes stale while the app is open

- **Problem.** The same cached plan is used after the other parent buys Pro,
  after the trial ends, and after the month rolls over. A family the server
  would allow can be shown the block panel (or the reverse) until the app is
  restarted.
- **Change.**
  - [x] `app/lib/features/billing/application/plan_providers.dart`: refresh the
        plan when the app returns to the foreground (an `AppLifecycleListener`
        owned by the provider, disposed with it).
  - [x] Refresh when the Add expense page and the paywall open.
- **Tests.** Provider test: a resume event causes a second fetch; opening Add
  expense with a plan that changed on the server shows the new state.

### A3. A failed plan lookup looks like the free plan

- **Problem.** `hasPaidPlanProvider` returns false while loading and on error,
  so a paying family on a bad connection sees search locked, the paywall on
  "New recurring", and "Free plan" in Profile.
- **Change.**
  - [x] `plan_providers.dart`: expose three states to the UI (known paid, known
        free, unknown). Keep the last known plan while a refresh is in flight.
  - [x] `search_page.dart`, `recurring_list_page.dart`, the custom-category
        chip in `add_expense_page.dart`, `paywall_page.dart`: when the plan is
        unknown show a short "Could not check your plan" state with Retry, never
        the locked state or the paywall.
  - [x] `profile_page.dart` plan row: show nothing (or "…") while unknown, not
        "Free plan". (Owned by the account-deletion work package to avoid two
        agents editing the same file.)
- **Tests.** For each surface: a repository that throws shows Retry, and Retry
  that succeeds shows the right state.

### A4. The verify page can call a genuine record "not found"

- **Problem.** `supabase/functions/verify-record/index.ts` ignores database
  errors: `maybeSingle()` returns `data: null` on error, which the function
  reports as 404, and the page then says the record "may not be genuine". For a
  product whose point is trust, a database blip must never read as a forgery.
- **Change.**
  - [x] `verify-record/index.ts`: throw on `error` from both queries so the
        function answers 500, which the page already shows as "Could not check
        right now".
  - [x] `issue-record/index.ts` `isMember`: same pattern, throw on error rather
        than answering "not a member".
  - [x] `verify-purchase/index.ts`: throw on error from the membership and
        existing-token lookups.
- **Tests.** `supabase/functions/verify-record/logic_test.ts`: a `certificate`
  dependency that throws propagates (no 404).

### A5. Deploy settings live only in a command line

- **Problem.** `verify-record` must be deployed with `--no-verify-jwt`. If it
  is ever redeployed without the flag, the public verify page breaks with 401.
- **Change.**
  - [x] Add `supabase/config.toml` with `[functions.verify-record]
        verify_jwt = false`, so a plain `supabase functions deploy` is correct.

### A6. Non-Latin text is dropped from the PDF  `[-]` deferred

- **Problem.** The PDF uses the built-in Helvetica and Courier fonts, which
  have no Unicode support. A child's name or note written in Hindi (or any
  non-Latin script) would not print, including in the verification appendix.
- **Why deferred.** It needs a font file bundled into the app (a download and a
  size increase), and the first markets are English-speaking. Revisit before
  launching in India. Tracked here so it is not forgotten.

## B. Account deletion (required by Google Play)

Play requires that a user can delete their account and its data from inside the
app, and that a web page exists where they can ask for the same without the
app. Nothing exists today beyond a draft page.

### B1. Design (needs the owner's decision, see the question in chat)

The ledger is shared and append-only, so deletion has two cases:

- **The other parent is still in the family.** The leaving parent's sign-in,
  profile, membership and device tokens are deleted. The shared ledger stays
  intact for the remaining parent: entries keep the leaving parent's opaque
  user id (it is part of each entry's hash) but that id no longer leads to any
  account or name. The privacy policy must say this.
- **They are the last parent in the family.** The whole family is erased:
  events, receipt photos, children, recurring templates, invites and purchase
  records. This is the **one exception** to the "never delete events" rule: a
  whole-family erase, run only by a server function with the service role,
  never by the app.
- **Certificates.** Rows in `record_certificates` hold only a fingerprint, a
  count, dates and a signature. They are kept with the family and user
  references cleared, so a PDF issued earlier still verifies.

### B2. Database

- [x] New migration `supabase/migrations/20261226000010_account_deletion.sql`:
  - Drop the foreign keys from `events.actor_id`,
    `recurring_templates.created_by` / `payer_id`, `families.created_by`,
    `invites.created_by` / `accepted_by`, `family_entitlements.purchased_by`
    to `auth.users`, so an auth user can be deleted while their entries stay.
    (No rows change. The ids stay as plain uuids.)
  - `record_certificates.family_id` and `issued_by` become nullable; the
    append-only trigger allows exactly one kind of update: clearing those two
    columns and nothing else.
  - Three functions, security definer, executable by the service role only:
    `prepare_account_deletion(uid)` returns the families that would be erased
    (the user is their only member) and deletes their open invites so nobody
    can join mid-erase; `purge_family(fid)` erases one family and refuses if
    it still has a member; `erase_account_data(uid, cleared_families)` removes
    the user's memberships and erases the now-empty families in one
    transaction, refusing any family whose receipt files were not removed
    first.
  - The delete carve-out in the append-only triggers needs both a
    transaction-local flag naming the family **and** that family having no
    members, so the flag alone can never remove entries from a live family.
- [x] `supabase/tests/70_account_deletion.sql`, added to `run_local.sh`:
  - A member cannot call either function; a normal `delete from events` is
    still refused for everyone, including the table owner.
  - Leaving a two-parent family keeps every event and the chain still verifies.
  - The last parent leaving erases the family and nothing of it remains, while
    another family's rows are untouched.
  - Certificates survive with cleared references and cannot be edited in any
    other way.

### B3. Edge Function

- [x] `supabase/functions/delete-account/{index.ts,logic.ts,logic_test.ts}`:
  - `POST`, signed-in user only, body `{"confirm":"DELETE"}`.
  - Steps: leave the family; if no member remains, list and remove the
    family's receipt files from storage, then `purge_family`; delete the auth
    user with the admin API (cascades to profile and device tokens).
  - Answers `200 {"deleted":true,"family_erased":true|false}`.
  - Safe to run twice: a second call after a partial failure finishes the job.
  - Tests with injected dependencies: wrong or missing confirmation is refused;
    sole member erases family and files; with another member the family is
    kept; a storage failure stops before the auth user is deleted.

### B4. App

- [x] `app/lib/features/account/data/account_repository.dart` (calls the
      function) and `application/account_providers.dart`.
- [x] `app/lib/features/account/presentation/delete_account_page.dart`: states
      plainly what will be erased and what stays (different text for a solo
      family and for one with another parent), reminds the user that deleting
      the account does **not** cancel a Google Play subscription, and requires
      typing `DELETE` before the button enables.
- [x] `profile_page.dart`: a "Delete account" row above Sign out; route in
      `app_router.dart`.
- [x] After success: sign out locally and return to the sign-in screen.
- **Tests.** Button stays disabled until `DELETE` is typed; success signs out;
  failure shows an error and keeps the user signed in; the solo and two-parent
  wordings.

### B5. Web page

- [x] `landing/delete-account/index.html`: replace the draft with the real
      steps (in the app: Profile > Delete account) and what is erased or kept.
      The contact address for people who no longer have the app is the owner's
      to supply; the page keeps a clearly marked placeholder until then.

## C. Crash reporting: Firebase Crashlytics

Decision recorded 2026-12-26: Fairtrail uses Firebase Crashlytics for crash
reports. This is consistent with the architecture rule (Firebase is allowed
beside Supabase, never as the database).

- [x] `app/pubspec.yaml`: add `firebase_crashlytics`.
- [x] `app/android/settings.gradle.kts`: declare the
      `com.google.firebase.crashlytics` Gradle plugin (`apply false`).
- [x] `app/android/app/build.gradle.kts`: apply it only when
      `google-services.json` exists, the same way the Google Services plugin is
      applied today, so the app still builds without the file.
- [x] `app/lib/core/firebase/firebase_bootstrap.dart`: initialise Firebase once
      and report whether it is available. `FcmPushService.tryCreate` uses it
      instead of calling `Firebase.initializeApp` itself.
- [x] `app/lib/core/crash/crash_reporter.dart`: a small interface with a
      Crashlytics implementation and a no-op one. `main.dart` wires
      `FlutterError.onError` and `PlatformDispatcher.instance.onError` to it.
      Collection is off in debug builds. No user id, names or amounts are
      attached to reports.
- [x] Tests: the no-op reporter is used when Firebase is unavailable; the error
      hooks forward to the reporter.
- **Owner steps (in the Firebase console).** Create or pick the Firebase
  project, register the Android app `app.priyanshnama.fairtrail`, download
  `google-services.json` into `app/android/app/` (never committed), and open
  Crashlytics once so it starts accepting reports. Verified by forcing one test
  crash from a release build.
- **For the lawyer.** The privacy policy and the Play data-safety form must
  list crash logs and device identifiers collected by Firebase Crashlytics.

## D. Backups

All four runs of `.github/workflows/backup.yml` failed, for three different
reasons:

| Run | Failed at | Cause |
| --- | --- | --- |
| 10 Dec (two runs) | upload to R2, `tls: handshake failure` | The `R2_ENDPOINT` secret was wrong then. It has since been corrected: the next run got past it. |
| 13 Dec | upload to R2, `AccessDenied` | Most likely the R2 token is "Object Read & Write" (as `docs/backup.md` advises). rclone first tries to check or create the bucket, which such a token may not do. |
| 20 Dec | `pg_dump`, `connection to database not available` | The Supabase project was unreachable, most likely paused. The free plan pauses a project after about a week idle. |

- [x] `scripts/backup.sh`: set `RCLONE_CONFIG_R2_NO_CHECK_BUCKET=true` so the
      upload does not need bucket-level permission.
- [x] `.github/workflows/backup.yml`: run daily instead of weekly. A daily dump
      is still tiny, and the daily connection keeps a free project from pausing.
      Keep 30 dumps instead of 12.
- [x] `scripts/backup.sh`: receipts are mirrored, with removed files parked in
      `receipts-removed/<run date>/` for 30 days and then dropped, so a family
      erased through account deletion does leave the backups.
- [x] `docs/backup.md`: record the three causes and the token requirement.
- [x] Verify with a manual run of the workflow after the change is on `main`.
      If `AccessDenied` persists, the token itself lacks write access to
      `fairtrail-backups` and has to be recreated by the owner.
- **Not a code change, but required before real users:** move the project to
  Supabase Pro. A paused database means the app is down, and the free plan has
  no backups of its own.

## Not in this list

- Notifications (push): not being built now. `notify-outbox` stays undeployed.
- New features of any kind.
- Legal text and wording sign-off: with the lawyer.
- Owner-only setup already documented in `docs/release.md` section 6 (signing
  key, Play service account, daily entitlement re-check) and the release
  keystore.

## How the work is split

Files are owned by one work package each so parallel agents never edit the same
file.

| Package | Covers | Owns |
| --- | --- | --- |
| 1. App plan state | A1, A2, A3 (except Profile) | `add_expense_page.dart`, `plan_providers.dart`, `search_page.dart`, `recurring_list_page.dart`, `paywall_page.dart`, their tests, `test/support/fakes.dart` |
| 2. Deletion backend | B2, B3 | the new migration, `70_account_deletion.sql`, `run_local.sh`, `supabase/functions/delete-account/` |
| 3. Deletion app and page | B4, B5, Profile part of A3 | `features/account/`, `profile_page.dart`, `app_router.dart`, `landing/delete-account/`, their tests |
| 4. Crashlytics | C | `main.dart`, `core/firebase/`, `core/crash/`, `push_service.dart`, Android Gradle files |
| Done directly | A4, A5, D, docs | `verify-record`, `issue-record`, `verify-purchase`, `supabase/config.toml`, `scripts/backup.sh`, the workflow, docs |
