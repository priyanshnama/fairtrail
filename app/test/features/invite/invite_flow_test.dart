import 'package:fairtrail/core/design_system/atoms/pill_button.dart';
import 'package:fairtrail/domain/models/family.dart';
import 'package:fairtrail/domain/services/invite_link.dart';
import 'package:fairtrail/features/auth/application/auth_providers.dart';
import 'package:fairtrail/features/expenses/application/expense_providers.dart';
import 'package:fairtrail/features/family/application/family_providers.dart';
import 'package:fairtrail/features/family/presentation/family_setup_page.dart';
import 'package:fairtrail/features/home/presentation/home_page.dart';
import 'package:fairtrail/features/guide/application/guide_providers.dart';
import 'package:fairtrail/features/guide/data/seen_flags_store.dart';
import 'package:fairtrail/features/invite/application/invite_providers.dart';
import 'package:fairtrail/features/invite/data/invite_repository.dart';
import 'package:fairtrail/features/invite/presentation/join_page.dart';
import 'package:fairtrail/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fakes.dart';

late FakeFamilyRepository fam;
late FakeInviteRepository invites;
late FakeShareService share;

Future<void> _pump(
  WidgetTester tester, {
  Family? family,
  InMemorySeenFlagsStore? seen,
}) async {
  tester.view.physicalSize = const Size(800, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  fam = FakeFamilyRepository(family: family);
  invites = FakeInviteRepository(fam);
  share = FakeShareService();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        if (seen != null) seenFlagsStoreProvider.overrideWithValue(seen),
        authRepositoryProvider.overrideWithValue(
          FakeAuthRepository(userId: 'user-1'),
        ),
        familyRepositoryProvider.overrideWithValue(fam),
        ledgerRepositoryProvider.overrideWithValue(FakeLedgerRepository()),
        inviteRepositoryProvider.overrideWithValue(invites),
        shareServiceProvider.overrideWithValue(share),
      ],
      child: const FairtrailApp(),
    ),
  );
  await tester.pumpAndSettle();
}

const _solo = Family(
  id: 'fam-1',
  defaultSplitA: 50,
  children: [Child(id: 'c0', name: 'Ava')],
  members: [FamilyMember(userId: 'user-1', role: ParentRole.parentA)],
);

const _both = Family(
  id: 'fam-1',
  defaultSplitA: 50,
  children: [Child(id: 'c0', name: 'Ava')],
  members: [
    FamilyMember(userId: 'user-1', role: ParentRole.parentA),
    FamilyMember(userId: 'user-2', role: ParentRole.parentB),
  ],
);

