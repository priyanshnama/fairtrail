import 'package:fairtrail/core/design_system/atoms/pill_button.dart';

import 'dart:convert';

import 'package:fairtrail/domain/events/expense_payload.dart';
import 'package:fairtrail/domain/models/family_plan.dart';
import 'package:fairtrail/features/billing/application/billing_controller.dart';
import 'package:fairtrail/features/billing/application/plan_providers.dart';
import 'package:fairtrail/features/billing/presentation/paywall_page.dart';
import 'package:fairtrail/features/auth/application/auth_providers.dart';
import 'package:fairtrail/features/expenses/application/expense_providers.dart';
import 'package:fairtrail/features/expenses/data/receipt_image.dart';
import 'package:fairtrail/features/family/application/family_providers.dart';
import 'package:fairtrail/features/home/presentation/home_page.dart';
import 'package:fairtrail/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fake_billing_store.dart';
import '../../support/fakes.dart';

late FakeLedgerRepository ledger;
late FakeReceiptPicker picker;
late FakeFamilyPlanRepository plans;

Future<void> _openAddExpense(
  WidgetTester tester, {
  int splitA = 60,
  List<String> children = const ['Ava'],
  FamilyPlan plan = FamilyPlan.free,
  Object? planLookupFails,
}) async {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final fam = FakeFamilyRepository();
  await fam.createFamily(splitA: splitA, childNames: children);
  ledger = FakeLedgerRepository();
  picker = FakeReceiptPicker();
  plans = FakeFamilyPlanRepository(plan: plan)..failWith = planLookupFails;

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(
          FakeAuthRepository(userId: 'user-1'),
        ),
        familyRepositoryProvider.overrideWithValue(fam),
        ledgerRepositoryProvider.overrideWithValue(ledger),
        receiptPickerProvider.overrideWithValue(picker),
        billingStoreProvider.overrideWithValue(FakeBillingStore()),
        familyPlanRepositoryProvider.overrideWithValue(plans),
      ],
      child: const FairtrailApp(),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byIcon(Icons.add));
  await tester.pumpAndSettle();
}

