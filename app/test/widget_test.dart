import 'package:flutter_test/flutter_test.dart';
import 'package:fairtrail/main.dart';

void main() {
  testWidgets('app launches', (tester) async {
    await tester.pumpWidget(const FairtrailApp());
    expect(find.byType(FairtrailApp), findsOneWidget);
  });
}
