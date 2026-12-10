import 'package:fairtrail/core/design_system/atoms/amount_text.dart';
import 'package:fairtrail/core/design_system/atoms/category_tile.dart';
import 'package:fairtrail/core/design_system/atoms/pill_button.dart';
import 'package:fairtrail/core/design_system/atoms/status_pill.dart';
import 'package:fairtrail/core/design_system/gallery/design_gallery_page.dart';
import 'package:fairtrail/core/design_system/molecules/accent_info_card.dart';
import 'package:fairtrail/core/design_system/molecules/event_trail_tile.dart';
import 'package:fairtrail/core/design_system/molecules/expense_card.dart';
import 'package:fairtrail/core/design_system/molecules/expense_row.dart';
import 'package:fairtrail/core/design_system/molecules/form_field_card.dart';
import 'package:fairtrail/core/design_system/molecules/info_banner.dart';
import 'package:fairtrail/core/design_system/molecules/quick_action.dart';
import 'package:fairtrail/core/design_system/molecules/section_header.dart';
import 'package:fairtrail/core/design_system/molecules/timeline_tile.dart';
import 'package:fairtrail/core/design_system/organisms/app_bottom_bar.dart';
import 'package:fairtrail/core/design_system/organisms/balance_card.dart';
import 'package:fairtrail/core/design_system/organisms/hero_balance_card.dart';
import 'package:fairtrail/core/design_system/tokens/app_theme.dart';
import 'package:fairtrail/core/design_system/tokens/app_tokens.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _themes = {'light': AppTheme.light(), 'dark': AppTheme.dark()};

Future<void> _pump(WidgetTester t, ThemeData theme, Widget w) => t.pumpWidget(
  MaterialApp(
    theme: theme,
    home: Scaffold(body: SingleChildScrollView(child: w)),
  ),
);