final _save = find.widgetWithText(PillButton, 'Save expense');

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
    await tester.enterText(find.byKey(const Key('amount')), '25.50');
    await tester.enterText(find.byKey(const Key('note')), 'School trip');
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
    await _openAddExpense(tester, plan: proPlan);
    await tester.enterText(find.byKey(const Key('amount')), '12');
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
    await tester.enterText(find.byKey(const Key('amount')), '10');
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
    await tester.enterText(find.byKey(const Key('amount')), '10');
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

    await tester.enterText(find.byKey(const Key('amount')), '1.234');
    await _tapSave(tester);
    expect(find.text('Enter an amount like 25.50'), findsOneWidget);
    expect(ledger.events, isEmpty);
  });

  testWidgets('a failed save keeps the form and shows an error', (
    tester,
  ) async {
    await _openAddExpense(tester);
    ledger.failAdd = true;
    await tester.enterText(find.byKey(const Key('amount')), '10');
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
    await tester.enterText(find.byKey(const Key('amount')), '10');
    await tester.tap(find.byKey(const Key('child')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ben').last);
    await tester.pumpAndSettle();
    await _tapSave(tester);
    expect(_savedPayload()['child_id'], 'c1');
  });

  testWidgets('the split can be changed for a single expense', (tester) async {
    await _openAddExpense(tester);
    await tester.enterText(find.byKey(const Key('amount')), '10');
    await tester.ensureVisible(find.text('70/30'));
    await tester.tap(find.text('70/30'));
    await tester.pumpAndSettle();
    await _tapSave(tester);
    expect(_savedPayload()['payer_share_percent'], 70);
  });

  group('free plan limits', () {
    const atLimit = FamilyPlan(
      tier: PlanTier.free,
      receiptsUsed: 5,
      receiptsLimit: 5,
      resetsAt: null,
      children: 1,
      childrenLimit: 1,
      canStartTrial: true,
    );

    testWidgets('5 of 5 shows the panel and does not open the form', (
      tester,
    ) async {
      await _openAddExpense(tester, plan: atLimit);
      expect(find.byKey(const Key('plan-limit-panel')), findsOneWidget);
      expect(find.textContaining('5 of 5 used'), findsOneWidget);
      expect(find.byKey(const Key('amount')), findsNothing);
      expect(find.text('Start 7-day free trial'), findsOneWidget);
      expect(find.text('See Pro'), findsOneWidget);
      expect(ledger.events, isEmpty);
    });

    const fourUsed = FamilyPlan(
      tier: PlanTier.free,
      receiptsUsed: 4,
      receiptsLimit: 5,
      resetsAt: null,
      children: 1,
      childrenLimit: 1,
      canStartTrial: true,
    );
    final panel = find.byKey(const Key('plan-limit-panel'));

    testWidgets('a server limit error on save shows the panel', (tester) async {
      // Two phones saving at once: the plan looked fine just before the save,
      // and the database refused the event.
      await _openAddExpense(tester);
      await tester.enterText(find.byKey(const Key('amount')), '12');
      ledger
        ..failWith = 'plan_limit_receipts'
        ..onAppend = () => plans.plan = atLimit;
      await _tapSave(tester);
      expect(ledger.appendCalls, 1);
      expect(panel, findsOneWidget);
      expect(ledger.events, isEmpty);
    });

    testWidgets('a successful save marks the plan stale', (tester) async {
      await _openAddExpense(tester, plan: fourUsed);
      await tester.enterText(find.byKey(const Key('amount')), '12');
      await tester.tap(find.text('Choose'));
      await tester.pumpAndSettle();
      // The server counts this receipt as the fifth.
      ledger.onAppend = () => plans.plan = atLimit;
      await _tapSave(tester);
      expect(ledger.events, hasLength(1));
      expect(find.byType(HomePage), findsOneWidget);

      // Whoever reads the plan next gets the new count, not the old one.
      final container = ProviderScope.containerOf(
        tester.element(find.byType(HomePage)),
      );
      container.read(familyPlanProvider);
      await tester.pumpAndSettle();
      expect(container.read(familyPlanProvider).value?.receiptsUsed, 5);
    });

    testWidgets('after the fifth receipt is saved, Add shows the panel', (
      tester,
    ) async {
      await _openAddExpense(tester, plan: fourUsed);
      await tester.enterText(find.byKey(const Key('amount')), '12');
      await tester.tap(find.text('Choose'));
      await tester.pumpAndSettle();
      ledger.onAppend = () => plans.plan = atLimit;
      await _tapSave(tester);
      expect(ledger.events, hasLength(1));

      await tester.tap(find.byIcon(Icons.add));
      await tester.pumpAndSettle();
      expect(panel, findsOneWidget);
      expect(find.byKey(const Key('amount')), findsNothing);
    });

    testWidgets('at the limit by the time of the save: nothing is uploaded '
        'and nothing is added', (tester) async {
      await _openAddExpense(tester, plan: fourUsed);
      await tester.enterText(find.byKey(const Key('amount')), '12');
      await tester.tap(find.text('Choose'));
      await tester.pumpAndSettle();
      // The other parent used the last free receipt while this form was open.
      plans.plan = atLimit;
      await _tapSave(tester);

      expect(panel, findsOneWidget);
      expect(ledger.appendCalls, 0);
      expect(ledger.lastReceipt, isNull);
      expect(ledger.events, isEmpty);
    });

    testWidgets('a plan lookup that fails at save time does not block the '
        'save', (tester) async {
      await _openAddExpense(tester, plan: fourUsed);
      await tester.enterText(find.byKey(const Key('amount')), '12');
      plans.failWith = Exception('network');
      await _tapSave(tester);

      expect(ledger.events, hasLength(1));
      expect(find.byType(HomePage), findsOneWidget);
    });

    testWidgets('a correction is not checked against the receipt limit', (
      tester,
    ) async {
      await _openAddExpense(tester, plan: fourUsed);
      await tester.enterText(find.byKey(const Key('amount')), '12');
      await tester.enterText(find.byKey(const Key('note')), 'Shoes');
      ledger.onAppend = () => plans.plan = atLimit;
      await _tapSave(tester);
      ledger.onAppend = null;

      await tester.tap(find.text('Shoes'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Correct'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('amount')), '15');
      final save = find.widgetWithText(PillButton, 'Save correction');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(ledger.events, hasLength(2));
    });

    testWidgets('reopening Add after the plan changed on the server shows '
        'the new state', (tester) async {
      await _openAddExpense(tester, plan: fourUsed);
      expect(find.byKey(const Key('amount')), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      plans.plan = atLimit;
      await tester.tap(find.byIcon(Icons.add));
      await tester.pumpAndSettle();
      expect(panel, findsOneWidget);
      expect(find.byKey(const Key('amount')), findsNothing);
    });

    testWidgets('4 of 5 still opens the form', (tester) async {
      await _openAddExpense(
        tester,
        plan: const FamilyPlan(
          tier: PlanTier.free,
          receiptsUsed: 4,
          receiptsLimit: 5,
          resetsAt: null,
          children: 1,
          childrenLimit: 1,
          canStartTrial: true,
        ),
      );
      expect(find.byKey(const Key('amount')), findsOneWidget);
      expect(find.byKey(const Key('plan-limit-panel')), findsNothing);
      // Nothing had read the plan before: opening looks it up once, not twice.
      expect(plans.fetchCount, 1);
    });

    testWidgets('starting the trial from the panel opens the form', (
      tester,
    ) async {
      await _openAddExpense(tester, plan: atLimit);
      await tester.tap(find.text('Start 7-day free trial'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('amount')), findsOneWidget);
    });

    testWidgets('See Pro opens the paywall', (tester) async {
      await _openAddExpense(tester, plan: atLimit);
      await tester.tap(find.text('See Pro'));
      await tester.pumpAndSettle();
      expect(find.byType(PaywallPage), findsOneWidget);
    });

    testWidgets('a custom category on a free plan goes to the paywall', (
      tester,
    ) async {
      await _openAddExpense(tester);
      await tester.ensureVisible(find.byKey(const Key('add-category')));
      await tester.tap(find.byKey(const Key('add-category')));
      await tester.pumpAndSettle();
      expect(find.byType(PaywallPage), findsOneWidget);
    });

    testWidgets('a custom category when the plan lookup failed offers Retry, '
        'not the paywall', (tester) async {
      await _openAddExpense(tester, planLookupFails: Exception('network'));
      // The plan is unknown, so the form is offered; the server decides.
      expect(find.byKey(const Key('amount')), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('add-category')));
      await tester.tap(find.byKey(const Key('add-category')));
      await tester.pumpAndSettle();
      expect(find.text('Could not check your plan.'), findsOneWidget);
      expect(find.byType(PaywallPage), findsNothing);
      expect(find.byKey(const Key('new-category-name')), findsNothing);

      // The connection is back and the family is on Pro.
      plans
        ..failWith = null
        ..plan = proPlan;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('new-category-name')), findsOneWidget);
      expect(find.byType(PaywallPage), findsNothing);
    });
  });
}
