import 'package:fairtrail/core/design_system/atoms/pill_button.dart';
import 'package:fairtrail/core/design_system/molecules/empty_state_card.dart';
import 'package:fairtrail/core/design_system/molecules/expense_card.dart';
import 'package:fairtrail/core/design_system/organisms/app_bottom_bar.dart';
import 'package:fairtrail/features/auth/application/auth_providers.dart';
import 'package:fairtrail/features/expenses/application/expense_providers.dart';
import 'package:fairtrail/features/family/application/family_providers.dart';
import 'package:fairtrail/features/home/presentation/home_page.dart';
import 'package:fairtrail/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fakes.dart';

void main() {
  Future<void> pumpHome(WidgetTester tester, {required bool dark}) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.platformBrightnessTestValue = dark
        ? Brightness.dark
        : Brightness.light;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final fam = FakeFamilyRepository();
    await fam.createFamily(splitA: 50, childNames: ['Ava']);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(
            FakeAuthRepository(userId: 'user-1'),
          ),
          familyRepositoryProvider.overrideWithValue(fam),
          ledgerRepositoryProvider.overrideWithValue(FakeLedgerRepository()),
        ],
        child: const FairtrailApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';

    testWidgets('empty home ($mode): header, invite, actions, bar', (
      tester,
    ) async {
      await pumpHome(tester, dark: dark);
      expect(find.byType(HomePage), findsOneWidget);
      expect(find.text("Ava's expenses"), findsOneWidget);
      expect(find.text('Invite the other parent'), findsOneWidget);
      expect(find.text('Search'), findsWidgets);
      expect(find.text('Export PDF'), findsOneWidget);
      expect(find.text('Recent'), findsOneWidget);
      expect(find.byType(EmptyStateCard), findsOneWidget);
      expect(find.text('Log your first expense'), findsOneWidget);
      expect(find.byType(AppBottomBar), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('home ($mode) lists a logged expense as a card', (
      tester,
    ) async {
      await pumpHome(tester, dark: dark);
      await tester.tap(find.byIcon(Icons.add));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('amount')), '12.50');
      final save = find.widgetWithText(PillButton, 'Save expense');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(find.byType(ExpenseCard), findsOneWidget);
      // The first-expense card goes away once there is an expense.
      expect(find.byType(EmptyStateCard), findsNothing);
      expect(find.text('Log your first expense'), findsNothing);
      expect(find.text('Pending'), findsOneWidget);
      expect(find.text(r'$12.50'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('first-expense card: Add expense opens the add flow', (
    tester,
  ) async {
    await pumpHome(tester, dark: false);
    expect(
      find.textContaining('attach a photo of the receipt'),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(PillButton, 'Add expense'));
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsNothing);
    expect(find.byKey(const Key('amount')), findsOneWidget);
  });

  testWidgets('bottom bar opens search', (tester) async {
    await pumpHome(tester, dark: false);
    await tester.tap(
      find.descendant(
        of: find.byType(AppBottomBar),
        matching: find.text('Expenses'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsNothing);
  });

  testWidgets('profile page lists settings and ends with sign out', (
    tester,
  ) async {
    await pumpHome(tester, dark: false);
    await tester.tap(
      find.descendant(
        of: find.byType(AppBottomBar),
        matching: find.text('Profile'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsOneWidget);
    final signOut = tester.getTopLeft(find.text('Sign out')).dy;
    expect(signOut, greaterThan(tester.getTopLeft(find.text('Settings')).dy));
    expect(
      signOut,
      greaterThan(tester.getTopLeft(find.text('Recurring expenses')).dy),
    );
  });
}
