import 'dart:async';

import 'package:fairtrail/core/design_system/atoms/pill_button.dart';
import 'package:fairtrail/core/design_system/molecules/inline_error.dart';
import 'package:fairtrail/domain/models/family.dart';
import 'package:fairtrail/features/account/application/account_providers.dart';
import 'package:fairtrail/features/account/presentation/delete_account_page.dart';
import 'package:fairtrail/features/auth/application/auth_providers.dart';
import 'package:fairtrail/features/auth/data/auth_repository.dart';
import 'package:fairtrail/features/family/application/family_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fake_account.dart';
import '../../support/fakes.dart';

const _solo = Family(
  id: 'fam-1',
  defaultSplitA: 50,
  children: [Child(id: 'c0', name: 'Ava')],
  members: [FamilyMember(userId: 'user-1', role: ParentRole.parentA)],
);

const _twoParents = Family(
  id: 'fam-1',
  defaultSplitA: 50,
  children: [Child(id: 'c0', name: 'Ava')],
  members: [
    FamilyMember(userId: 'user-1', role: ParentRole.parentA),
    FamilyMember(userId: 'user-2', role: ParentRole.parentB),
  ],
);

const _field = Key('delete-confirm');

class _Harness {
  _Harness(this.container, this.account);

  final ProviderContainer container;
  final FakeAccountRepository account;

  String? get signedInAs => container.read(authUserIdProvider).value;
}

Future<_Harness> _pump(
  WidgetTester tester, {
  Family? family = _solo,
  AuthRepository? auth,
}) async {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final account = FakeAccountRepository();
  final container = ProviderContainer(
    overrides: [
      authRepositoryProvider.overrideWithValue(
        auth ?? FakeAuthRepository(userId: 'user-1'),
      ),
      familyRepositoryProvider.overrideWithValue(
        FakeFamilyRepository(family: family),
      ),
      accountRepositoryProvider.overrideWithValue(account),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: DeleteAccountPage()),
    ),
  );
  await tester.pumpAndSettle();
  return _Harness(container, account);
}

PillButton _button(WidgetTester tester) =>
    tester.widget<PillButton>(find.byType(PillButton));

/// Every piece of text on the page, lower-cased, for wording checks.
String _allText(WidgetTester tester) => tester
    .widgetList<Text>(find.byType(Text))
    .map((t) => t.data ?? t.textSpan?.toPlainText() ?? '')
    .join('\n')
    .toLowerCase();

