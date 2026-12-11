import 'package:fairtrail/core/routing/app_router.dart';
import 'package:fairtrail/domain/models/family_plan.dart';
import 'package:fairtrail/features/auth/application/auth_providers.dart';
import 'package:fairtrail/features/billing/application/plan_providers.dart';
import 'package:fairtrail/features/family/application/family_providers.dart';
import 'package:fairtrail/features/profile/presentation/profile_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fakes.dart';

Future<FakeFamilyRepository> _pump(WidgetTester tester, FamilyPlan plan) async {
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
          FakeFamilyPlanRepository(plan: plan),
        ),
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

  testWidgets('the Pro row shows the plan', (tester) async {
    await _pump(tester, proPlan);
    expect(find.text('Fairtrail Pro'), findsOneWidget);
    expect(find.text('Active'), findsOneWidget);
  });
}
