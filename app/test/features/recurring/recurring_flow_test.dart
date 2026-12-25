import 'dart:convert';

import 'package:fairtrail/core/design_system/atoms/pill_button.dart';
import 'package:fairtrail/core/routing/app_router.dart';
import 'package:fairtrail/domain/models/family_plan.dart';
import 'package:fairtrail/domain/models/recurring_template.dart';
import 'package:fairtrail/features/billing/application/billing_controller.dart';
import 'package:fairtrail/features/billing/application/plan_providers.dart';
import 'package:fairtrail/features/billing/presentation/paywall_page.dart';
import 'package:fairtrail/features/auth/application/auth_providers.dart';
import 'package:fairtrail/features/expenses/application/expense_providers.dart';
import 'package:fairtrail/features/family/application/family_providers.dart';
import 'package:fairtrail/features/recurring/application/recurring_providers.dart';
import 'package:fairtrail/features/recurring/data/reminder_scheduler.dart';
import 'package:fairtrail/features/recurring/presentation/new_recurring_page.dart';
import 'package:fairtrail/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fake_recurring.dart';
import '../../support/fake_billing_store.dart';
import '../../support/fakes.dart';

late FakeLedgerRepository ledger;
late FakeRecurringRepository recurring;
late FakeReminderScheduler scheduler;
late FakeFamilyPlanRepository plans;

