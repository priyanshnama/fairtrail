import 'package:fairtrail/core/design_system/atoms/pill_button.dart';
import 'package:fairtrail/core/design_system/organisms/expense_actions.dart';
import 'package:fairtrail/domain/events/event_type.dart';
import 'package:fairtrail/domain/events/expense_payload.dart';
import 'package:fairtrail/features/auth/application/auth_providers.dart';
import 'package:fairtrail/features/expenses/application/expense_providers.dart';
import 'package:fairtrail/features/family/application/family_providers.dart';
import 'package:fairtrail/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fakes.dart';

late FakeLedgerRepository ledger;

/// Signed in as user-1; the expense was paid for by [payer].
Future<void> _open(
  WidgetTester tester, {
  required String payer,
  Size size = const Size(800, 2400),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final fam = FakeFamilyRepository();
  await fam.createFamily(splitA: 60, childNames: ['Ava']);
  ledger = FakeLedgerRepository();
  await ledger.addExpense(
    familyId: 'fam-1',
    actorId: payer,
    payload: buildExpensePayload(
      amountMinor: 2550,
      currency: 'USD',
      date: DateTime(2026, 12, 1),
      childId: 'c0',
      category: 'school',
      payerSharePercent: 60,
      description: 'School trip',
    ),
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
  testWidgets('the payer sees no response actions', (tester) async {
    await _open(tester, payer: 'user-1');
    expect(find.text('Approve'), findsNothing);
    expect(find.text('Dispute'), findsNothing);
    expect(find.text('Mark paid'), findsNothing);
  });

  testWidgets('approve appends a linked approved event', (tester) async {
    await _open(tester, payer: 'other');
    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();

    final e = ledger.events.last;
    expect(e.type, EventType.approved);
    expect(e.refEventId, 'event-1');
    expect(e.actorId, 'user-1');
    expect(find.text('Approved'), findsWidgets);
    expect(find.widgetWithText(PillButton, 'Approve'), findsNothing);
  });

  testWidgets('dispute needs a reason and records it', (tester) async {
    await _open(tester, payer: 'other');
    await tester.tap(find.text('Dispute'));
    await tester.pumpAndSettle();

    final send = find.widgetWithText(FilledButton, 'Send dispute');
    expect(tester.widget<FilledButton>(send).onPressed, isNull);
    await tester.enterText(find.byType(TextField), 'Wrong amount');
    await tester.pump();
    await tester.tap(send);
    await tester.pumpAndSettle();

    final e = ledger.events.last;
    expect(e.type, EventType.disputed);
    expect(e.payloadMap['reason'], 'Wrong amount');
    expect(find.text('Disputed'), findsWidgets);
    expect(find.text('Wrong amount'), findsWidgets);
  });

  testWidgets('mark paid asks first, then settles the expense', (tester) async {
    await _open(tester, payer: 'other');
    await tester.tap(find.widgetWithText(PillButton, 'Mark paid'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(ledger.events.length, 1);

    await tester.tap(find.widgetWithText(PillButton, 'Mark paid'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Mark paid'),
      ),
    );
    await tester.pumpAndSettle();

    expect(ledger.events.last.type, EventType.markedPaid);
    expect(find.text('Paid'), findsWidgets);
    expect(find.text('Approve'), findsNothing);
    expect(find.text('Marked paid'), findsOneWidget); // trail entry
    expect(find.widgetWithText(PillButton, 'Mark paid'), findsNothing);
  });

  testWidgets('after disputing, the reason just given is in view on a small '
      'screen', (tester) async {
    // Seen on a real phone: the tip and buttons take the bottom of the screen,
    // so the entry just added sat below the fold with nothing to show it.
    await _open(tester, payer: 'other');
    // Open on a roomy screen, then shrink to a small phone for the action.
    tester.view.physicalSize = const Size(400, 700);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dispute'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Wrong amount');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Send dispute'));
    await tester.pumpAndSettle();

    final reason = find.text('Wrong amount');
    expect(reason, findsOneWidget);
    final actionsTop = tester.getTopLeft(find.byType(ExpenseActions)).dy;
    expect(tester.getBottomLeft(reason).dy, lessThanOrEqualTo(actionsTop));
    expect(tester.getTopLeft(reason).dy, greaterThan(0));
  });
}
