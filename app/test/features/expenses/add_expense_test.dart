import 'dart:convert';

import 'package:fairtrail/domain/events/expense_payload.dart';
import 'package:fairtrail/features/auth/application/auth_providers.dart';
import 'package:fairtrail/features/expenses/application/expense_providers.dart';
import 'package:fairtrail/features/expenses/data/receipt_image.dart';
import 'package:fairtrail/features/family/application/family_providers.dart';
import 'package:fairtrail/features/home/presentation/home_page.dart';
import 'package:fairtrail/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fakes.dart';

late FakeLedgerRepository ledger;
late FakeReceiptPicker picker;

Future<void> _openAddExpense(
  WidgetTester tester, {
  int splitA = 60,
  List<String> children = const ['Ava'],
}) async {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final fam = FakeFamilyRepository();
  await fam.createFamily(splitA: splitA, childNames: children);
  ledger = FakeLedgerRepository();
  picker = FakeReceiptPicker();

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(
          FakeAuthRepository(userId: 'user-1'),
        ),
        familyRepositoryProvider.overrideWithValue(fam),
        ledgerRepositoryProvider.overrideWithValue(ledger),
        receiptPickerProvider.overrideWithValue(picker),
      ],
      child: const FairtrailApp(),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('Add expense'));
  await tester.pumpAndSettle();
}

final _save = find.widgetWithText(FilledButton, 'Save expense');

Future<void> _tapSave(WidgetTester tester) async {
  await tester.ensureVisible(_save);
  await tester.tap(_save);
  await tester.pumpAndSettle();
}

Map<String, dynamic> _savedPayload() =>
    jsonDecode(ledger.events.single.payload) as Map<String, dynamic>;

void main() {
  testWidgets('saves an expense and shows it on home', (tester) async {
    await _openAddExpense(tester);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Amount'),
      '25.50',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Note (optional)'),
      'School trip',
    );
    await tester.tap(find.text('Medical'));
    await _tapSave(tester);

    final p = _savedPayload();
    expect(p['amount_minor'], 2550);
    expect(p['currency'], 'USD');
    expect(p['category'], 'medical');
    expect(p['description'], 'School trip');
    expect(p['child_id'], 'c0');
    expect(p['payer_share_percent'], 60); // parent A's side of a 60/40 split
    expect(p.containsKey('receipt_sha256'), isFalse);
    expect(ledger.lastReceipt, isNull);

    // Back on home, the expense is listed.
    expect(find.byType(HomePage), findsOneWidget);
    expect(find.text('School trip'), findsOneWidget);
    expect(find.text(r'$25.50'), findsOneWidget);
    expect(find.text('Pending'), findsOneWidget);
  });

  testWidgets('a custom category is saved namespaced with its label', (
    tester,
  ) async {
    await _openAddExpense(tester);
    await tester.enterText(find.widgetWithText(TextFormField, 'Amount'), '12');
    await tester.ensureVisible(find.byKey(const Key('add-category')));
    await tester.tap(find.byKey(const Key('add-category')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('new-category-name')),
      'Swim Club',
    );
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ChoiceChip, 'Swim Club'), findsOneWidget);
    await _tapSave(tester);

    final p = _savedPayload();
    expect(p['category'], 'custom:swim-club');
    expect(p['category_label'], 'Swim Club');
    // Home shows the label, not the wire value.
    expect(find.text('Swim Club'), findsOneWidget);
  });

  testWidgets('a receipt photo is uploaded and its hash goes in the payload', (
    tester,
  ) async {
    await _openAddExpense(tester);
    await tester.enterText(find.widgetWithText(TextFormField, 'Amount'), '10');
    await tester.tap(find.text('Choose'));
    await tester.pumpAndSettle();
    expect(picker.requested, [ReceiptSource.gallery]);
    expect(find.byTooltip('Remove receipt'), findsOneWidget);

    await _tapSave(tester);

    expect(ledger.lastReceipt, isNotNull);
    expect(_savedPayload()['receipt_sha256'], receiptSha256(tinyPng));
    expect(ledger.events.single.receiptPath, 'fam-1/1.png');
  });

  testWidgets('the camera button asks for a camera photo', (tester) async {
    await _openAddExpense(tester);
    await tester.tap(find.text('Take photo'));
    await tester.pumpAndSettle();
    expect(picker.requested, [ReceiptSource.camera]);
  });

  testWidgets('removing the photo means nothing is uploaded', (tester) async {
    await _openAddExpense(tester);
    await tester.enterText(find.widgetWithText(TextFormField, 'Amount'), '10');
    await tester.tap(find.text('Choose'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Remove receipt'));
    await tester.pumpAndSettle();
    await _tapSave(tester);

    expect(ledger.lastReceipt, isNull);
    expect(ledger.events.single.receiptPath, isNull);
  });

  testWidgets('cancelling the picker leaves the form unchanged', (
    tester,
  ) async {
    await _openAddExpense(tester);
    picker.result = null;
    await tester.tap(find.text('Choose'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Remove receipt'), findsNothing);
    expect(find.text('Choose'), findsOneWidget);
  });

  testWidgets('empty or invalid amounts are rejected before saving', (
    tester,
  ) async {
    await _openAddExpense(tester);
    await _tapSave(tester);
    expect(find.text('Required'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Amount'),
      '1.234',
    );
    await _tapSave(tester);
    expect(find.text('Enter an amount like 25.50'), findsOneWidget);
    expect(ledger.events, isEmpty);
  });

  testWidgets('a failed save keeps the form and shows an error', (
    tester,
  ) async {
    await _openAddExpense(tester);
    ledger.failAdd = true;
    await tester.enterText(find.widgetWithText(TextFormField, 'Amount'), '10');
    await _tapSave(tester);

    expect(
      find.text('Could not save the expense. Please try again.'),
      findsOneWidget,
    );
    expect(find.text('Add expense'), findsWidgets);
    expect(ledger.events, isEmpty);
  });

  testWidgets('with several children you pick which child it is for', (
    tester,
  ) async {
    await _openAddExpense(tester, children: ['Ava', 'Ben']);
    await tester.enterText(find.widgetWithText(TextFormField, 'Amount'), '10');
    await tester.tap(find.byKey(const Key('child')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ben').last);
    await tester.pumpAndSettle();
    await _tapSave(tester);
    expect(_savedPayload()['child_id'], 'c1');
  });

  testWidgets('the split can be changed for a single expense', (tester) async {
    await _openAddExpense(tester);
    await tester.enterText(find.widgetWithText(TextFormField, 'Amount'), '10');
    await tester.ensureVisible(find.text('70/30'));
    await tester.tap(find.text('70/30'));
    await tester.pumpAndSettle();
    await _tapSave(tester);
    expect(_savedPayload()['payer_share_percent'], 70);
  });
}
