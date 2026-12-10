import 'package:fairtrail/core/design_system/atoms/pill_button.dart';
import 'package:fairtrail/main.dart';
import 'package:fairtrail/features/auth/application/auth_providers.dart';
import 'package:fairtrail/features/expenses/application/expense_providers.dart';
import 'package:fairtrail/features/family/application/family_providers.dart';
import 'package:fairtrail/features/auth/presentation/auth_page.dart';
import 'package:fairtrail/features/family/presentation/family_setup_page.dart';
import 'package:fairtrail/features/home/presentation/home_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fakes.dart';

void main() {
  Future<void> pumpApp(
    WidgetTester tester,
    FakeAuthRepository auth,
    FakeFamilyRepository fam,
  ) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(auth),
          familyRepositoryProvider.overrideWithValue(fam),
          ledgerRepositoryProvider.overrideWithValue(FakeLedgerRepository()),
        ],
        child: const FairtrailApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('signed out user lands on sign in', (tester) async {
    await pumpApp(tester, FakeAuthRepository(), FakeFamilyRepository());
    expect(find.byType(AuthPage), findsOneWidget);
  });

  testWidgets('new user goes Google sign in -> family setup -> home', (
    tester,
  ) async {
    final auth = FakeAuthRepository();
    final fam = FakeFamilyRepository();
    await pumpApp(tester, auth, fam);

    await tester.tap(
      find.widgetWithText(OutlinedButton, 'Continue with Google'),
    );
    await tester.pumpAndSettle();
    expect(find.byType(FamilySetupPage), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, "Child's name"),
      'Ava',
    );
    await tester.tap(find.widgetWithText(PillButton, 'Continue'));
    await tester.pumpAndSettle();

    expect(find.byType(HomePage), findsOneWidget);
    expect(find.textContaining('Ava'), findsOneWidget);
  });

  testWidgets('returning user with a family opens straight on home', (
    tester,
  ) async {
    final fam = FakeFamilyRepository();
    await fam.createFamily(splitA: 60, childNames: ['Ava']);
    await pumpApp(tester, FakeAuthRepository(userId: 'user-1'), fam);
    expect(find.byType(HomePage), findsOneWidget);
    expect(find.text("Ava's expenses"), findsOneWidget);
  });

  testWidgets('signing out returns to sign in', (tester) async {
    final fam = FakeFamilyRepository();
    await fam.createFamily(splitA: 50, childNames: ['Ava']);
    await pumpApp(tester, FakeAuthRepository(userId: 'user-1'), fam);

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(find.byType(AuthPage), findsOneWidget);
  });
}
