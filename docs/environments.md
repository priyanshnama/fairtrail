# Environments: dev and prod

Fairtrail has two backends. Keeping them apart is what stops development work
from damaging real families' records.

| | prod | dev |
| --- | --- | --- |
| Purpose | Real families | Development and testing |
| Supabase project | `fairtrail` | `fairtrail-dev` |
| Project ref | `fqhqalyylxusoekuiyai` | `jacairgvuaoinavczodb` |
| Region | Singapore | Tokyo |
| Android package | `dev.priyanshnama.fairtrail` | `dev.priyanshnama.fairtrail.dev` |
| Name on the phone | Fairtrail | Fairtrail Dev |
| Build flavour | `prod` | `dev` (the default) |
| Record signing key | `k1` | `dev1` |
| Verifiable on the public page | Yes | No (see below) |
| Backed up | Daily, to R2 | No |

Both projects are in the `ganax` Supabase organisation. Google sign-in, Firebase
and Crashlytics use one Google Cloud project (`fairtrail-2026`) for both: they
hold no ledger data, so a second one would add work without adding safety.

## Which backend a build uses

The app has two build flavours, and the backend follows the flavour
(`app/lib/core/config/app_config.dart`), so the package name and the backend
can never disagree:

- **`dev`** is the default. `flutter run`, `flutter build` with no flavour, and
  tests all use the dev backend.
- **`prod`** has to be asked for with `--flavor prod`. Only this build talks to
  real data, and only this build goes to Google Play.

```bash
cd app && flutter run                                   # dev app, dev data
cd app && flutter build apk --release                   # dev app as a release build
cd app && flutter build apk --release --flavor prod     # the real app, prod data
cd app && flutter build appbundle --release --flavor prod   # upload this to Play
```

Outputs are named by flavour: `app-dev-release.apk`, `app-prod-release.apk`,
`bundle/prodRelease/app-prod-release.aab`.

The two builds install side by side. The dev one is called **Fairtrail Dev** and
shows a **DEV** ribbon in the top-left corner of every screen. No ribbon means
real data.

Google sign-in needs one Android sign-in client per package and signing key, in
Google Cloud project `fairtrail-2026`. Today both packages have one for this
Mac's debug key ("Fairtrail prod Android (debug key)" and "Fairtrail dev Android
(debug key)"). The prod package still needs one each for the upload key and the
Play App Signing key before release.

`app/android/app/google-services.json` (never committed) must list both
packages; Firebase has an app registered for each.

## Changing the backend: local, then dev, then prod

The repo is linked to **prod** (`supabase/.temp/project-ref`), so a bare
`--remote` means prod. Always name dev by its ref.

1. Local: `supabase/tests/run_local.sh` and `deno test supabase/functions`.
2. Dev:
   ```bash
   supabase db push --remote=jacairgvuaoinavczodb --dry-run
   supabase db push --remote=jacairgvuaoinavczodb
   supabase functions deploy --remote=jacairgvuaoinavczodb
   ```
   Then exercise the change with a dev build.
3. Prod, only after dev is right:
   ```bash
   supabase db push --remote --dry-run
   supabase db push --remote
   supabase functions deploy --remote
   ```

## Rules once real families exist

- **No hand edits on prod.** No SQL editor changes, no test users, no trial
  runs. Every change is a migration file that has already run on dev.
- **Never drop or rename in the same release that stops using something.** Old
  app versions stay on phones for weeks. Add the new thing, ship the app, and
  remove the old thing in a later migration.
- **Test accounts and experiments live on dev.** That includes deleting
  accounts, forcing limits and simulating a second parent.
- **Prod needs Supabase Pro** before real users (no pausing, platform backups),
  and the daily backup workflow must stay green.

## What dev does not have

- **Public verification.** The verify page and the published keys belong to
  prod. A record signed on dev carries a verify link that answers "Certificate
  not found". That is deliberate: dev records must never look genuine.
- **Play purchases.** No Play service account is set on either project yet.
- **Backups.** Dev data is disposable.
- **Push.** Off everywhere for now (`AppConfig.pushEnabled`).

## Secrets

Each project has its own `RECORD_SIGNING_KEY` and `RECORD_KEY_ID`, generated
straight into its secrets and stored nowhere else. Dev's public half, for
reference only: `{"kty":"OKP","crv":"Ed25519","x":"MY4FUiYmxbw6zzeKTcrVyQcXrIYSoG9jAb973PrRatg"}`.
Never copy a secret from prod to dev or the other way.
