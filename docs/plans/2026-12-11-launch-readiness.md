# Launch readiness: code changes, onboarding and in-app guide

Status: plan only, nothing built yet. Written 2026-12-11.

## A. Code changes needed before the Play Store listing

| # | Area | Code change | Notes |
|---|------|-------------|-------|
| 1 | Release build | `android/app/build.gradle*`: release `signingConfig` read from a git-ignored `android/key.properties`; set `versionCode`/`versionName`; check R8/ProGuard keeps (Supabase, billing, ML-free). Confirm manifest permissions (INTERNET, CAMERA, POST_NOTIFICATIONS) and the app label. | Keystore lives outside the repo and is backed up. `.gitignore` must cover `key.properties`, `*.jks`, `*.keystore`. Verify the app runs from a release build, not only debug. |
| 2 | Launcher icon and splash | Add `flutter_launcher_icons` (dev dependency) and generate the adaptive icon from the brand mark; native splash colour from tokens. | Needs the icon artwork (1024 px). |
| 3 | Google sign-in for release | No app code if the client IDs stay the same; add the release and Play App Signing SHA-1 to the Android OAuth client and publish the consent screen. | Cloud Console work, listed here so it is not forgotten. |
| 4 | Account deletion | New migration: a `delete_account` path that removes the auth user and personal data (profile, device tokens, invites, recurring templates) while keeping the append-only ledger intact by anonymising the actor (`events.actor_id` FK needs a decision, see below). Edge Function using the service role to delete the auth user. Profile page: "Delete account" row with a confirm step. Landing page: `/delete-account` page explaining how. Tests: SQL test that the chain still verifies after deletion; widget test for the confirm flow. | **Open design decision** with the lawyer friend: what is kept (anonymised events) and what is erased. Must not break `verifyChain`. |
| 5 | Policy pages | `landing/privacy/index.html`, `landing/terms/index.html`; links on the sign-in screen and in Profile (needs `url_launcher` if not present). | Text from the lawyer friend. No "court-approved" or "admissible" wording. |
| 6 | Paywall hygiene | Keep the "Test: export without paying" button strictly behind `kDebugMode` (already is); add a widget test that it is absent when not debug (override via a flag) if feasible. Verify purchase and restore on a licence-tester account. | Products `export_single`, `pro_monthly`, `pro_yearly` must exist in Play Console first. |
| 7 | Two-parent bugs | Whatever the two-parent test finds (join by code, dispute, approve, mark paid, correction, receipt photo). | Do the test before closed testing. |
| 8 | Invite App Links (optional, can wait) | `assetlinks.json` on the landing page and an intent filter for `https://fairtrail.ganax.app/join/*`. | Invites work by pasting the code today. |
| 9 | Notifications (optional, can wait) | Firebase project, `google-services.json` (never committed), Edge Function deploy. | Needs the user's approval for FCM as push transport only. |
| 10 | Backups | Not app code: finish R2 or B2 for `.github/workflows/backup.yml`. | Blocked on Cloudflare handshake error. |

Listing assets (icon, feature graphic, screenshots, descriptions, Data safety form, content rating) are Play Console work, not code.

## B. New: first-run intro, tooltips and in-app guide

The user asked for these on 2026-12-11. `docs/FEATURES.md` listed "onboarding tours" under Cut from V1; this plan reverses that on purpose.

### One-time flags in local storage

- New `features/guide/` feature: `data/seen_flags_store.dart` with an abstract `SeenFlagsStore { bool isSeen(String key); Future<void> markSeen(String key); Future<void> reset([Set<String>? keys]); }`, a `SharedPreferences` implementation (`shared_preferences` is already a dependency) and an in-memory one for tests. Provider overridden in `main.dart`, like the old theme-mode store.
- Keys, all prefixed `seen.`: `intro`, `tip.balance`, `tip.add`, `tip.invite`, `tip.profile`, `tip.expense_actions`, `guide.dismissed_banner`.
- Device-level, not per account: they survive sign-out and are lost on reinstall (acceptable). Nothing about them goes to Supabase.

### Intro screens (shown once)

- 3 or 4 swipeable pages before the first sign-in, with Skip and Next, ending on "Continue with Google": (1) one shared record both parents can see; (2) log an expense with a receipt in seconds; (3) the other parent approves or disputes, nothing is secretly edited; (4) free to log, PDF copy is the only paid part.
- Flag: `seen.intro`. Router: `redirectFor` gets an `introSeen` input so the intro appears only while signed out and unseen. Existing redirect tests keep passing; add cases for the intro.
- Copy must stay factual: no "court-approved", "admissible" or "legal proof".

### Tooltips (coach marks), each shown once

- A reusable `FirstTimeTip` molecule in the design system: a small amber-soft bubble with an arrow, text, and "Got it". Pure UI: takes the text, anchor and an `onDismiss` callback. The feature layer decides whether to show it from the flags store.
- Tips, in order, on Home: balance card ("This is what is owed between you"), the add button ("Log an expense and attach a receipt"), invite card (only when solo), Profile tab ("Settings, notifications and sign out live here"). On the expense detail page: "Approve, dispute or mark as paid here" (only when the current user is not the payer). Each tip marks its own key; they do not stack (one at a time).

### In-app guide (always available)

- Profile gets a **"How Fairtrail works"** row opening a guide page: short sections (log an expense, receipts, split percentages, approve and dispute, corrections never overwrite, invite the other parent, export a PDF, what the record is and is not).
- On the same page: **"Show the welcome tour again"** (resets `seen.intro`) and **"Show tips again"** (resets all `seen.tip.*`).
- A dismissible "New here? See how it works" banner on Home until the guide is opened or dismissed (`seen.guide.dismissed_banner`).

### Tests

- Store: persists across instances, reset clears only the requested keys.
- Intro appears once, never again after Skip or Finish; redirect cases.
- Each tip shows once, in order, and not again after "Got it".
- Guide page renders; both "show again" actions reset the right keys.
- Light theme only (dark mode was removed).

### Suggested split into sessions

1. **Launch code**: items 1, 2, 5, 6 (release signing, icon, policy pages and links, paywall hygiene).
2. **Account deletion**: item 4, after the data decision.
3. **Intro, tooltips and guide**: section B (touches router, home, expense detail, profile; does not overlap with 1 or 2 except `profile_page.dart`, so merge order matters).
