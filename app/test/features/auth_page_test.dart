import 'package:fairtrail/core/design_system/tokens/app_theme.dart';
import 'package:fairtrail/features/auth/application/auth_providers.dart';
import 'package:fairtrail/features/auth/data/auth_repository.dart';
import 'package:fairtrail/features/auth/presentation/auth_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fakes.dart';

Future<FakeAuthRepository> _pump(WidgetTester tester) async {
  final repo = FakeAuthRepository();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [authRepositoryProvider.overrideWithValue(repo)],
      child: MaterialApp(theme: AppTheme.light(), home: const AuthPage()),
    ),
  );
  return repo;
}

final _button = find.widgetWithText(OutlinedButton, 'Continue with Google');

void main() {
  testWidgets('tapping the button starts Google sign-in', (tester) async {
    final repo = await _pump(tester);
    await tester.tap(_button);
    await tester.pump();
    expect(repo.googleCalls, 1);
  });

  testWidgets('does not promise that everything is free', (tester) async {
    await _pump(tester);
    expect(find.textContaining('Free to start.'), findsOneWidget);
    expect(find.textContaining('Free to use'), findsNothing);
  });

  testWidgets('shows the error when sign-in fails', (tester) async {
    final repo = await _pump(tester);
    repo.failWith = const AuthFailure(
      'Google sign-in failed. Please try again.',
    );
    await tester.tap(_button);
    await tester.pump();
    expect(
      find.text('Google sign-in failed. Please try again.'),
      findsOneWidget,
    );
  });

  testWidgets('dismissing the account picker shows no error', (tester) async {
    final repo = await _pump(tester);
    repo.cancel = true;
    await tester.tap(_button);
    await tester.pump();
    expect(repo.googleCalls, 1);
    expect(find.textContaining('failed'), findsNothing);
    expect(_button, findsOneWidget);
  });
}
