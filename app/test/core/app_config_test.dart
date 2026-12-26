import 'package:fairtrail/core/config/app_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('push notifications stay off unless a build turns them on', () {
    // Nothing sends pushes yet, so a normal build must not ask users to
    // enable them. See AppConfig.pushEnabled.
    expect(AppConfig.pushEnabled, isFalse);
  });
}
