import 'dart:io';

import 'package:fairtrail/core/design_system/organisms/plan_limit_panel.dart';
import 'package:fairtrail/core/design_system/tokens/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrap(Widget child, {bool dark = false}) => MaterialApp(
  theme: dark ? AppTheme.dark() : AppTheme.light(),
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

void main() {
  testWidgets('states usage, reset date and that either parent can unlock', (
    t,
  ) async {
    var trial = 0, pro = 0, ask = 0;
    await t.pumpWidget(
      _wrap(
        PlanLimitPanel(
          used: 5,
          limit: 5,
          resetsOn: '1 January',
          onStartTrial: () => trial++,
          onSeePro: () => pro++,
          onAskOtherParent: () => ask++,
        ),
      ),
    );
    expect(find.textContaining('5 of 5 used'), findsOneWidget);
    expect(find.textContaining('1 January'), findsOneWidget);
    expect(find.textContaining('Either parent'), findsOneWidget);
    await t.tap(find.text('Start 7-day free trial'));
    await t.tap(find.text('See Pro'));
    await t.tap(find.text('Ask the other parent'));
    expect([trial, pro, ask], [1, 1, 1]);
  });

  testWidgets('hides the trial and ask buttons when they do not apply', (
    t,
  ) async {
    await t.pumpWidget(
      _wrap(
        PlanLimitPanel(
          used: 5,
          limit: 5,
          resetsOn: '1 January',
          onSeePro: () {},
        ),
        dark: true,
      ),
    );
    expect(find.text('Start 7-day free trial'), findsNothing);
    expect(find.text('Ask the other parent'), findsNothing);
    expect(find.text('See Pro'), findsOneWidget);
  });

  test('imports nothing from features/ or domain/', () {
    final src = File('lib/core/design_system/organisms/plan_limit_panel.dart')
        .readAsStringSync();
    expect(src, isNot(contains('/features/')));
    expect(src, isNot(contains('/domain/')));
  });
}
