# Releasing Fairtrail to Google Play

Everything here that involves a password or a keystore is done by you, on your machine. Never commit `android/key.properties`, `*.jks` or `*.keystore` (all git-ignored). Keep the keystore and its passwords in a password manager plus an offline backup: if you lose the upload key you must go through Play support to reset it.

## 1. Create the upload keystore (once, you run this)

Pick a location outside the repo, for example `~/keys/`:

```bash
mkdir -p ~/keys
keytool -genkey -v -keystore ~/keys/fairtrail-upload.jks \
  -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

`keytool` asks for the store password, key password and your name and organisation. Remember the passwords; nobody else sees them.

## 2. Fill in `android/key.properties`

Create `app/android/key.properties` (git-ignored) with:

```properties
storePassword=<the store password you chose>
keyPassword=<the key password you chose>
keyAlias=upload
storeFile=/Users/<you>/keys/fairtrail-upload.jks
```

`storeFile` should be an absolute path. Without this file, release builds still work but are signed with the debug key and Gradle prints a warning; such a build cannot be uploaded to Play.

## 3. Build

```bash
cd app
flutter build appbundle --release --flavor prod   # upload this .aab to Play
flutter build apk --release --flavor prod         # optional, for installing on a device
```

Output: `app/build/app/outputs/bundle/prodRelease/app-prod-release.aab`. Always pass `--flavor prod`: without it you get the dev app (see `docs/environments.md`).

Version: set `version: 1.0.0+1` in `app/pubspec.yaml`. The part before `+` is `versionName`, the number after is `versionCode`. Every upload to Play needs a higher `versionCode` than the last one.

R8 minification and resource shrinking are on for release; extra rules are in `app/android/app/proguard-rules.pro`. After any dependency change, install the release APK on a real device and check sign-in, adding an expense with a photo, notifications and the paywall before uploading.

## 4. SHA-1 fingerprints for Google sign-in

Google sign-in on Android checks the signing certificate. The Android OAuth client in Google Cloud Console needs the SHA-1 of every key that signs a build users run.

- Upload key (your local release builds and sideloaded APKs):

  ```bash
  keytool -list -v -keystore ~/keys/fairtrail-upload.jks -alias upload
  ```

  Copy the `SHA1:` line.
- Play App Signing key (what users who install from Play actually get): after the first upload, open Play Console > your app > Test and release > App integrity > App signing, and copy the SHA-1 under "App signing key certificate".
- Add both SHA-1 values to the Android OAuth client (package `dev.priyanshnama.fairtrail`) in Google Cloud Console > APIs and Services > Credentials. Also publish the OAuth consent screen (not left in Testing) so real users can sign in.
- The debug key's SHA-1 stays on the client for development.

## 5. Pre-release checklist

- [ ] `android/key.properties` exists, build log shows no debug-signing warning.
- [ ] `versionCode` is higher than the last upload.
- [ ] Release APK tested on a device: Google sign-in, create family, add expense with receipt photo, approve/dispute, notifications prompt, paywall, 7-day trial, signed export (open its link and check it on /verify), restore purchases.
- [ ] Android sign-in clients exist for the prod package `dev.priyanshnama.fairtrail`. Done for this Mac's debug key ("Fairtrail prod Android (debug key)", 2026-12-26). Still needed: one each for the upload key and the Play App Signing key. The consent screen is still in Testing mode, so only listed test users can sign in: publish it before real users.
- [ ] Play Console products `pro_monthly` and `pro_yearly` created and active (`export_single` removed or left inactive); licence tester account added.
- [ ] Freemium backend set up (section 6 below).
- [ ] Privacy policy and terms published at https://fairtrail.ganax.app/privacy and /terms with the reviewed text (landing pages currently hold DRAFT text), and the URLs entered in the Play listing.
- [ ] Account deletion: in-app flow tested on a device with a throwaway account (solo family erased; two-parent family kept for the other parent); contact address added to https://fairtrail.ganax.app/delete-account; URL entered in the Data safety form.
- [ ] Data safety form and content rating completed.
- [ ] No copy anywhere claims the record is court-approved or admissible.
- [ ] `google-services.json` (Firebase project `fairtrail-2026`, app `dev.priyanshnama.fairtrail`) is in `app/android/app/` for the release build, so crash reports are sent, and is never committed. Without it the app builds and runs but reports nothing.
- [ ] Crashlytics receives a test crash from a release build (Firebase console > Crashlytics).
- [ ] Privacy policy and Data safety form list crash logs and device identifiers collected by Firebase Crashlytics.
- [ ] Supabase project is on the Pro plan (no pausing, daily backups) before real users, and the daily backup workflow is green.

## 6. Freemium backend setup (owner only)

These need secrets and consoles, so they are done by hand. Never commit any of them.

1. **Signing key.** Done on 2026-12-26: key `k1` signs records. Its private half
   exists only in the Supabase function secrets (`RECORD_SIGNING_KEY`,
   `RECORD_KEY_ID`); it was generated straight into them and there is no other
   copy. Its public half is in `landing/keys/record-keys.json`. If the secret is
   ever lost or leaked, generate a new key with
   `deno run supabase/scripts/gen_record_key.ts k2`, set the two secrets, and
   add the new public entry to that file. Never remove an old entry: records
   signed with it must keep verifying.
2. **Play service account.** In Google Cloud create a service account, grant it access in Play Console > Users and permissions (view financial data / manage orders), download its JSON key and run
   `supabase secrets set PLAY_SERVICE_ACCOUNT='<json>' WEBHOOK_SECRET='<random>'`.
3. **Deploy** the migrations (`20261211000008`, `20261211000009`) and functions: `supabase functions deploy verify-purchase refresh-entitlements issue-record` and `supabase functions deploy verify-record --no-verify-jwt`.
4. **Daily re-check.** Schedule `refresh-entitlements` once a day (Supabase cron or any scheduler) with header `x-webhook-secret`. Renewals and cancellations can lag up to a day.
5. **Existing families.** Families that already hold more than one child keep them; they just cannot add more on the free plan.
6. **Real tests** (cannot be automated): buy Pro with a licence tester account and confirm the family unlocks; start a trial; export, scan the QR code, confirm the verify page says "Certificate is genuine", paste the appendix into its recompute box.

The signature proves the ledger is unchanged since issue; it does not claim legal weight. Keep the wording "tamper-evident" and "independently verifiable".
