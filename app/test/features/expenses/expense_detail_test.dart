import 'package:fairtrail/core/design_system/atoms/pill_button.dart';
import 'package:fairtrail/domain/events/event_type.dart';
import 'package:fairtrail/domain/events/expense_payload.dart';
import 'package:fairtrail/features/auth/application/auth_providers.dart';
import 'package:fairtrail/features/expenses/application/expense_providers.dart';
import 'package:fairtrail/features/expenses/presentation/expense_detail_page.dart';
import 'package:fairtrail/features/family/application/family_providers.dart';
import 'package:fairtrail/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fakes.dart';

late FakeLedgerRepository ledger;

String _payload(
  int amount, {
  String category = 'school',
  String? categoryLabel,
}) => buildExpensePayload(
  amountMinor: amount,
  currency: 'USD',
  date: DateTime(2026, 12, 1),
  childId: 'c0',
  category: category,
  categoryLabel: categoryLabel,
  payerSharePercent: 60,
  description: 'School trip',
);

Future<void> _open(
  WidgetTester tester, {
  String payer = 'user-1',
  String? payload,
}) async {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final fam = FakeFamilyRepository();
  await fam.createFamily(splitA: 60, childNames: ['Ava']);
  ledger = FakeLedgerRepository();
  await ledger.addExpense(
    familyId: 'fam-1',
    actorId: payer,
    payload: payload ?? _payload(2550),
  );

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(
          FakeAuthRepository(userId: 'user-1'),
        ),
        familyRepositoryProvider.overrideWithValue(fam),
        ledgerRepositoryProvider.overrideWithValue(ledger),
        receiptPickerProvider.overrideWithValue(FakeReceiptPicker()),
      ],
      child: const FairtrailApp(),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('School trip'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('home row opens the detail with values and the trail', (
    tester,
  ) async {
    await _open(tester);
    expect(find.byType(ExpenseDetailPage), findsOneWidget);
    expect(find.text(r'$25.50'), findsWidgets);
    expect(find.text('Created'), findsOneWidget);
    expect(find.text('You · 2026-12-10 08:01 UTC'), findsOneWidget);
    expect(find.text('No receipt attached.'), findsOneWidget);
    expect(find.text('Nothing here can be edited or deleted'), findsOneWidget);
  });

  testWidgets('correcting appends a linked event; the original stays', (
    tester,
  ) async {
    await _open(tester);
    await tester.tap(find.text('Correct'));
    await tester.pumpAndSettle();

    final amount = find.byKey(const Key('amount'));
    expect(
      tester.widget<TextFormField>(amount).controller!.text,
      '25.50',
    ); // prefilled
    await tester.enterText(amount, '30');
    final save = find.widgetWithText(PillButton, 'Save correction');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(ledger.events.length, 2);
    final c = ledger.events.last;
    expect(c.type, EventType.expenseCorrected);
    expect(c.refEventId, 'event-1');
    expect(c.payloadMap['amount_minor'], 3000);

    // Back on the detail: new value, trail shows original and correction.
    expect(find.byType(ExpenseDetailPage), findsOneWidget);
    expect(find.text('Created (original)'), findsOneWidget);
    expect(find.text('Corrected'), findsOneWidget);
    expect(find.textContaining('was \$25.50'), findsOneWidget);
  });

  testWidgets('correcting keeps a custom category selected and saved', (
    tester,
  ) async {
    await _open(
      tester,
      payload: _payload(
        2550,
        category: 'custom:swim-club',
        categoryLabel: 'Swim Club',
      ),
    );
    expect(find.text('Swim Club · Ava'), findsOneWidget);

    await tester.tap(find.text('Correct'));
    await tester.pumpAndSettle();
    final chip = find.byKey(const Key('category-custom:swim-club'));
    expect(chip, findsOneWidget); // listed even though it is not a fixed one
    expect(tester.widget<ChoiceChip>(chip).selected, isTrue);

    await tester.enterText(find.byKey(const Key('amount')), '30');
    final save = find.widgetWithText(PillButton, 'Save correction');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();

    final p = ledger.events.last.payloadMap;
    expect(ledger.events.last.type, EventType.expenseCorrected);
    expect(p['category'], 'custom:swim-club');
    expect(p['category_label'], 'Swim Club');
  });

  testWidgets('the other parent cannot correct, and is labelled as such', (
    tester,
  ) async {
    await _open(tester, payer: 'someone-else');
    expect(find.text('Correct'), findsNothing);
    expect(find.textContaining('Other parent ·'), findsOneWidget);
  });
}
