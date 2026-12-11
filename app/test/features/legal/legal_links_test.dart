import 'package:fairtrail/core/design_system/tokens/app_theme.dart';
import 'package:fairtrail/features/auth/application/auth_providers.dart';
import 'package:fairtrail/features/auth/presentation/auth_page.dart';
import 'package:fairtrail/features/legal/application/legal_links.dart';
import 'package:fairtrail/features/profile/presentation/profile_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fakes.dart';

void main() {
  testWidgets('sign-in screen links open privacy and terms', (t) async {
    final opened = <Uri>[];
    t.view.physicalSize = const Size(800, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
          urlOpenerProvider.overrideWithValue((u) async {
            opened.add(u);
            return true;
          }),
        ],
        child: MaterialApp(theme: AppTheme.light(), home: const AuthPage()),
      ),
    );
    await t.tap(find.text('Privacy'));
    await t.tap(find.text('Terms'));
    expect(opened, [LegalLinks.privacy, LegalLinks.terms]);
  });

  test('policy URLs are https on the landing site', () {
    expect(
      LegalLinks.privacy.toString(),
      'https://fairtrail.ganax.app/privacy',
    );
    expect(LegalLinks.terms.toString(), 'https://fairtrail.ganax.app/terms');
  });

  testWidgets('profile has a Privacy and terms row that opens the links', (
    t,
  ) async {
    final opened = <Uri>[];
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
          urlOpenerProvider.overrideWithValue((u) async {
            opened.add(u);
            return true;
          }),
        ],
        child: MaterialApp(theme: AppTheme.light(), home: const ProfilePage()),
      ),
    );
    await t.pump();
    await t.tap(find.text('Privacy and terms'));
    await t.pumpAndSettle();
    await t.tap(find.text('Privacy policy'));
    await t.pumpAndSettle();
    expect(opened, [LegalLinks.privacy]);
  });
}
