import 'package:fairtrail/core/design_system/atoms/pill_button.dart';
import 'package:fairtrail/core/design_system/organisms/split_picker.dart';
import 'package:fairtrail/core/design_system/tokens/app_theme.dart';
import 'package:fairtrail/features/family/application/family_providers.dart';
import 'package:fairtrail/features/family/presentation/family_setup_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fakes.dart';

Future<FakeFamilyRepository> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final repo = FakeFamilyRepository();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [familyRepositoryProvider.overrideWithValue(repo)],
      child: MaterialApp(
        theme: AppTheme.light(),
        home: const FamilySetupPage(),
      ),
    ),
  );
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

  testWidgets('needs at least one named child', (tester) async {
    final repo = await _pump(tester);
    await tester.tap(find.widgetWithText(PillButton, 'Continue'));
    await tester.pump();
    expect(find.text('Required'), findsOneWidget);
    expect(repo.createCalls, isEmpty);
  });

  testWidgets('creates the family with chosen children and split', (
    tester,
  ) async {
    final repo = await _pump(tester);
    await tester.enterText(
      find.widgetWithText(TextFormField, "Child's name"),
      ' Ava ',
    );
    await tester.tap(find.text('Add another child'));
    await tester.pump();
    await tester.enterText(
      find.widgetWithText(TextFormField, "Child 2's name"),
      'Ben',
    );
    await tester.tap(find.text('60/40'));
    await tester.pump();
    await tester.tap(find.widgetWithText(PillButton, 'Continue'));
    await tester.pumpAndSettle();

    expect(repo.createCalls.single.splitA, 60);
    expect(repo.createCalls.single.names, ['Ava', 'Ben']);
  });

  testWidgets('a removed child is not submitted', (tester) async {
    final repo = await _pump(tester);
    await tester.enterText(
      find.widgetWithText(TextFormField, "Child's name"),
      'Ava',
    );
    await tester.tap(find.text('Add another child'));
    await tester.pump();
    await tester.tap(find.byTooltip('Remove').last);
    await tester.pump();
    await tester.tap(find.widgetWithText(PillButton, 'Continue'));
    await tester.pumpAndSettle();

    expect(repo.createCalls.single.names, ['Ava']);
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