void main() {
  group('inviting', () {
    testWidgets('a solo parent can create and share an invite link', (
      tester,
    ) async {
      await _pump(tester, family: _solo);
      await tester.tap(find.text('Create invite link'));
      await tester.pumpAndSettle();

      expect(invites.created, 1);
      expect(share.shared, hasLength(1));
      expect(
        share.shared.single,
        contains(inviteLink(FakeInviteRepository.token)),
      );
      expect(share.shared.single, contains(FakeInviteRepository.token));
      // No legal claims in what we send people.
      expect(share.shared.single.toLowerCase(), isNot(contains('court')));
      expect(find.text('Share invite again'), findsOneWidget);
    });

    testWidgets('after sharing, a line says what happens next', (tester) async {
      await _pump(tester, family: _solo);
      expect(find.textContaining('What happens next'), findsNothing);
      await tester.tap(find.text('Create invite link'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining(
          'they open the link or paste the code, sign in with Google, and '
          'you will both see the same list',
        ),
        findsOneWidget,
      );
      // Sharing again still works.
      await tester.tap(find.text('Share invite again'));
      await tester.pumpAndSettle();
      expect(share.shared, hasLength(2));
    });

    testWidgets('an existing open invite is reused, not duplicated', (
      tester,
    ) async {
      await _pump(tester, family: _solo);
      // An invite made earlier (for example on another day) is still open.
      invites.open = Invite(
        token: FakeInviteRepository.token,
        expiresAt: DateTime.utc(2026, 12, 17),
      );
      await tester.tap(find.text('Create invite link'));
      await tester.pumpAndSettle();

      expect(invites.created, 0);
      expect(share.shared.single, contains(FakeInviteRepository.token));
    });

    testWidgets('no invite prompt once both parents are in', (tester) async {
      await _pump(tester, family: _both);
      expect(find.byType(HomePage), findsOneWidget);
      expect(find.text('Invite the other parent'), findsNothing);
    });
  });

  group('joining', () {
    Future<void> openJoin(WidgetTester tester) async {
      await _pump(tester); // signed in, no family: lands on setup
      expect(find.byType(FamilySetupPage), findsOneWidget);
      await tester.tap(find.text('The other parent invited me'));
      await tester.pumpAndSettle();
      expect(find.byType(JoinPage), findsOneWidget);
    }

    final joinButton = find.widgetWithText(PillButton, 'Join family');
    final field = find.widgetWithText(TextFormField, 'Invite link or code');

    testWidgets('pasting a link joins the family and opens home', (
      tester,
    ) async {
      await openJoin(tester);
      await tester.enterText(
        field,
        'Join me: ${inviteLink(FakeInviteRepository.token)}'.split(' ').last,
      );
      await tester.tap(joinButton);
      await tester.pumpAndSettle();

      expect(invites.accepted, [FakeInviteRepository.token]);
      expect(find.byType(HomePage), findsOneWidget);
      expect(find.text('Invite the other parent'), findsNothing);
    });

    testWidgets('joining shows a welcome once, naming the child', (
      tester,
    ) async {
      final seen = InMemorySeenFlagsStore({
        SeenKeys.intro,
        ...SeenKeys.tips,
        SeenKeys.guideDismissedBanner,
      });
      await _pump(tester, seen: seen);
      await tester.tap(find.text('The other parent invited me'));
      await tester.pumpAndSettle();
      await tester.enterText(field, FakeInviteRepository.token);
      await tester.tap(joinButton);
      await tester.pumpAndSettle();

      expect(find.byType(HomePage), findsOneWidget);
      expect(find.text("You've joined Ava's family"), findsOneWidget);
      expect(
        find.text('You can approve, dispute or mark expenses as paid.'),
        findsOneWidget,
      );
      expect(
        find.text('You never have to pay. Your family shares one plan.'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Nothing is ever edited silently'),
        findsOneWidget,
      );
      expect(seen.isSeen(SeenKeys.joinedWelcome), isTrue);

      await tester.tap(find.text('Got it'));
      await tester.pumpAndSettle();
      expect(find.text("You've joined Ava's family"), findsNothing);
    });

    testWidgets('no welcome when it was already seen on this phone', (
      tester,
    ) async {
      await _pump(tester, seen: InMemorySeenFlagsStore(SeenKeys.all));
      await tester.tap(find.text('The other parent invited me'));
      await tester.pumpAndSettle();
      await tester.enterText(field, FakeInviteRepository.token);
      await tester.tap(joinButton);
      await tester.pumpAndSettle();
      expect(find.byType(HomePage), findsOneWidget);
      expect(find.textContaining("You've joined"), findsNothing);
    });

    testWidgets('a bare code works too', (tester) async {
      await openJoin(tester);
      await tester.enterText(field, FakeInviteRepository.token);
      await tester.tap(joinButton);
      await tester.pumpAndSettle();
      expect(invites.accepted, [FakeInviteRepository.token]);
    });

    testWidgets('junk is rejected before calling the server', (tester) async {
      await openJoin(tester);
      await tester.enterText(field, 'nonsense');
      await tester.tap(joinButton);
      await tester.pumpAndSettle();
      expect(find.text('That does not look like an invite'), findsOneWidget);
      expect(invites.accepted, isEmpty);
    });

    testWidgets('a refused invite shows the reason and stays on the page', (
      tester,
    ) async {
      await openJoin(tester);
      invites.acceptFails = const InviteFailure(
        'That family already has two parents.',
      );
      await tester.enterText(field, FakeInviteRepository.token);
      await tester.tap(joinButton);
      await tester.pumpAndSettle();
      expect(find.text('That family already has two parents.'), findsOneWidget);
      expect(find.byType(JoinPage), findsOneWidget);
    });

    testWidgets('back returns to family setup', (tester) async {
      await openJoin(tester);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byType(FamilySetupPage), findsOneWidget);
    });
  });
}
