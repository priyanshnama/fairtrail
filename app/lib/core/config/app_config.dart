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
}
