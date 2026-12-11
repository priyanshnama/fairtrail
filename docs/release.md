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
flutter build appbundle --release   # upload this .aab to Play
flutter build apk --release         # optional, for installing on a device
```

Output: `app/build/app/outputs/bundle/release/app-release.aab`.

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
- Add both SHA-1 values to the Android OAuth client (package `app.ganax.fairtrail`) in Google Cloud Console > APIs and Services > Credentials. Also publish the OAuth consent screen (not left in Testing) so real users can sign in.
- The debug key's SHA-1 stays on the client for development.

## 5. Pre-release checklist

- [ ] `android/key.properties` exists, build log shows no debug-signing warning.
- [ ] `versionCode` is higher than the last upload.
- [ ] Release APK tested on a device: Google sign-in, create family, add expense with receipt photo, approve/dispute, notifications prompt, paywall (no "Test: export" button), restore purchases.
- [ ] Play App Signing SHA-1 added to the Android OAuth client; consent screen published.
- [ ] Play Console products `export_single`, `pro_monthly`, `pro_yearly` created and active; licence tester account added.
- [ ] Privacy policy and terms published at https://fairtrail.ganax.app/privacy and /terms with the reviewed text (landing pages currently hold DRAFT text), and the URLs entered in the Play listing.
- [ ] Account deletion page (https://fairtrail.ganax.app/delete-account) finalised; URL entered in the Data safety form.
- [ ] Data safety form and content rating completed.
- [ ] Launcher icon and splash replaced with final artwork (current ones are placeholders; regenerate with `dart run flutter_launcher_icons` and `dart run flutter_native_splash:create`).
- [ ] No copy anywhere claims the record is court-approved or admissible.
- [ ] `google-services.json` is added locally only if push is wanted, and is never committed.