/// Today is fixed at 2026-12-10 (a Thursday).
Future<void> _pump(
  WidgetTester tester, {
  FamilyPlan plan = FamilyPlan.free,
  Object? planLookupFails,
}) async {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final fam = FakeFamilyRepository();
  await fam.createFamily(splitA: 60, childNames: ['Ava']);
  ledger = FakeLedgerRepository();
  scheduler = FakeReminderScheduler();
  plans = FakeFamilyPlanRepository(plan: plan)..failWith = planLookupFails;
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(
          FakeAuthRepository(userId: 'user-1'),
        ),
        familyRepositoryProvider.overrideWithValue(fam),
        ledgerRepositoryProvider.overrideWithValue(ledger),
        receiptPickerProvider.overrideWithValue(FakeReceiptPicker()),
        recurringRepositoryProvider.overrideWithValue(recurring),
        billingStoreProvider.overrideWithValue(FakeBillingStore()),
        familyPlanRepositoryProvider.overrideWithValue(plans),
        reminderSchedulerProvider.overrideWithValue(scheduler),
        todayProvider.overrideWithValue(DateTime.utc(2026, 12, 10)),
      ],
      child: const FairtrailApp(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => recurring = FakeRecurringRepository());

  testWidgets('home lists overdue and upcoming occurrences', (tester) async {
    recurring
      ..seed(
        id: 'late',
        day: 5,
        description: 'Piano',
        start: DateTime.utc(2026, 12, 1),
      )
      ..seed(
        id: 'soon',
        day: 20,
        description: 'Swim',
        start: DateTime.utc(2026, 12, 1),
      );
    await _pump(tester);
    expect(find.textContaining('Overdue since 2026-12-05'), findsOneWidget);
    expect(find.textContaining('Due 2026-12-20'), findsOneWidget);
    expect(find.text('Log this now'), findsNWidgets(2));
  });

  testWidgets('another parent\'s template is not offered, ended ones neither', (
    tester,
  ) async {
    recurring
      ..seed(id: 'theirs', day: 10, payerId: 'user-2', description: 'Theirs')
      ..seed(id: 'gone', day: 10, description: 'Gone')
      ..seed(
        id: 'gone',
        templateId: 'gone',
        ended: true,
        day: 10,
        description: 'Gone',
      );
    await _pump(tester);
    expect(find.text('Log this now'), findsNothing);
    expect(find.text('Nothing due in the next two weeks.'), findsOneWidget);
  });

  testWidgets('shows no recurring section when there are no templates', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.text('Set up a recurring expense'), findsNothing);
  });

  testWidgets('Log this now pre-fills; saving tags the expense and clears it', (
    tester,
  ) async {
    recurring.seed(
      id: 't1',
      day: 5,
      description: 'Piano',
      amountMinor: 4250,
      start: DateTime.utc(2026, 12, 1),
    );
    await _pump(tester);
    await tester.tap(find.text('Log this now'));
    await tester.pumpAndSettle();

    expect(find.text('Log recurring expense'), findsOneWidget);
    expect(find.byKey(const Key('amount')), findsOneWidget);
    expect(
      tester
          .widget<TextFormField>(find.byKey(const Key('amount')))
          .controller!
          .text,
      '42.50',
    );
    expect(find.text('Piano'), findsOneWidget);
    // Nothing is in the ledger until the user confirms.
    expect(ledger.events, isEmpty);

    final save = find.widgetWithText(PillButton, 'Save expense');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();

    final p = jsonDecode(ledger.events.single.payload) as Map<String, dynamic>;
    expect(p['amount_minor'], 4250);
    expect(p['recurring_template_id'], 't1');
    expect(p['recurring_due_date'], '2026-12-05');
    expect(p['payer_share_percent'], 60);
    expect(p['date'], '2026-12-05');
    // The occurrence is logged, so it is no longer offered.
    expect(find.textContaining('Overdue since 2026-12-05'), findsNothing);
    expect(find.text('Log this now'), findsNothing);
  });

  testWidgets('a free family tapping New recurring reaches the paywall', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.text('Recurring'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New recurring'));
    await tester.pumpAndSettle();
    expect(find.byType(PaywallPage), findsOneWidget);
    expect(recurring.entries, isEmpty);
  });

  testWidgets('New recurring when the plan lookup failed offers Retry, not '
      'the paywall; Retry that finds Pro opens the form', (tester) async {
    await _pump(tester, planLookupFails: Exception('network'));
    await tester.tap(find.text('Recurring'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New recurring'));
    await tester.pumpAndSettle();
    expect(find.text('Could not check your plan.'), findsOneWidget);
    expect(find.byType(PaywallPage), findsNothing);
    expect(find.byType(NewRecurringPage), findsNothing);

    plans
      ..failWith = null
      ..plan = proPlan;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.byType(NewRecurringPage), findsOneWidget);
    expect(find.byType(PaywallPage), findsNothing);
  });

  testWidgets('Retry that finds the free plan reaches the paywall', (
    tester,
  ) async {
    await _pump(tester, planLookupFails: Exception('network'));
    await tester.tap(find.text('Recurring'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New recurring'));
    await tester.pumpAndSettle();
    expect(find.byType(PaywallPage), findsNothing);

    plans.failWith = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.byType(PaywallPage), findsOneWidget);
  });

  testWidgets('Retry that fails again offers Retry again', (tester) async {
    await _pump(tester, planLookupFails: Exception('network'));
    await tester.tap(find.text('Recurring'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New recurring'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Could not check your plan.'), findsOneWidget);
    expect(find.byType(PaywallPage), findsNothing);
  });

  testWidgets('creating a template stores one entry and asks permission', (
    tester,
  ) async {
    await _pump(tester, plan: proPlan);
    await tester.tap(find.text('Recurring'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New recurring'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Amount'), '30');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Note (optional)'),
      'Tutoring',
    );
    await tester.tap(find.text('Weekly'));
    await tester.pumpAndSettle();
    final save = find.widgetWithText(PillButton, 'Save');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();

    final e = recurring.entries.single;
    expect(e.id, e.templateId);
    expect(e.cadence, Cadence.weekly);
    expect(e.day, 1);
    expect(e.amountMinor, 3000);
    expect(e.description, 'Tutoring');
    expect(e.payerId, 'user-1');
    expect(e.payerSharePercent, 60);
    expect(e.startDate, DateTime.utc(2026, 12, 10));
    expect(scheduler.permissionRequests, 1);
    expect(ledger.events, isEmpty); // creating a template logs nothing
    expect(find.text('Tutoring · \$30.00'), findsOneWidget);
    expect(find.textContaining('Every Monday'), findsOneWidget);
  });

  testWidgets('ending a template appends a new entry and lists it as ended', (
    tester,
  ) async {
    recurring.seed(id: 't1', day: 20, description: 'Swim');
    await _pump(tester);
    await tester.tap(find.text('Manage'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Swim'), findsOneWidget);
    await tester.tap(find.text('End'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('End it'));
    await tester.pumpAndSettle();

    expect(recurring.entries, hasLength(2)); // appended, nothing replaced
    expect(recurring.entries.first.ended, isFalse);
    expect(recurring.entries.last.ended, isTrue);
    expect(recurring.entries.last.templateId, 't1');
    expect(find.text('Ended'), findsOneWidget);
    expect(find.text('End'), findsNothing);
  });

  testWidgets('keeping a template does nothing', (tester) async {
    recurring.seed(id: 't1', day: 20);
    await _pump(tester);
    await tester.tap(find.text('Manage'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('End'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep'));
    await tester.pumpAndSettle();
    expect(recurring.entries, hasLength(1));
  });

  testWidgets('reminders are scheduled for the payer\'s unlogged occurrences', (
    tester,
  ) async {
    recurring
      ..seed(id: 'mine', day: 15, description: 'Mine')
      ..seed(id: 'theirs', day: 15, payerId: 'user-2');
    await _pump(tester);
    expect(scheduler.scheduled, hasLength(8));
    expect(scheduler.scheduled.every((r) => r.templateId == 'mine'), isTrue);
    expect(scheduler.scheduled.first.date, DateTime.utc(2026, 12, 15));
    expect(scheduler.scheduled.first.title, 'Expense due: Mine');
    // No amount on the lock screen.
    expect(scheduler.scheduled.first.body.contains(r'$'), isFalse);
  });

  testWidgets('tapping a reminder opens the pre-filled form', (tester) async {
    recurring.seed(id: 't1', day: 20, description: 'Swim');
    await _pump(tester);
    scheduler.tapController.add(
      encodeReminderPayload('t1', DateTime.utc(2026, 12, 20)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Log recurring expense'), findsOneWidget);
    expect(find.text('Swim'), findsOneWidget);
  });

  testWidgets('a tapped reminder that matches nothing due is ignored', (
    tester,
  ) async {
    recurring.seed(id: 't1', day: 20, description: 'Swim');
    await _pump(tester);
    scheduler.tapController.add('t1|2026-12-19');
    scheduler.tapController.add('garbage');
    await tester.pumpAndSettle();
    expect(find.text('Log recurring expense'), findsNothing);
  });

  test('reminder payloads round-trip', () {
    final p = encodeReminderPayload('abc', DateTime.utc(2026, 1, 5));
    expect(p, 'abc|2026-01-05');
    final d = decodeReminderPayload(p)!;
    expect(d.templateId, 'abc');
    expect(d.date, DateTime.utc(2026, 1, 5));
    expect(decodeReminderPayload(null), isNull);
    expect(decodeReminderPayload('nodate|'), isNull);
    expect(decodeReminderPayload('|2026-01-01'), isNull);
  });

  test('route constants', () {
    expect(AppRoutes.recurring, '/recurring');
    expect(AppRoutes.newRecurring, '/recurring/new');
  });
}