void main() {
  testWidgets('the button stays off until exactly DELETE is typed', (
    tester,
  ) async {
    final h = await _pump(tester);
    expect(_button(tester).onPressed, isNull);

    for (final wrong in ['delete', 'Delete', 'DELET', 'DELETE!', 'DELETE ME']) {
      await tester.enterText(find.byKey(_field), wrong);
      await tester.pump();
      expect(_button(tester).onPressed, isNull, reason: wrong);
    }
    await tester.tap(find.byType(PillButton));
    await tester.pumpAndSettle();
    expect(h.account.deleteCalls, 0);

    await tester.enterText(find.byKey(_field), 'DELETE');
    await tester.pump();
    expect(_button(tester).onPressed, isNotNull);

    // A keyboard often adds a space after a suggested word.
    await tester.enterText(find.byKey(_field), 'DELETE ');
    await tester.pump();
    expect(_button(tester).onPressed, isNotNull);
  });

  testWidgets('success deletes once and signs the user out', (tester) async {
    final h = await _pump(tester);
    expect(h.signedInAs, 'user-1');

    await tester.enterText(find.byKey(_field), 'DELETE');
    await tester.pump();
    await tester.tap(find.byType(PillButton));
    await tester.pumpAndSettle();

    expect(h.account.deleteCalls, 1);
    expect(h.signedInAs, isNull);
    expect(find.byType(InlineError), findsNothing);
  });

  testWidgets('the button is busy while the deletion runs', (tester) async {
    final h = await _pump(tester);
    h.account.hold = Completer<void>();

    await tester.enterText(find.byKey(_field), 'DELETE');
    await tester.pump();
    await tester.tap(find.byType(PillButton));
    await tester.pump();

    expect(_button(tester).busy, isTrue);
    // A second tap while busy does nothing.
    await tester.tap(find.byType(PillButton));
    await tester.pump();
    expect(h.account.deleteCalls, 1);

    h.account.hold!.complete();
    await tester.pumpAndSettle();
    expect(h.signedInAs, isNull);
  });

  testWidgets('failure shows an error and keeps the user signed in', (
    tester,
  ) async {
    final h = await _pump(tester);
    h.account.failWith = Exception('server_error');

    await tester.enterText(find.byKey(_field), 'DELETE');
    await tester.pump();
    await tester.tap(find.byType(PillButton));
    await tester.pumpAndSettle();

    expect(h.account.deleteCalls, 1);
    expect(find.byType(InlineError), findsOneWidget);
    expect(h.signedInAs, 'user-1');
    // Still usable: the user can try again.
    expect(_button(tester).busy, isFalse);
    expect(_button(tester).onPressed, isNotNull);
  });

  testWidgets('a sign-out that fails after deletion does not offer the form '
      'again', (tester) async {
    final auth = SignOutFailsAuthRepository(userId: 'user-1');
    final h = await _pump(tester, auth: auth);

    await tester.enterText(find.byKey(_field), 'DELETE');
    await tester.pump();
    await tester.tap(find.byType(PillButton));
    await tester.pumpAndSettle();

    expect(h.account.deleteCalls, 1);
    expect(auth.signOutCalls, 1);
    expect(tester.takeException(), isNull);
    expect(find.text('Your account has been deleted'), findsOneWidget);
    expect(find.byType(PillButton), findsNothing);
    expect(find.byKey(_field), findsNothing);
  });

  testWidgets('a solo parent is told the whole family is erased', (
    tester,
  ) async {
    await _pump(tester, family: _solo);
    final text = _allText(tester);
    expect(text, contains('only parent'));
    expect(text, contains('every expense entry'));
    expect(text, contains('receipt photo'));
    expect(text, contains('child'));
    expect(text, contains('cannot be undone'));
    expect(text, isNot(contains('other parent')));
  });

  testWidgets('with another parent, the shared record is said to stay', (
    tester,
  ) async {
    await _pump(tester, family: _twoParents);
    final text = _allText(tester);
    expect(text, contains('sign-in, profile and membership'));
    expect(text, contains('stays for the other parent'));
    expect(text, contains('without your name or account'));
    expect(text, isNot(contains('only parent')));
    expect(text, isNot(contains('every expense entry')));
  });

  for (final family in [_solo, _twoParents]) {
    final who = family.members.length == 1 ? 'solo' : 'two parents';
    testWidgets('$who: the page covers the subscription and signed records, '
        'with no legal claims', (tester) async {
      await _pump(tester, family: family);
      final text = _allText(tester);
      expect(text, contains('does not cancel a google play subscription'));
      expect(text, contains('cancel it in google play'));
      expect(text, contains('fingerprint'));
      expect(text, isNot(contains('court')));
      expect(text, isNot(contains('admissible')));
    });
  }

  testWidgets('someone with no family can still delete their account', (
    tester,
  ) async {
    final h = await _pump(tester, family: null);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(
      find.textContaining('not set up or joined a family'),
      findsOneWidget,
    );
    expect(find.textContaining('Every expense entry'), findsNothing);

    await tester.enterText(find.byKey(_field), 'DELETE');
    await tester.pump();
    await tester.tap(find.widgetWithText(PillButton, 'Delete my account'));
    await tester.pumpAndSettle();
    expect(h.account.deleteCalls, 1);
    expect(h.signedInAs, isNull);
  });
}
