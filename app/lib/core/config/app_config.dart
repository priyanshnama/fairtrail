/// Build-time settings.
///
/// There are two backends (see `docs/environments.md`):
///   * **prod**: the Supabase project real families use.
///   * **dev**: a separate project for development and testing.
///
/// The backend follows the build flavour, so the package name and the backend
/// can never disagree: `--flavor prod` is the real app on the prod backend, and
/// everything else is dev. That includes `flutter run` with no flavour (dev is
/// the default flavour in `pubspec.yaml`) and tests, so day-to-day work can
/// never touch real data.
///
/// The URLs and publishable keys below are public and safe to ship in the app
/// (access is controlled by row-level security). Never put a Supabase secret
/// key here or anywhere in this repo.
class AppConfig {
  const AppConfig._();

  /// Set by Flutter from `--flavor`. Empty in tests.
  static const _flavor = String.fromEnvironment('FLUTTER_APP_FLAVOR');

  /// `prod` or `dev`. Anything that is not explicitly prod is dev.
  static const environment = _flavor == 'prod' ? 'prod' : 'dev';

  static const isProd = environment == 'prod';

  static const prodSupabaseUrl = 'https://fqhqalyylxusoekuiyai.supabase.co';
  static const prodSupabaseKey =
      'sb_publishable_RbhBarDa5b7xB5AwIghbDg_LL0oPfoX';
  static const devSupabaseUrl = 'https://jacairgvuaoinavczodb.supabase.co';
  static const devSupabaseKey =
      'sb_publishable_634yGjjnaRXBfbwGPhMzow_TlNDf1CS';

  /// `--dart-define=SUPABASE_URL=...` still overrides the environment's value.
  static const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: isProd ? prodSupabaseUrl : devSupabaseUrl,
  );

  static const supabaseKey = String.fromEnvironment(
    'SUPABASE_KEY',
    defaultValue: isProd ? prodSupabaseKey : devSupabaseKey,
  );

  /// Google **Web** OAuth client id (the one registered with Supabase). The
  /// Android account picker requests ID tokens for this audience. Public.
  static const googleWebClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
    defaultValue: '770072614009-8bl5lcdmbqlpoqk7f1i46csr2s3utkoh.apps.googleusercontent.com',
  );

  /// Push notifications are built but not shipped: nothing sends them yet (the
  /// `notify-outbox` function is not deployed and has no FCM credentials). Off
  /// by default so the app never asks people to turn on notifications that
  /// would not arrive. Turn on with `--dart-define=PUSH_ENABLED=true` once the
  /// sending side is live. Reminders for recurring expenses are local to the
  /// phone and do not depend on this.
  static const pushEnabled = bool.fromEnvironment('PUSH_ENABLED');
}
