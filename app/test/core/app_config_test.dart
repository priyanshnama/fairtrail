import 'package:fairtrail/core/config/app_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('push notifications stay off unless a build turns them on', () {
    // Nothing sends pushes yet, so a normal build must not ask users to
    // enable them. See AppConfig.pushEnabled.
    expect(AppConfig.pushEnabled, isFalse);
  });

  group('environments', () {
    test('a build that is not the prod flavour talks to the dev backend', () {
      // Tests and plain `flutter run` must never touch real families.
      expect(AppConfig.environment, 'dev');
      expect(AppConfig.isProd, isFalse);
      expect(AppConfig.supabaseUrl, AppConfig.devSupabaseUrl);
      expect(AppConfig.supabaseKey, AppConfig.devSupabaseKey);
    });

    test('dev and prod are different projects with public keys only', () {
      expect(AppConfig.devSupabaseUrl, isNot(AppConfig.prodSupabaseUrl));
      expect(AppConfig.devSupabaseKey, isNot(AppConfig.prodSupabaseKey));
      for (final key in [AppConfig.devSupabaseKey, AppConfig.prodSupabaseKey]) {
        expect(key, startsWith('sb_publishable_'));
      }
    });
  });
}
