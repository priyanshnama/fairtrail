import 'package:fairtrail/core/routing/app_router.dart';
import 'package:fairtrail/domain/models/family_plan.dart';
import 'package:fairtrail/features/account/application/account_providers.dart';
import 'package:fairtrail/features/account/presentation/delete_account_page.dart';
import 'package:fairtrail/features/auth/application/auth_providers.dart';
import 'package:fairtrail/features/billing/application/plan_providers.dart';
import 'package:fairtrail/features/family/application/family_providers.dart';
import 'package:fairtrail/features/profile/presentation/profile_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fake_account.dart';
import '../../support/fakes.dart';

/// The plan lookup fails, as on a bad connection.
class _FailingPlanRepository extends FakeFamilyPlanRepository {
  @override
  Future<FamilyPlan> fetch(String familyId) async => throw Exception('network');
}

Future<FakeFamilyRepository> _pump(
  WidgetTester tester,
  FamilyPlan plan, {
  FakeFamilyPlanRepository? plans,
}) async {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final fam = FakeFamilyRepository();
  await fam.createFamily(splitA: 50, childNames: ['Ava']);
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => const ProfilePage()),
      GoRoute(
        path: AppRoutes.paywall,
        builder: (_, _) => const Scaffold(body: Text('PAYWALL')),
      ),
      GoRoute(
        path: AppRoutes.deleteAccount,
        builder: (_, _) => const DeleteAccountPage(),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(
          FakeAuthRepository(userId: 'user-1'),
        ),
        familyRepositoryProvider.overrideWithValue(fam),
        familyPlanRepositoryProvider.overrideWithValue(
          plans ?? FakeFamilyPlanRepository(plan: plan),
        ),
        accountRepositoryProvider.overrideWithValue(FakeAccountRepository()),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
  return fam;
}

void main() {
  testWidgets('a free family tapping Add a child reaches the paywall', (
    tester,
  ) async {
    final fam = await _pump(tester, FamilyPlan.free);
    await tester.tap(find.text('Add a child'));
    await tester.pumpAndSettle();
    expect(find.text('PAYWALL'), findsOneWidget);
    expect(fam.addedChildren, isEmpty);
  });

  testWidgets('a Pro family adds a child by name', (tester) async {
    final fam = await _pump(tester, proPlan);
    await tester.tap(find.text('Add a child'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('new-child-name')), 'Ben');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(fam.addedChildren, ['Ben']);
  });

  testWidgets('no Notifications row while push is not available', (
    tester,
  ) async {
    // Push is switched off for now; a row that does nothing only confuses.
    await _pump(tester, proPlan);
    expect(find.text('Notifications'), findsNothing);
    expect(find.text('Fairtrail Pro'), findsOneWidget);
  });

  testWidgets('the Pro row shows the plan', (tester) async {
    await _pump(tester, proPlan);
    expect(find.text('Fairtrail Pro'), findsOneWidget);
    expect(find.text('Active'), findsOneWidget);
  });

  testWidgets('the Pro row shows Free plan for a free family', (tester) async {
    await _pump(tester, FamilyPlan.free);
    expect(find.text('Free plan'), findsOneWidget);
  });

  testWidgets('the Pro row shows no plan when the lookup fails', (
    tester,
  ) async {
    await _pump(tester, FamilyPlan.free, plans: _FailingPlanRepository());
    expect(find.text('Fairtrail Pro'), findsOneWidget);
    expect(find.text('Free plan'), findsNothing);
    expect(find.text('Active'), findsNothing);
    expect(find.text('Trial'), findsNothing);
  });

  testWidgets('Delete account sits directly above Sign out and opens the '
      'page', (tester) async {
    await _pump(tester, FamilyPlan.free);
    final delete = find.text('Delete account');
    final signOut = find.text('Sign out');
    expect(delete, findsOneWidget);
    expect(
      tester.getTopLeft(delete).dy,
      lessThan(tester.getTopLeft(signOut).dy),
    );
    // Nothing else sits between the two rows.
    for (final other in ['Privacy and terms', 'Recurring expenses']) {
      expect(
        tester.getTopLeft(find.text(other)).dy,
        lessThan(tester.getTopLeft(delete).dy),
      );
    }

    await tester.tap(delete);
    await tester.pumpAndSettle();
    expect(find.byType(DeleteAccountPage), findsOneWidget);
  });
}
