import 'package:fairtrail/core/design_system/atoms/pill_button.dart';
import 'package:fairtrail/core/design_system/molecules/first_time_tip.dart';
import 'package:fairtrail/core/design_system/organisms/app_bottom_bar.dart';
import 'package:fairtrail/domain/events/expense_payload.dart';
import 'package:fairtrail/features/auth/application/auth_providers.dart';
import 'package:fairtrail/features/auth/presentation/auth_page.dart';
import 'package:fairtrail/features/expenses/application/expense_providers.dart';
import 'package:fairtrail/features/family/application/family_providers.dart';
import 'package:fairtrail/features/guide/application/guide_providers.dart';
import 'package:fairtrail/features/guide/data/seen_flags_store.dart';
import 'package:fairtrail/features/guide/presentation/guide_page.dart';
import 'package:fairtrail/features/guide/presentation/intro_page.dart';
import 'package:fairtrail/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fakes.dart';

Future<void> _pump(
  WidgetTester tester, {
  required InMemorySeenFlagsStore store,
  String? userId = 'user-1',
  bool withExpense = false,
  String payer = 'user-1',
}) async {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final fam = FakeFamilyRepository();
  await fam.createFamily(splitA: 50, childNames: ['Ava']);
  final ledger = FakeLedgerRepository();
  if (withExpense) {
    await ledger.addExpense(
      familyId: 'fam-1',
      actorId: payer,
      payload: buildExpensePayload(
        amountMinor: 2550,
        currency: 'USD',
        date: DateTime(2026, 12, 1),
        childId: 'c0',
        category: 'school',
        payerSharePercent: 50,
        description: 'School trip',
      ),
    );
  }
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        seenFlagsStoreProvider.overrideWithValue(store),
        authRepositoryProvider.overrideWithValue(
          FakeAuthRepository(userId: userId),
        ),
        familyRepositoryProvider.overrideWithValue(fam),
        ledgerRepositoryProvider.overrideWithValue(ledger),
      ],
      child: const FairtrailApp(),
    ),
  );
  await tester.pumpAndSettle();
}

InMemorySeenFlagsStore _tipsUnseen() =>
    InMemorySeenFlagsStore({SeenKeys.intro, SeenKeys.guideDismissedBanner});

Finder _gotIt() => find.text('Got it');