void main() {
  for (final MapEntry(key: name, value: theme) in _themes.entries) {
    group('$name theme', () {
      testWidgets('palette is attached', (t) async {
        expect(
          theme.extension<AppPalette>(),
          name == 'light' ? AppPalette.light : AppPalette.dark,
        );
        expect(
          theme.scaffoldBackgroundColor,
          theme.extension<AppPalette>()!.ground,
        );
      });

      testWidgets('PillButton variants render and tap', (t) async {
        var taps = 0;
        for (final v in PillButtonVariant.values) {
          await _pump(
            t,
            theme,
            PillButton(label: 'Go', variant: v, onPressed: () => taps++),
          );
          await t.tap(find.text('Go'));
        }
        expect(taps, 3);
      });

      testWidgets('PillButton busy and disabled ignore taps', (t) async {
        var taps = 0;
        await _pump(
          t,
          theme,
          PillButton(label: 'Go', busy: true, onPressed: () => taps++),
        );
        await t.tap(find.byType(PillButton));
        expect(find.text('Go'), findsNothing);
        await _pump(t, theme, const PillButton(label: 'Go', onPressed: null));
        await t.tap(find.text('Go'));
        expect(taps, 0);
      });

      testWidgets('StatusPill', (t) async {
        await _pump(
          t,
          theme,
          Column(
            children: [for (final k in StatusKind.values) StatusPill(kind: k)],
          ),
        );
        for (final l in ['Pending', 'Approved', 'Disputed', 'Paid']) {
          expect(find.text(l), findsOneWidget);
        }
        expect(
          StatusKind.fromLabel('Approved · Corrected'),
          StatusKind.approved,
        );
        expect(StatusKind.fromLabel('???'), StatusKind.pending);
      });

      testWidgets('CategoryTile fixed and custom', (t) async {
        await _pump(
          t,
          theme,
          Column(
            children: [
              CategoryTile.wire('school'),
              CategoryTile.wire('custom:pets'),
              CategoryTile.wire('unknown-future'),
            ],
          ),
        );
        expect(find.byIcon(Icons.school_outlined), findsOneWidget);
        expect(find.byIcon(Icons.sell_outlined), findsOneWidget);
        expect(find.byIcon(Icons.category_outlined), findsOneWidget);
      });

      testWidgets('AmountText', (t) async {
        await _pump(
          t,
          theme,
          Column(
            children: [
              for (final s in AmountSize.values)
                for (final tone in AmountTone.values)
                  AmountText(r'$1.00', size: s, tone: tone),
            ],
          ),
        );
        expect(find.text(r'$1.00'), findsNWidgets(16));
      });

      testWidgets('HeroBalanceCard', (t) async {
        var taps = 0;
        await _pump(
          t,
          theme,
          HeroBalanceCard(
            title: 'Owes you',
            amount: r'$6.25',
            chips: const ['1 expense', 'Split 50/50'],
            footer: 'note',
            onTap: () => taps++,
          ),
        );
        expect(find.text(r'$6.25'), findsOneWidget);
        expect(find.text('Split 50/50'), findsOneWidget);
        await t.tap(find.text(r'$6.25'));
        expect(taps, 1);
      });

      testWidgets('AccentInfoCard action, busy, error', (t) async {
        var taps = 0;
        await _pump(
          t,
          theme,
          AccentInfoCard(
            title: 'Invite',
            body: 'Free',
            actionLabel: 'Share',
            error: 'oops',
            onAction: () => taps++,
          ),
        );
        await t.tap(find.text('Share'));
        expect(taps, 1);
        expect(find.text('oops'), findsOneWidget);
        await _pump(
          t,
          theme,
          AccentInfoCard(
            title: 'Invite',
            body: 'Free',
            actionLabel: 'Share',
            busy: true,
            onAction: () => taps++,
          ),
        );
        expect(find.text('Share'), findsNothing);
      });

      testWidgets('ExpenseCard', (t) async {
        var taps = 0;
        await _pump(
          t,
          theme,
          ExpenseCard(
            title: 'Dentist',
            subtitle: 'Medical',
            amount: r'$85.00',
            status: StatusKind.approved,
            hasReceipt: true,
            onTap: () => taps++,
          ),
        );
        expect(find.text('Approved'), findsOneWidget);
        expect(find.byIcon(Icons.receipt_long), findsOneWidget);
        await t.tap(find.text('Dentist'));
        expect(taps, 1);
      });

      testWidgets('ExpenseRow wrapper keeps working', (t) async {
        var taps = 0;
        await _pump(
          t,
          theme,
          ExpenseRow(
            title: 'T',
            subtitle: 'S',
            amount: r'$1.00',
            status: 'Pending · Corrected',
            hasReceipt: false,
            onTap: () => taps++,
          ),
        );
        expect(find.text('Pending · Corrected'), findsOneWidget);
        await t.tap(find.text('T'));
        expect(taps, 1);
      });

      testWidgets('SectionHeader', (t) async {
        var taps = 0;
        await _pump(
          t,
          theme,
          SectionHeader(
            title: 'Recent',
            actionLabel: 'See all',
            onAction: () => taps++,
          ),
        );
        await t.tap(find.text('See all'));
        expect(taps, 1);
        await _pump(t, theme, const SectionHeader(title: 'Recent'));
        expect(find.text('See all'), findsNothing);
      });

      testWidgets('QuickAction', (t) async {
        var taps = 0;
        await _pump(
          t,
          theme,
          QuickAction(icon: Icons.search, label: 'Search', onTap: () => taps++),
        );
        await t.tap(find.text('Search'));
        expect(taps, 1);
      });

      testWidgets('FormFieldCard value, child and tap', (t) async {
        var taps = 0;
        await _pump(
          t,
          theme,
          Column(
            children: [
              FormFieldCard(label: 'For', value: 'Ava', onTap: () => taps++),
              const FormFieldCard(label: 'Note', child: Text('custom child')),
            ],
          ),
        );
        await t.tap(find.text('Ava'));
        expect(taps, 1);
        expect(find.text('custom child'), findsOneWidget);
      });

      testWidgets('TimelineTile', (t) async {
        await _pump(
          t,
          theme,
          const Column(
            children: [
              TimelineTile(
                title: 'Disputed',
                meta: 'Other · now',
                note: 'why',
                alert: true,
              ),
              TimelineTile(
                title: 'Created',
                meta: 'You · then',
                details: ['d1'],
                isLast: true,
              ),
              EventTrailTile(
                title: 'Wrapped',
                actor: 'You',
                timestamp: 'x',
                isLast: true,
              ),
            ],
          ),
        );
        for (final s in ['Disputed', 'why', 'd1', 'You · x']) {
          expect(find.text(s), findsOneWidget);
        }
      });

      testWidgets('AppBottomBar selects and adds', (t) async {
        int? sel;
        var adds = 0;
        await t.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              bottomNavigationBar: AppBottomBar(
                items: const [
                  BottomBarItem(icon: Icons.home, label: 'Home'),
                  BottomBarItem(icon: Icons.list, label: 'List'),
                  BottomBarItem(icon: Icons.search, label: 'Search'),
                  BottomBarItem(icon: Icons.ios_share, label: 'Export'),
                ],
                currentIndex: 0,
                onSelected: (i) => sel = i,
                onAdd: () => adds++,
              ),
            ),
          ),
        );
        await t.tap(find.text('Export'));
        expect(sel, 3);
        await t.tap(find.byIcon(Icons.add));
        expect(adds, 1);
      });

      testWidgets('restyled legacy widgets still render', (t) async {
        await _pump(
          t,
          theme,
          Column(
            children: [
              const BalanceCard(
                lines: [
                  BalanceCardLine(
                    headline: 'h',
                    tone: BalanceTone.youOwe,
                    disputed: 'd',
                  ),
                ],
              ),
              InfoBanner(
                title: 'T',
                body: 'B',
                actionLabel: 'A',
                onAction: () {},
                error: 'e',
              ),
            ],
          ),
        );
        expect(find.text('h'), findsOneWidget);
        expect(find.text('A'), findsOneWidget);
      });

      testWidgets(
        'component themes: filled button, field, chip, dialog, snackbar',
        (t) async {
          await t.pumpWidget(
            MaterialApp(
              theme: theme,
              home: Scaffold(
                body: Builder(
                  builder: (c) => Column(
                    children: [
                      FilledButton(onPressed: () {}, child: const Text('F')),
                      const TextField(
                        decoration: InputDecoration(labelText: 'L'),
                      ),
                      const Chip(label: Text('C')),
                      FloatingActionButton(
                        onPressed: () {},
                        child: const Icon(Icons.add),
                      ),
                      TextButton(
                        onPressed: () {
                          showDialog<void>(
                            context: c,
                            builder: (_) => const AlertDialog(title: Text('D')),
                          );
                          ScaffoldMessenger.of(c)
                              .showSnackBar(const SnackBar(content: Text('S')));
                        },
                        child: const Text('open'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
          await t.tap(find.text('open'));
          await t.pumpAndSettle();
          expect(find.text('D'), findsOneWidget);
          expect(find.text('S'), findsOneWidget);
        },
      );

      testWidgets('gallery builds with no overflow', (t) async {
        t.view.physicalSize = const Size(390 * 3, 900 * 3);
        t.view.devicePixelRatio = 3;
        addTearDown(t.view.reset);
        await t.pumpWidget(
          MaterialApp(theme: theme, home: const DesignGalleryPage()),
        );
        await t.pumpAndSettle();
        expect(find.text('Design system'), findsOneWidget);
      });
    });
  }
}
