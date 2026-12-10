# Notifications (new expense, approval, dispute, paid): plan

Goal: the other parent gets a push when an expense is logged, approved, disputed (the text says a reason was given, never the reason) or marked paid. Tap opens that expense. Logging and the app still work solo, with no push configured, and with notifications switched off.

## Delivery mechanism: decision

| Option | Reaches a closed app | New vendor | Verdict |
| --- | --- | --- | --- |
| A. Supabase Realtime, in-app only | No (socket dies when app is backgrounded/killed on Android) | None | Not enough alone: the other parent mostly is not looking at the app |
| B. Poll on a schedule (WorkManager) | Roughly, delayed 15+ min, battery cost, flaky on OEM Android | None | Poor UX, more native code |
| C. **FCM as delivery transport**, triggered from Supabase | Yes | Firebase (transport only) | **Chosen** |
| D. Email via Supabase | Yes | Mail provider | Slow, not "notification", still needs a sender account |

**Chosen: C, with a Realtime-free fallback.** Android only delivers to a closed app through Google's push channel, so FCM is the only realistic transport. It carries a message and nothing else: Firebase stores no ledger data, no balances, no users. Supabase stays the only backend and database (`device_tokens` and the outbox live in Postgres). This matches the existing ARCHITECTURE line "Firebase may be added alongside Supabase, not as a database". **Needs owner approval before shipping** (new Google dependency, Firebase project, `google-services.json`).

Fallback when FCM is not configured or the user declines permission: nothing breaks. The app already refreshes the ledger on pull-to-refresh and open; the foreground FCM handler also invalidates the ledger so an open app updates live. No Realtime subscription is added in V1.

## Flow

1. App registers its FCM token via `register_device_token` (RPC, security definer, token claimed by the caller).
2. `AFTER INSERT` trigger on `events` finds the *other* family member. If they have at least one device token and the event type is one of the four, it inserts a row in `notification_outbox` (kind, expense id, `has_reason`). Solo families: no row. Wrapped in an exception handler so a notification problem can never fail a ledger insert. No UPDATE/DELETE of events anywhere.
3. A Supabase Database Webhook (INSERT on `notification_outbox`) calls the Edge Function `notify-outbox`. It loads the recipient's tokens with the service role, sends via FCM HTTP v1, deletes tokens FCM reports as unregistered, stamps `sent_at`.
4. Tap: FCM `data.expense_id` -> app opens `/expenses/<id>` once signed in and the family has loaded.

## Privacy and wording

Server-built text only, from the event kind. No amounts, descriptions, categories, names or dispute text ever leave Postgres for FCM or the lock screen. A Google-held message shows: "New expense logged", "An expense was approved", "An expense was disputed. A reason was given.", "An expense was marked paid." Title "Fairtrail". No legal claims. Amount display is not offered in V1 (that would be the "user choice"; deferred, see Not now).

## App (features/notifications)

- `data/push_service.dart`: `PushService` interface (permission state, `enable()` returning token, token refresh, opened/foreground streams, initial message) + `FcmPushService` (firebase_messaging). Firebase init failure (no config) = service reports `unavailable`.
- `data/device_token_repository.dart`: only code calling Supabase for tokens (RPCs).
- `application/`: `NotificationsController` (state: unavailable / off / on / denied; enable; disable on sign-out), `NotificationOpener` (holds a pending expense id until the family is loaded, then navigates), providers.
- `presentation/notifications_banner.dart`: card on Home: "Get a heads-up when the other parent logs or responds". Permission prompt only after tapping Enable (not at launch); hidden once on, denied, unavailable, or "Not now" for the session.
- Edits to shared files, additive: `home_page.dart` (banner + unregister before sign-out), `main.dart` (override service, init opener), `pubspec.yaml` (firebase_core, firebase_messaging), `AndroidManifest.xml` (POST_NOTIFICATIONS), Gradle (apply google-services only if `google-services.json` exists, so builds work without it).

## Tests

- SQL (`supabase/tests/30_notifications.sql`, in `run_local.sh`): RLS on `device_tokens` (own rows only), claim moves a token, outbox row per type for the other parent only, none for solo/no-token, `has_reason`, outbox not readable by clients, trigger failure never blocks an insert, events still append-only.
- Dart with fakes: controller states, opener deferral and navigation, banner widget, repository calls.
- Deno message builder test file included but not run here (no deno installed).

## Owner setup by hand (cannot be done here)

1. Approve FCM as delivery transport.
2. Create a Firebase project; add Android app `app.ganax.fairtrail`; download `google-services.json` into `app/android/app/` (gitignored). Add the SHA-1 only if later needed.
3. Firebase console > Project settings > Service accounts > generate key. Store the JSON as Supabase secret: `supabase secrets set FCM_SERVICE_ACCOUNT="$(cat key.json)"` and `supabase secrets set WEBHOOK_SECRET=<random>`. Never commit it.
4. Apply migration `20261210000006_notifications.sql` by hand.
5. `supabase functions deploy notify-outbox --no-verify-jwt`.
6. Dashboard > Database > Webhooks: create webhook on `notification_outbox`, INSERT, HTTP request to the function URL, header `x-webhook-secret: <WEBHOOK_SECRET>`.
7. Test on a physical Android 13+ phone from a build including `google-services.json`.

## Not now

Amount in the notification (opt-in), per-type mute settings, `expense_corrected` notifications, iOS/APNs, Realtime in-app updates, retries beyond one attempt, an outbox sweeper for missed webhooks.