void main() {
  group('intro', () {
    testWidgets('shows once before sign-in; Skip marks it seen', (t) async {
      final store = InMemorySeenFlagsStore();
      await _pump(t, store: store, userId: null);
      expect(find.byType(IntroPage), findsOneWidget);
      expect(find.text('One shared record'), findsOneWidget);
      await t.tap(find.text('Skip'));
      await t.pumpAndSettle();
      expect(find.byType(AuthPage), findsOneWidget);
      expect(store.isSeen(SeenKeys.intro), isTrue);

      // A fresh launch does not show it again.
      await _pump(t, store: store, userId: null);
      expect(find.byType(IntroPage), findsNothing);
      expect(find.byType(AuthPage), findsOneWidget);
    });

    testWidgets('Next through every page, then Get started', (t) async {
      final store = InMemorySeenFlagsStore();
      await _pump(t, store: store, userId: null);
      for (var i = 0; i < 3; i++) {
        await t.tap(find.text('Next'));
        await t.pumpAndSettle();
      }
      expect(find.text('Free to start'), findsOneWidget);
      expect(find.text('Skip').hitTestable(), findsNothing);
      await t.tap(find.text('Get started'));
      await t.pumpAndSettle();
      expect(find.byType(AuthPage), findsOneWidget);
      expect(store.isSeen(SeenKeys.intro), isTrue);
    });

    testWidgets('not shown to a signed-in user', (t) async {
      await _pump(t, store: InMemorySeenFlagsStore());
      expect(find.byType(IntroPage), findsNothing);
    });
  });

  group('home tips', () {
    testWidgets('solo, no expenses: invite then profile, once each', (t) async {
      final store = _tipsUnseen();
      await _pump(t, store: store);
      // The "Log your first expense" card covers the add tip.
      expect(find.byType(FirstTimeTip), findsOneWidget);
      expect(find.text('Log an expense and attach a receipt.'), findsNothing);
      expect(find.textContaining('Invite the other parent so'), findsOneWidget);

      await t.tap(_gotIt());
      await t.pumpAndSettle();
      expect(find.byType(FirstTimeTip), findsOneWidget);
      expect(find.textContaining('Settings, notifications'), findsOneWidget);

      await t.tap(_gotIt());
      await t.pumpAndSettle();
      expect(find.byType(FirstTimeTip), findsNothing);
      for (final k in [SeenKeys.tipInvite, SeenKeys.tipProfile]) {
        expect(store.isSeen(k), isTrue);
      }

      // Restart: nothing comes back.
      await _pump(t, store: store);
      expect(find.byType(FirstTimeTip), findsNothing);
    });

    testWidgets('the add tip waits for the first expense', (t) async {
      final store = InMemorySeenFlagsStore({
        SeenKeys.intro,
        SeenKeys.guideDismissedBanner,
        SeenKeys.tipBalance,
        SeenKeys.tipInvite,
        SeenKeys.tipProfile,
      });
      await _pump(t, store: store, withExpense: true);
      expect(find.text('Log an expense and attach a receipt.'), findsOneWidget);
    });

    testWidgets('opening the add flow retires the add tip', (t) async {
      final store = _tipsUnseen();
      await _pump(t, store: store);
      await t.tap(find.widgetWithText(PillButton, 'Add expense'));
      await t.pumpAndSettle();
      expect(store.isSeen(SeenKeys.tipAdd), isTrue);
    });

    testWidgets('with a balance, the balance tip comes first', (t) async {
      final store = _tipsUnseen();
      await _pump(t, store: store, withExpense: true, payer: 'user-2');
      expect(find.text('This is what is owed between you.'), findsOneWidget);
      await t.tap(_gotIt());
      await t.pumpAndSettle();
      expect(store.isSeen(SeenKeys.tipBalance), isTrue);
      expect(find.text('Log an expense and attach a receipt.'), findsOneWidget);
    });

    testWidgets('expense detail tip: only for the non-payer, once', (t) async {
      final store = InMemorySeenFlagsStore({
        SeenKeys.intro,
        SeenKeys.guideDismissedBanner,
        ...SeenKeys.tips.difference({SeenKeys.tipExpenseActions}),
      });
      // The current user paid: no tip.
      await _pump(t, store: store, withExpense: true);
      await t.tap(find.text('School trip'));
      await t.pumpAndSettle();
      expect(find.byType(FirstTimeTip), findsNothing);

      // The other parent paid: tip shows, then never again.
      await _pump(t, store: store, withExpense: true, payer: 'user-2');
      await t.tap(find.text('School trip'));
      await t.pumpAndSettle();
      expect(
        find.text('Approve, dispute or mark as paid here.'),
        findsOneWidget,
      );
      await t.tap(_gotIt());
      await t.pumpAndSettle();
      expect(find.byType(FirstTimeTip), findsNothing);
      expect(store.isSeen(SeenKeys.tipExpenseActions), isTrue);
    });
  });

  group('guide', () {
    testWidgets('banner opens the guide and then stays gone', (t) async {
      final store = InMemorySeenFlagsStore({SeenKeys.intro, ...SeenKeys.tips});
      await _pump(t, store: store);
      expect(find.text('New here? See how it works'), findsOneWidget);
      await t.tap(find.text('New here? See how it works'));
      await t.pumpAndSettle();
      expect(find.byType(GuidePage), findsOneWidget);
      expect(store.isSeen(SeenKeys.guideDismissedBanner), isTrue);
    });

    testWidgets('banner can be dismissed', (t) async {
      final store = InMemorySeenFlagsStore({SeenKeys.intro, ...SeenKeys.tips});
      await _pump(t, store: store);
      await t.tap(find.byTooltip('Dismiss'));
      await t.pumpAndSettle();
      expect(find.text('New here? See how it works'), findsNothing);
      expect(store.isSeen(SeenKeys.guideDismissedBanner), isTrue);
    });

    testWidgets('profile row opens the guide; reset buttons reset right keys', (
      t,
    ) async {
      final store = InMemorySeenFlagsStore(SeenKeys.all);
      await _pump(t, store: store);
      await t.tap(
        find.descendant(
          of: find.byType(AppBottomBar),
          matching: find.text('Profile'),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('How Fairtrail works'));
      await t.pumpAndSettle();
      expect(find.byType(GuidePage), findsOneWidget);
      expect(find.text('Corrections never overwrite anything'), findsOneWidget);

      await t.tap(find.text('Show tips again'));
      await t.pumpAndSettle();
      for (final k in SeenKeys.tips) {
        expect(store.isSeen(k), isFalse);
      }
      expect(store.isSeen(SeenKeys.intro), isTrue);

      await t.tap(find.text('Show the welcome tour again'));
      await t.pumpAndSettle();
      expect(store.isSeen(SeenKeys.intro), isFalse);
    });

    test('guide copy makes no legal claims', () {
      final text = guideSections
          .map((s) => '${s.title} ${s.body}')
          .join(' ')
          .toLowerCase();
      for (final bad in ['court', 'admissible', 'legal proof']) {
        expect(text.contains(bad), isFalse);
      }
    });
  });
}
