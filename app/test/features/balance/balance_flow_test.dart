import 'package:fairtrail/core/design_system/atoms/pill_button.dart';
import 'package:fairtrail/features/auth/application/auth_providers.dart';
import 'package:fairtrail/features/expenses/application/expense_providers.dart';
import 'package:fairtrail/features/family/application/family_providers.dart';
import 'package:fairtrail/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fakes.dart';

Future<void> _addExpense(WidgetTester tester, String amount) async {
  await tester.tap(find.text('Add expense'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byKey(const Key('amount')), amount);
  final save = find.widgetWithText(PillButton, 'Save expense');
  await tester.ensureVisible(save);
  await tester.tap(save);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('solo parent sees the balance and it updates on each expense', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final fam = FakeFamilyRepository();
    await fam.createFamily(splitA: 60, childNames: ['Ava']);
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

    // Nothing logged yet: no balance card.
    expect(find.text('Balance'), findsNothing);

    // $25.50 at 60/40: the other parent's 40% share is $10.20.
    await _addExpense(tester, '25.50');
    expect(find.text('Balance'), findsOneWidget);
    expect(find.text(r'Other parent owes you $10.20'), findsOneWidget);

    await _addExpense(tester, '25.50');
    expect(find.text(r'Other parent owes you $20.40'), findsOneWidget);
  });
}
