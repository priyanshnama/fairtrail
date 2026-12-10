import 'package:fairtrail/core/design_system/organisms/balance_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pump(WidgetTester tester, List<BalanceCardLine> lines) =>
    tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: BalanceCard(lines: lines)),
      ),
    );

void main() {
  testWidgets('owes you', (tester) async {
    await _pump(tester, const [
      BalanceCardLine(
        headline: r'Other parent owes you $10.20',
        tone: BalanceTone.owedToYou,
      ),
    ]);
    expect(find.text(r'Other parent owes you $10.20'), findsOneWidget);
    expect(find.textContaining('disputed'), findsNothing);
  });

  testWidgets('you owe', (tester) async {
    await _pump(tester, const [
      BalanceCardLine(
        headline: r'You owe the other parent $7.00',
        tone: BalanceTone.youOwe,
      ),
    ]);
    expect(find.text(r'You owe the other parent $7.00'), findsOneWidget);
  });

  testWidgets('settled', (tester) async {
    await _pump(tester, const [
      BalanceCardLine(
        headline: 'All settled in USD',
        tone: BalanceTone.settled,
      ),
    ]);
    expect(find.text('All settled in USD'), findsOneWidget);
  });

  testWidgets('disputed figure shown separately', (tester) async {
    await _pump(tester, const [
      BalanceCardLine(
        headline: r'Other parent owes you $5.00',
        tone: BalanceTone.owedToYou,
        disputed: r'$3.00 disputed, not counted yet',
      ),
    ]);
    expect(find.text(r'Other parent owes you $5.00'), findsOneWidget);
    expect(find.text(r'$3.00 disputed, not counted yet'), findsOneWidget);
  });

  testWidgets('multi-currency shows one row per currency', (tester) async {
    await _pump(tester, const [
      BalanceCardLine(
        headline: r'Other parent owes you $5.00',
        tone: BalanceTone.owedToYou,
      ),
      BalanceCardLine(
        headline: r'You owe the other parent €2.00',
        tone: BalanceTone.youOwe,
      ),
    ]);
    expect(find.textContaining(r'$5.00'), findsOneWidget);
    expect(find.textContaining('€2.00'), findsOneWidget);
  });
}
