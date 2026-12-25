import 'dart:async';

import 'package:fairtrail/domain/models/family_plan.dart';
import 'package:fairtrail/features/billing/application/plan_providers.dart';
import 'package:fairtrail/features/export/application/export_access.dart';
import 'package:fairtrail/features/family/application/family_providers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fakes.dart';

void main() {
  // The plan provider listens for the app coming back to the foreground.
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  Future<({ProviderContainer c, FakeFamilyPlanRepository plans})> make({
    FamilyPlan plan = FamilyPlan.free,
    Object? failWith,
  }) async {
    final fam = FakeFamilyRepository();
    await fam.createFamily(splitA: 50, childNames: ['Ava']);
    final plans = FakeFamilyPlanRepository(plan: plan)..failWith = failWith;
    final c = ProviderContainer(
      overrides: [
        familyProvider.overrideWith((ref) async => fam.family),
        familyPlanRepositoryProvider.overrideWithValue(plans),
      ],
    );
    addTearDown(c.dispose);
    // Keep the plan alive and rebuilding, as a page watching it would.
    c.listen(familyPlanProvider, (_, _) {});
    return (c: c, plans: plans);
  }

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  /// Leaves the app and comes back, as after a system dialog or a switch to
  /// another app.
  void resume() {
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  }

  group('refresh on return to the foreground', () {
    test('a resume fetches the plan again and shows the new answer', () async {
      final t = await make();
      expect((await t.c.read(familyPlanProvider.future)).isPaid, isFalse);
      expect(t.plans.fetchCount, 1);

      t.plans.plan = proPlan; // the other parent bought Pro meanwhile
      resume();
      await settle();
      await settle();

      expect(t.plans.fetchCount, 2);
      expect(t.c.read(planAccessProvider), PlanAccess.paid);
      expect(t.c.read(hasPaidPlanProvider), isTrue);
    });

    test('each rebuild replaces its listener, and the last one goes away '
        'with the provider', () async {
      // Flutter reports every listener it creates and disposes.
      final alive = <Object>{};
      void track(ObjectEvent e) {
        if (e.object is! AppLifecycleListener) return;
        if (e is ObjectCreated) alive.add(e.object);
        if (e is ObjectDisposed) alive.remove(e.object);
      }

      FlutterMemoryAllocations.instance.addListener(track);
      addTearDown(
        () => FlutterMemoryAllocations.instance.removeListener(track),
      );

      final t = await make();
      await t.c.read(familyPlanProvider.future);
      t.c.invalidate(familyPlanProvider);
      await t.c.read(familyPlanProvider.future);
      t.c.invalidate(familyPlanProvider);
      await t.c.read(familyPlanProvider.future);
      expect(t.plans.fetchCount, 3);
      expect(alive, hasLength(1));

      resume();
      await settle();
      await settle();
      expect(t.plans.fetchCount, 4);
      expect(alive, hasLength(1));

      t.c.dispose();
      expect(alive, isEmpty);
      resume(); // must neither fetch nor throw
      await settle();
      expect(t.plans.fetchCount, 4);
    });
  });

  group('three states', () {
    test('paid and free are reported once the server has answered', () async {
      final free = await make();
      await free.c.read(familyPlanProvider.future);
      expect(free.c.read(planAccessProvider), PlanAccess.free);
      expect(free.c.read(planLookupFailedProvider), isFalse);
      expect(free.c.read(hasPaidPlanProvider), isFalse);

      final pro = await make(plan: proPlan);
      await pro.c.read(familyPlanProvider.future);
      expect(pro.c.read(planAccessProvider), PlanAccess.paid);
      expect(pro.c.read(planLookupFailedProvider), isFalse);
      expect(pro.c.read(hasPaidPlanProvider), isTrue);
    });

    test(
      'the first load in flight is unknown, not free and not failed',
      () async {
        final t = await make(plan: proPlan);
        t.plans.gate = Completer<void>();
        await settle();
        expect(t.c.read(planAccessProvider), PlanAccess.unknown);
        expect(t.c.read(planLookupFailedProvider), isFalse);
        expect(t.c.read(hasPaidPlanProvider), isFalse);

        t.plans.gate!.complete();
        await t.c.read(familyPlanProvider.future);
        expect(t.c.read(planAccessProvider), PlanAccess.paid);
      },
    );

    test('a failed lookup is unknown and failed, never free', () async {
      final t = await make(plan: proPlan, failWith: Exception('network'));
      await expectLater(t.c.read(familyPlanProvider.future), throwsException);
      expect(t.c.read(planAccessProvider), PlanAccess.unknown);
      expect(t.c.read(planLookupFailedProvider), isTrue);
      expect(t.c.read(hasPaidPlanProvider), isFalse);
      // Shown at once: no silent retries holding the answer back.
      expect(t.plans.fetchCount, 1);

      // Retry while it is running is "checking", not "failed".
      t.plans
        ..failWith = null
        ..gate = Completer<void>();
      t.c.invalidate(familyPlanProvider);
      await settle();
      expect(t.c.read(planAccessProvider), PlanAccess.unknown);
      expect(t.c.read(planLookupFailedProvider), isFalse);

      t.plans.gate!.complete();
      await t.c.read(familyPlanProvider.future);
      expect(t.c.read(planAccessProvider), PlanAccess.paid);
      expect(t.c.read(planLookupFailedProvider), isFalse);
    });
  });

  group('the last known plan is kept', () {
    test('while a refresh is in flight', () async {
      final t = await make(plan: proPlan);
      await t.c.read(familyPlanProvider.future);

      t.plans
        ..plan = FamilyPlan.free
        ..gate = Completer<void>();
      t.c.invalidate(familyPlanProvider);
      await settle();
      expect(t.plans.fetchCount, 2); // the refresh is running
      expect(t.c.read(planAccessProvider), PlanAccess.paid);
      expect(t.c.read(hasPaidPlanProvider), isTrue);
      expect(t.c.read(familyPlanProvider).value?.tier, PlanTier.pro);

      t.plans.gate!.complete();
      await t.c.read(familyPlanProvider.future);
      expect(t.c.read(planAccessProvider), PlanAccess.free);
    });

    test('when a refresh fails', () async {
      final t = await make(plan: proPlan);
      await t.c.read(familyPlanProvider.future);

      t.plans.failWith = Exception('network');
      t.c.invalidate(familyPlanProvider);
      await expectLater(t.c.read(familyPlanProvider.future), throwsException);
      expect(t.c.read(planAccessProvider), PlanAccess.paid);
      expect(t.c.read(planLookupFailedProvider), isFalse);
    });
  });

  group('export access', () {
    test('a failed plan lookup is an error, not "no access"', () async {
      final t = await make(plan: proPlan, failWith: Exception('network'));
      await expectLater(
        t.c.read(exportAccessProvider).canExport(),
        throwsException,
      );
      // At once: the export button must not spin through silent retries.
      expect(t.plans.fetchCount, 1);
    });
  });
}
