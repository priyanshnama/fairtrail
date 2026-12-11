import 'package:fairtrail/domain/models/family_plan.dart';
import 'package:fairtrail/features/billing/application/plan_providers.dart';
import 'package:fairtrail/domain/events/event_type.dart';
import 'package:fairtrail/domain/events/expense_payload.dart';
import 'package:fairtrail/features/auth/application/auth_providers.dart';
import 'package:fairtrail/features/billing/application/billing_controller.dart';
import 'package:fairtrail/features/billing/presentation/paywall_page.dart';
import 'package:fairtrail/features/expenses/application/expense_providers.dart';
import 'package:fairtrail/features/family/application/family_providers.dart';
import 'package:fairtrail/features/search/presentation/search_page.dart';
import 'package:fairtrail/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fake_billing_store.dart';
import '../../support/fakes.dart';

String _payload(
  int amount, {
  String child = 'c0',
  String category = 'school',
  String? note,
}) => buildExpensePayload(
  amountMinor: amount,
  currency: 'USD',
  date: DateTime(2026, 12, 1),
  childId: child,
  category: category,
  payerSharePercent: 50,
  description: note,
);

Future<FakeLedgerRepository> _open(
  WidgetTester tester, {
  bool seed = true,
  bool allowed = true,
}) async {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final fam = FakeFamilyRepository();
  await fam.createFamily(splitA: 50, childNames: ['Ava', 'Ben']);
  final ledger = FakeLedgerRepository();
  if (seed) {
    // 1: school trip, later corrected from $20.00 to $25.00 (child Ava)
    await ledger.addExpense(
      familyId: 'fam-1',
      actorId: 'user-1',
      payload: _payload(2000, note: 'School trip'),
    );
    await ledger.appendEvent(
      familyId: 'fam-1',
      actorId: 'user-1',
      type: EventType.expenseCorrected,
      refEventId: 'event-1',
      payload: _payload(2500, note: 'School trip'),
    );
    // 3: doctor, Ben, logged by the other parent
    await ledger.addExpense(
      familyId: 'fam-1',
      actorId: 'other',
      payload: _payload(4000, child: 'c1', category: 'medical', note: 'Doctor'),
    );
  }

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(
          FakeAuthRepository(userId: 'user-1'),
        ),
        familyRepositoryProvider.overrideWithValue(fam),
        ledgerRepositoryProvider.overrideWithValue(ledger),
        receiptPickerProvider.overrideWithValue(FakeReceiptPicker()),
        billingStoreProvider.overrideWithValue(FakeBillingStore()),
        familyPlanRepositoryProvider.overrideWithValue(
          FakeFamilyPlanRepository(plan: allowed ? proPlan : FamilyPlan.free),
        ),
      ],
      child: const FairtrailApp(),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Search history'));
  await tester.pumpAndSettle();
  return ledger;
}

void main() {
  testWidgets('home search icon opens the page listing everything', (
    tester,
  ) async {
    await _open(tester);
    expect(find.byType(SearchPage), findsOneWidget);
    expect(find.text('2 expenses'), findsOneWidget);
    expect(find.text('School trip'), findsOneWidget);
    expect(find.text('Doctor'), findsOneWidget);
  });

  testWidgets('text narrows results', (tester) async {
    await _open(tester);
    await tester.enterText(find.byType(TextField), 'doctor');
    await tester.pumpAndSettle();
    expect(find.text('1 expense'), findsOneWidget);
    expect(find.text('School trip'), findsNothing);
  });

  testWidgets('an old amount finds the expense and flags the correction', (
    tester,
  ) async {
    await _open(tester);
    await tester.enterText(find.byType(TextField), '20.00');
    await tester.pumpAndSettle();
    expect(find.text('School trip'), findsOneWidget);
    expect(find.textContaining('Matched an earlier value'), findsOneWidget);
    expect(find.textContaining(r'($20.00)'), findsOneWidget);
    expect(find.textContaining('Corrected'), findsOneWidget);
  });

  testWidgets('category, paid-by and status chips combine to an empty state', (
    tester,
  ) async {
    await _open(tester);
    await tester.tap(find.widgetWithText(FilterChip, 'Medical'));
    await tester.pumpAndSettle();
    expect(find.text('1 expense'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilterChip, 'Me'));
    await tester.pumpAndSettle();
    expect(find.text('No expenses match.'), findsOneWidget);

    await tester.tap(find.text('Clear filters'));
    await tester.pumpAndSettle();
    expect(find.text('2 expenses'), findsOneWidget);
  });

  testWidgets('child and other-parent chips filter', (tester) async {
    await _open(tester);
    await tester.tap(find.widgetWithText(FilterChip, 'Ben'));
    await tester.pumpAndSettle();
    expect(find.text('Doctor'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilterChip, 'Ben'));
    await tester.tap(find.widgetWithText(FilterChip, 'Other parent'));
    await tester.pumpAndSettle();
    expect(find.text('1 expense'), findsOneWidget);
    expect(find.text('Doctor'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilterChip, 'Pending'));
    await tester.pumpAndSettle();
    expect(find.text('Doctor'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilterChip, 'Approved'));
    await tester.tap(find.widgetWithText(FilterChip, 'Pending'));
    await tester.pumpAndSettle();
    expect(find.text('No expenses match.'), findsOneWidget);
  });

  testWidgets('a result opens the expense detail', (tester) async {
    await _open(tester);
    await tester.tap(find.text('Doctor'));
    await tester.pumpAndSettle();
    expect(find.byType(SearchPage), findsNothing);
    expect(find.text('Created'), findsOneWidget);
  });

  testWidgets('empty ledger shows an empty state', (tester) async {
    await _open(tester, seed: false);
    expect(find.text('No expenses yet. Nothing to search.'), findsOneWidget);
  });

  testWidgets('when gated off, search is locked and links to the paywall', (
    tester,
  ) async {
    await _open(tester, allowed: false);
    expect(find.textContaining('part of Pro'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.text('See Pro'));
    await tester.pumpAndSettle();
    expect(find.byType(PaywallPage), findsOneWidget);
  });
}
