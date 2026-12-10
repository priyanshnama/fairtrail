import 'package:fairtrail/core/design_system/atoms/status_pill.dart';
import 'package:fairtrail/core/design_system/molecules/receipt_tile.dart';
import 'package:fairtrail/core/design_system/molecules/split_bar.dart';
import 'package:fairtrail/core/design_system/organisms/event_trail.dart';
import 'package:fairtrail/core/design_system/organisms/expense_actions.dart';
import 'package:fairtrail/core/design_system/organisms/expense_summary_card.dart';
import 'package:fairtrail/core/design_system/tokens/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _themes = {'light': AppTheme.light(), 'dark': AppTheme.dark()};

void main() {
  for (final MapEntry(key: name, value: theme) in _themes.entries) {
    testWidgets('expense components render in $name', (t) async {
      t.view.physicalSize = const Size(800, 3000);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      var corrected = false;
      var viewed = false;
      await t.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  const ExpenseSummaryCard(
                    overline: 'School · Ava',
                    status: StatusKind.disputed,
                    amount: r'$12.50',
                    title: 'Test expense',
                    facts: ['2026-12-10', 'Payer covers 50%'],
                  ),
                  ReceiptTile(attached: true, onView: () => viewed = true),
                  const ReceiptTile(attached: false),
                  const SplitBar(yourShare: 60, caption: 'They owe you.'),
                  const EventTrail(
                    items: [
                      EventTrailItem(
                        title: 'Disputed',
                        actor: 'Other parent',
                        timestamp: 'now',
                        note: 'Wrong split',
                        alert: true,
                      ),
                      EventTrailItem(
                        title: 'Created',
                        actor: 'You',
                        timestamp: 'earlier',
                      ),
                    ],
                  ),
                  ExpenseActions(
                    onApprove: () {},
                    onCorrect: () => corrected = true,
                    onMarkPaid: () {},
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      expect(find.text('School · Ava'), findsOneWidget);
      expect(find.text('Disputed'), findsNWidgets(2)); // pill + trail
      expect(find.text('Wrong split'), findsOneWidget);
      expect(find.text('You 60% · Them 40%'), findsOneWidget);
      expect(find.text('No receipt attached.'), findsOneWidget);
      await t.tap(find.text('View receipt'));
      await t.tap(find.text('Correct'));
      expect(viewed, isTrue);
      expect(corrected, isTrue);
      expect(t.takeException(), isNull);
    });
  }
}
