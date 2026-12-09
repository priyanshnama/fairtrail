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
  await tester.pumpWidget(ProviderScope(
    overrides: [authRepositoryProvider.overrideWithValue(repo)],
    child: MaterialApp(theme: AppTheme.light(), home: const AuthPage()),
  ));
  return repo;
}

void main() {
  testWidgets('sign in sends trimmed email and password', (tester) async {
    final repo = await _pump(tester);
    await tester.enterText(find.widgetWithText(TextFormField, 'Email'), ' a@b.co ');
    await tester.enterText(find.widgetWithText(TextFormField, 'Password'), 'secret123');
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pump();

    expect(repo.signInCalls.single.email, 'a@b.co');
    expect(repo.signInCalls.single.password, 'secret123');
  });

  testWidgets('empty and invalid input is rejected before calling the server',
      (tester) async {
    final repo = await _pump(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pump();
    expect(find.text('Required'), findsNWidgets(2));

    await tester.enterText(find.widgetWithText(TextFormField, 'Email'), 'nope');
    await tester.enterText(find.widgetWithText(TextFormField, 'Password'), 'x');
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pump();
    expect(find.text('Enter a valid email'), findsOneWidget);
    expect(repo.signInCalls, isEmpty);
  });

  testWidgets('shows the server error message', (tester) async {
    final repo = await _pump(tester);
    repo.failWith = const AuthFailure('Invalid login credentials');
    await tester.enterText(find.widgetWithText(TextFormField, 'Email'), 'a@b.co');
    await tester.enterText(find.widgetWithText(TextFormField, 'Password'), 'wrongpass');
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();

    expect(find.text('Invalid login credentials'), findsOneWidget);
  });

  testWidgets('sign up needs a name and an 8+ character password', (tester) async {
    final repo = await _pump(tester);
    await tester.tap(find.text('Create an account'));
    await tester.pump();

    await tester.enterText(find.widgetWithText(TextFormField, 'Your name'), 'Sam');
    await tester.enterText(find.widgetWithText(TextFormField, 'Email'), 'a@b.co');
    await tester.enterText(find.widgetWithText(TextFormField, 'Password'), 'short');
    await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
    await tester.pump();
    expect(find.text('Use at least 8 characters'), findsOneWidget);
    expect(repo.signUpCalls, isEmpty);

    await tester.enterText(find.widgetWithText(TextFormField, 'Password'), 'longenough');
    await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
    await tester.pump();
    expect(repo.signUpCalls.single.name, 'Sam');
  });

  testWidgets('email confirmation message returns the user to sign in',
      (tester) async {
    final repo = await _pump(tester);
    repo.signUpResult = SignUpResult.needsEmailConfirmation;
    await tester.tap(find.text('Create an account'));
    await tester.pump();
    await tester.enterText(find.widgetWithText(TextFormField, 'Your name'), 'Sam');
    await tester.enterText(find.widgetWithText(TextFormField, 'Email'), 'a@b.co');
    await tester.enterText(find.widgetWithText(TextFormField, 'Password'), 'longenough');
    await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Check your email'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);
  });
}
