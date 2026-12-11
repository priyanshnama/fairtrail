import 'package:fairtrail/core/design_system/atoms/page_dots.dart';
import 'package:fairtrail/core/design_system/molecules/dismissible_note.dart';
import 'package:fairtrail/core/design_system/molecules/first_time_tip.dart';
import 'package:fairtrail/core/design_system/tokens/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrap(Widget w) => MaterialApp(
  theme: AppTheme.light(),
  home: Scaffold(body: w),
);

void main() {
  for (final onTop in [true, false]) {
    testWidgets('FirstTimeTip renders and dismisses (arrowOnTop $onTop)', (
      t,
    ) async {
      var dismissed = 0;
      await t.pumpWidget(
        _wrap(
          FirstTimeTip(
            text: 'Hello there',
            arrowOnTop: onTop,
            arrowAlignment: 0.8,
            onDismiss: () => dismissed++,
          ),
        ),
      );
      expect(find.text('Hello there'), findsOneWidget);
      await t.tap(find.text('Got it'));
      expect(dismissed, 1);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('DismissibleNote and PageDots smoke', (t) async {
    var tapped = 0, closed = 0;
    await t.pumpWidget(
      _wrap(
        Column(
          children: [
            DismissibleNote(
              text: 'Note',
              onTap: () => tapped++,
              onDismiss: () => closed++,
            ),
            const PageDots(count: 4, index: 1),
          ],
        ),
      ),
    );
    await t.tap(find.text('Note'));
    await t.tap(find.byTooltip('Dismiss'));
    expect((tapped, closed), (1, 1));
  });
}
