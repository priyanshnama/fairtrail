import 'package:fairtrail/core/design_system/atoms/pill_button.dart';
import 'package:fairtrail/core/design_system/organisms/split_picker.dart';
import 'package:fairtrail/core/design_system/tokens/app_theme.dart';
import 'package:fairtrail/core/routing/app_router.dart';
import 'package:fairtrail/features/auth/application/auth_providers.dart';
import 'package:fairtrail/features/family/application/family_providers.dart';
import 'package:fairtrail/features/family/presentation/family_setup_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fakes.dart';

late FakeAuthRepository auth;

Future<FakeFamilyRepository> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(800, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final repo = FakeFamilyRepository();
  auth = FakeAuthRepository(userId: 'user-1');
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => const FamilySetupPage()),
      GoRoute(
        path: AppRoutes.deleteAccount,
        builder: (_, _) => const Scaffold(body: Text('DELETE PAGE')),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        familyRepositoryProvider.overrideWithValue(repo),
        authRepositoryProvider.overrideWithValue(auth),
      ],
      child: MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
    ),
  );
  await tester.pump();
  return repo;
}

void main() {
  testWidgets('explains what the split percentage means', (tester) async {
    await _pump(tester);
    final helper = find.byKey(const Key('split-helper'));
    expect(helper, findsOneWidget);
    final text = tester.widget<Text>(helper).data!;
    expect(text, contains('your share of each expense by default'));
    expect(text, contains('change it on a single expense'));
    expect(text, contains('every change stays visible'));
  });

  testWidgets('someone who stops here can sign out', (tester) async {
    await _pump(tester);
    await tester.ensureVisible(find.text('Sign out'));
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    // The fake's user id stream goes to null on sign-out.
    expect(await auth.userIdChanges().first, isNull);
  });

  testWidgets('someone who stops here can reach Delete account', (
    tester,
  ) async {
    await _pump(tester);
    await tester.ensureVisible(find.text('Delete account'));
    await tester.tap(find.text('Delete account'));
    await tester.pumpAndSettle();
    expect(find.text('DELETE PAGE'), findsOneWidget);
  });

  testWidgets('needs at least one named child', (tester) async {
    final repo = await _pump(tester);
    await tester.tap(find.widgetWithText(PillButton, 'Continue'));
    await tester.pump();
    expect(find.text('Required'), findsOneWidget);
    expect(repo.createCalls, isEmpty);
  });

  testWidgets('creates the family with one child and the chosen split', (
    tester,
  ) async {
    final repo = await _pump(tester);
    await tester.enterText(
      find.widgetWithText(TextFormField, "Child's name"),
      ' Ava ',
    );
    await tester.tap(find.text('60/40'));
    await tester.pump();
    await tester.tap(find.widgetWithText(PillButton, 'Continue'));
    await tester.pumpAndSettle();

    expect(repo.createCalls.single.splitA, 60);
    expect(repo.createCalls.single.names, ['Ava']);
  });

  testWidgets('setup takes a single child and says more come with Pro', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.widgetWithText(TextFormField, "Child's name"), findsOneWidget);
    expect(find.text('Add another child'), findsNothing);
    expect(find.byKey(const Key('children-pro-note')), findsOneWidget);
    expect(find.textContaining('Pro'), findsWidgets);
  });

  testWidgets('shows an error when saving fails', (tester) async {
    final repo = await _pump(tester);
    repo.failCreate = true;
    await tester.enterText(
      find.widgetWithText(TextFormField, "Child's name"),
      'Ava',
    );
    await tester.tap(find.widgetWithText(PillButton, 'Continue'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not save'), findsOneWidget);
  });

  testWidgets('SplitPicker shows both sides of the split', (tester) async {
    var value = 50;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => SplitPicker(
              yourShare: value,
              onChanged: (v) => setState(() => value = v),
            ),
          ),
        ),
      ),
    );
    expect(
      find.text('You pay 50%, the other parent pays 50%.'),
      findsOneWidget,
    );
    await tester.tap(find.text('70/30'));
    await tester.pump();
    expect(value, 70);
    expect(
      find.text('You pay 70%, the other parent pays 30%.'),
      findsOneWidget,
    );
  });
}
