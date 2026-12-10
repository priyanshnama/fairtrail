import 'package:fairtrail/core/design_system/tokens/app_theme.dart';
import 'package:fairtrail/features/auth/application/auth_providers.dart';
import 'package:fairtrail/features/auth/presentation/auth_page.dart';
import 'package:fairtrail/features/auth/presentation/splash_view.dart';
import 'package:fairtrail/features/family/application/family_providers.dart';
import 'package:fairtrail/features/family/presentation/family_setup_page.dart';
import 'package:fairtrail/features/invite/application/invite_providers.dart';
import 'package:fairtrail/features/invite/presentation/join_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fakes.dart';

Future<void> _pump(WidgetTester tester, Widget home, ThemeData theme) async {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final families = FakeFamilyRepository();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
        familyRepositoryProvider.overrideWithValue(families),
        inviteRepositoryProvider.overrideWithValue(
          FakeInviteRepository(families),
        ),
      ],
      child: MaterialApp(theme: theme, home: home),
    ),
  );
}

void main() {
  for (final (name, theme) in [
    ('light', AppTheme.light()),
    ('dark', AppTheme.dark()),
  ]) {
    group(name, () {
      testWidgets('sign-in shows warm headline and privacy line', (t) async {
        await _pump(t, const AuthPage(), theme);
        expect(find.textContaining('fair, shared record'), findsOneWidget);
        expect(find.textContaining('never post'), findsOneWidget);
        expect(find.text('Continue with Google'), findsOneWidget);
        expect(t.takeException(), isNull);
      });

      testWidgets('family setup renders both sections', (t) async {
        await _pump(t, const FamilySetupPage(), theme);
        expect(find.text("Let's set up your family"), findsOneWidget);
        expect(find.text('The other parent invited me'), findsOneWidget);
        expect(t.takeException(), isNull);
      });

      testWidgets('join page renders', (t) async {
        await _pump(t, const JoinPage(), theme);
        expect(find.text('Join family'), findsOneWidget);
        expect(t.takeException(), isNull);
      });

      testWidgets('splash shows spinner, then retry when failed', (t) async {
        await _pump(t, const SplashView(), theme);
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        var retried = 0;
        await _pump(
          t,
          SplashView(failed: true, onRetry: () => retried++),
          theme,
        );
        await t.tap(find.text('Try again'));
        expect(retried, 1);
      });
    });
  }
}
