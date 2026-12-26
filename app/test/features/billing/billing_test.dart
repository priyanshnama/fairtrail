import 'dart:async';

import 'package:fairtrail/features/auth/application/auth_providers.dart';
import 'package:fairtrail/core/design_system/tokens/app_theme.dart';
import 'package:fairtrail/domain/models/family_plan.dart';
import 'package:fairtrail/features/billing/application/billing_controller.dart';
import 'package:fairtrail/features/billing/application/plan_providers.dart';
import 'package:fairtrail/features/billing/data/billing_store.dart';
import 'package:fairtrail/features/billing/presentation/paywall_page.dart';
import 'package:fairtrail/features/export/application/export_access.dart';
import 'package:fairtrail/features/family/application/family_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fake_billing_store.dart';
import '../../support/fakes.dart';

void main() {
  // The plan provider listens for the app coming back to the foreground.
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<({ProviderContainer c, FakeFamilyPlanRepository plans})> make(
    FakeBillingStore store, {
    FamilyPlan plan = FamilyPlan.free,
  }) async {
    final fam = FakeFamilyRepository();
    await fam.createFamily(splitA: 50, childNames: ['Ava']);
    final plans = FakeFamilyPlanRepository(plan: plan);
    final c = ProviderContainer(
      overrides: [
        familyProvider.overrideWith((ref) async => fam.family),
        familyPlanRepositoryProvider.overrideWithValue(plans),
        billingStoreProvider.overrideWithValue(store),
      ],
    );
    addTearDown(c.dispose);
    await c.read(familyProvider.future);
    return (c: c, plans: plans);
  }

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  group('export access follows the server plan', () {
    test('free family cannot export', () async {
      final t = await make(FakeBillingStore());
      expect(await t.c.read(exportAccessProvider).canExport(), isFalse);
    });

    test('Pro and trial families can export', () async {
      final pro = await make(FakeBillingStore(), plan: proPlan);
      expect(await pro.c.read(exportAccessProvider).canExport(), isTrue);

      final t = await make(FakeBillingStore());
      final ctrl = t.c.read(billingControllerProvider.notifier);
      await ctrl.ready();
      await ctrl.startTrial();
      expect(await t.c.read(exportAccessProvider).canExport(), isTrue);
    });

    test('the trial can only be started once', () async {
      final t = await make(FakeBillingStore());
      final ctrl = t.c.read(billingControllerProvider.notifier);
      await ctrl.ready();
      await ctrl.startTrial();
      await ctrl.startTrial();
      expect(t.plans.trialStarts, 1);
      expect(t.c.read(billingControllerProvider).message, isNotNull);
    });
  });

  group('a purchase counts only once the server confirms it', () {
    test('verified purchase is acknowledged and unlocks Pro', () async {
      final store = FakeBillingStore();
      final t = await make(store);
      final ctrl = t.c.read(billingControllerProvider.notifier);
      await ctrl.ready();
      await ctrl.buy(BillingIds.proYearly);
      await settle();
      await settle();
      expect(t.plans.verified, ['p1']);
      expect(store.acknowledged, ['p1']);
      expect(t.c.read(billingControllerProvider).message, isNull);
      expect(await t.c.read(exportAccessProvider).canExport(), isTrue);
    });

    test(
      'a purchase the server refuses is not acknowledged and says so',
      () async {
        final store = FakeBillingStore();
        final t = await make(store);
        t.plans.verifyResult = false;
        final ctrl = t.c.read(billingControllerProvider.notifier);
        await ctrl.ready();
        await ctrl.buy(BillingIds.proMonthly);
        await settle();
        await settle();
        expect(store.acknowledged, isEmpty);
        expect(
          t.c.read(billingControllerProvider).message,
          contains('confirm'),
        );
        expect(await t.c.read(exportAccessProvider).canExport(), isFalse);
      },
    );

    test('restore re-sends owned subscriptions to the server', () async {
      final store = FakeBillingStore()
        ..owned.add(
          const StorePurchase(id: 'old', productId: BillingIds.proYearly),
        );
      final t = await make(store);
      final ctrl = t.c.read(billingControllerProvider.notifier);
      await ctrl.ready();
      await ctrl.restore();
      expect(t.plans.verified, ['old']);
      expect(
        t.c.read(billingControllerProvider).message,
        'Purchases restored.',
      );
    });

    test('restore with nothing owned says so', () async {
      final t = await make(FakeBillingStore());
      final ctrl = t.c.read(billingControllerProvider.notifier);
      await ctrl.ready();
      await ctrl.restore();
      expect(
        t.c.read(billingControllerProvider).message,
        contains('No earlier'),
      );
    });
  });

  group('store states', () {
    test('store unavailable is reported, not thrown', () async {
      final t = await make(FakeBillingStore()..available = false);
      await t.c.read(billingControllerProvider.notifier).ready();
      final s = t.c.read(billingControllerProvider);
      expect(s.available, isFalse);
      expect(s.message, isNotNull);
    });

    test('load failure is handled', () async {
      final t = await make(FakeBillingStore()..failLoad = true);
      await t.c.read(billingControllerProvider.notifier).ready();
      expect(t.c.read(billingControllerProvider).available, isFalse);
    });

    test('pending shows a waiting message', () async {
      final store = FakeBillingStore()
        ..nextBuy = (_) => const StorePending(BillingIds.proMonthly);
      final t = await make(store);
      final ctrl = t.c.read(billingControllerProvider.notifier);
      await ctrl.ready();
      await ctrl.buy(BillingIds.proMonthly);
      await settle();
      expect(t.c.read(billingControllerProvider).status, BillingStatus.pending);
    });

    test('cancel is silent', () async {
      final store = FakeBillingStore()..nextBuy = (_) => const StoreCancelled();
      final t = await make(store);
      final ctrl = t.c.read(billingControllerProvider.notifier);
      await ctrl.ready();
      await ctrl.buy(BillingIds.proMonthly);
      await settle();
      final s = t.c.read(billingControllerProvider);
      expect(s.status, BillingStatus.ready);
      expect(s.message, isNull);
    });

    test('store error shows a message', () async {
      final store = FakeBillingStore()
        ..nextBuy = (_) => const StoreFailed('Payment declined.');
      final t = await make(store);
      final ctrl = t.c.read(billingControllerProvider.notifier);
      await ctrl.ready();
      await ctrl.buy(BillingIds.proMonthly);
      await settle();
      expect(t.c.read(billingControllerProvider).message, 'Payment declined.');
    });

    test('buy that throws returns to ready with a message', () async {
      final t = await make(FakeBillingStore()..failBuy = true);
      final ctrl = t.c.read(billingControllerProvider.notifier);
      await ctrl.ready();
      await ctrl.buy(BillingIds.proMonthly);
      final s = t.c.read(billingControllerProvider);
      expect(s.status, BillingStatus.ready);
      expect(s.message, isNotNull);
    });
  });

  group('PaywallPage', () {
    Future<FakeFamilyPlanRepository> pump(
      WidgetTester t, {
      FamilyPlan plan = FamilyPlan.free,
      bool dark = false,
      Object? planLookupFails,
      Completer<void>? gate,
    }) async {
      t.view.physicalSize = const Size(800, 2400);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final fam = FakeFamilyRepository();
      await fam.createFamily(splitA: 50, childNames: ['Ava']);
      final plans = FakeFamilyPlanRepository(plan: plan)
        ..failWith = planLookupFails
        ..gate = gate;
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(
              FakeAuthRepository(userId: 'user-1'),
            ),
            familyRepositoryProvider.overrideWithValue(fam),
            familyPlanRepositoryProvider.overrideWithValue(plans),
            billingStoreProvider.overrideWithValue(FakeBillingStore()),
          ],
          child: MaterialApp(
            theme: dark ? AppTheme.dark() : AppTheme.light(),
            home: const PaywallPage(),
          ),
        ),
      );
      if (gate == null) {
        await t.pumpAndSettle();
      } else {
        // A spinner never settles.
        await t.pump();
        await t.pump(const Duration(milliseconds: 100));
      }
      return plans;
    }

    final failed = find.text('Could not check your plan.');
    final trial = find.text('Start 7-day free trial');
    final buy = find.textContaining('Continue with Pro');

    testWidgets('shows both plans with store prices and the trial', (t) async {
      await pump(t);
      expect(find.text(r'$3.99 / month'), findsOneWidget);
      expect(find.text(r'$29.99 / year'), findsOneWidget);
      expect(find.text('Start 7-day free trial'), findsOneWidget);
      expect(find.textContaining('whole family'), findsOneWidget);
      expect(find.textContaining('court'), findsNothing);
      expect(find.textContaining('admissible'), findsNothing);
      expect(find.textContaining('One export'), findsNothing);
      expect(find.byKey(const Key('screenshot-note')), findsOneWidget);
      expect(
        find.textContaining('Anyone can edit a screenshot'),
        findsOneWidget,
      );
    });

    testWidgets('starting the trial unlocks and hides the trial button', (
      t,
    ) async {
      final plans = await pump(t);
      await t.tap(find.text('Start 7-day free trial'));
      await t.pumpAndSettle();
      expect(plans.trialStarts, 1);
      expect(find.text('Start 7-day free trial'), findsNothing);
      expect(find.textContaining('free trial is active'), findsOneWidget);
      // A written month: "2/1/2027" reads as two different dates.
      expect(
        find.textContaining(RegExp(r'until \d{1,2} [A-Z][a-z]+ \d{4}')),
        findsOneWidget,
      );
    });

    testWidgets(
      'the badge at the top is a small square, not a full-width bar',
      (t) async {
        await pump(t);
        expect(
          t.getSize(find.byKey(const Key('pro-badge'))),
          const Size(56, 56),
        );
      },
    );

    testWidgets('a family that used its trial is not offered another', (
      t,
    ) async {
      await pump(
        t,
        plan: const FamilyPlan(
          tier: PlanTier.free,
          receiptsUsed: 5,
          receiptsLimit: 5,
          resetsAt: null,
          children: 1,
          childrenLimit: 1,
          canStartTrial: false,
        ),
      );
      expect(find.text('Start 7-day free trial'), findsNothing);
      expect(find.text('Continue with Pro, yearly'), findsOneWidget);
    });

    testWidgets('Pro hides purchase options', (t) async {
      await pump(t, plan: proPlan);
      expect(find.textContaining('Pro is active'), findsOneWidget);
      expect(find.textContaining('Continue with Pro'), findsNothing);
      expect(find.text('Restore purchases'), findsOneWidget);
    });

    testWidgets('renders in dark mode', (t) async {
      await pump(t, dark: true);
      expect(find.text('Start 7-day free trial'), findsOneWidget);
    });

    testWidgets('a failed plan lookup offers Retry and nothing to buy; Retry '
        'that finds Pro says so', (t) async {
      final plans = await pump(
        t,
        plan: proPlan,
        planLookupFails: Exception('network'),
      );
      expect(failed, findsOneWidget);
      expect(trial, findsNothing);
      expect(buy, findsNothing);
      expect(find.textContaining('yearly'), findsNothing);
      // Restoring does not depend on the plan.
      expect(find.text('Restore purchases'), findsOneWidget);

      plans.failWith = null;
      await t.tap(find.text('Retry'));
      await t.pumpAndSettle();
      expect(failed, findsNothing);
      expect(find.textContaining('Pro is active'), findsOneWidget);
      expect(buy, findsNothing);
    });

    testWidgets('Retry that finds the free plan shows the offers', (t) async {
      final plans = await pump(t, planLookupFails: Exception('network'));
      expect(failed, findsOneWidget);

      plans.failWith = null;
      await t.tap(find.text('Retry'));
      await t.pumpAndSettle();
      expect(failed, findsNothing);
      expect(trial, findsOneWidget);
      expect(find.text('Continue with Pro, yearly'), findsOneWidget);
    });

    testWidgets('the first plan lookup in flight shows loading, not offers', (
      t,
    ) async {
      final gate = Completer<void>();
      await pump(t, plan: proPlan, gate: gate);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(trial, findsNothing);
      expect(buy, findsNothing);
      expect(failed, findsNothing);

      gate.complete();
      await t.pumpAndSettle();
      expect(find.textContaining('Pro is active'), findsOneWidget);
    });

    testWidgets('opening the paywall reads the plan again', (t) async {
      t.view.physicalSize = const Size(800, 2400);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final fam = FakeFamilyRepository();
      await fam.createFamily(splitA: 50, childNames: ['Ava']);
      final plans = FakeFamilyPlanRepository();
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(
              FakeAuthRepository(userId: 'user-1'),
            ),
            familyRepositoryProvider.overrideWithValue(fam),
            familyPlanRepositoryProvider.overrideWithValue(plans),
            billingStoreProvider.overrideWithValue(FakeBillingStore()),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: Consumer(
              builder: (context, ref, _) => Scaffold(
                body: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const PaywallPage(),
                    ),
                  ),
                  // Another page already read the plan: free at that time.
                  child: Text(
                    'open ${ref.watch(familyPlanProvider).value?.tier.name}',
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('open free'), findsOneWidget);
      expect(plans.fetchCount, 1);

      plans.plan = proPlan; // the other parent bought Pro since
      await t.tap(find.text('open free'));
      await t.pumpAndSettle();
      expect(plans.fetchCount, 2);
      expect(find.textContaining('Pro is active'), findsOneWidget);
      expect(buy, findsNothing);
    });
  });
}
