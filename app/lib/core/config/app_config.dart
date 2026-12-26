/// Build-time settings. Override with `--dart-define=SUPABASE_URL=...`.
///
/// The defaults are the public project URL and publishable key. Both are safe
/// to ship in the app (access is controlled by row-level security). Never put
/// the Supabase secret key here or anywhere in this repo.
class AppConfig {
  const AppConfig._();

  static const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://fqhqalyylxusoekuiyai.supabase.co',
  );

  static const supabaseKey = String.fromEnvironment(
    'SUPABASE_KEY',
    defaultValue: 'sb_publishable_RbhBarDa5b7xB5AwIghbDg_LL0oPfoX',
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
