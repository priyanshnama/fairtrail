import 'dart:async';

import 'package:fairtrail/core/design_system/atoms/pill_button.dart';
import 'package:fairtrail/core/design_system/molecules/info_sheet_content.dart';
import 'package:fairtrail/features/auth/application/auth_providers.dart';
import 'package:fairtrail/features/expenses/application/expense_providers.dart';
import 'package:fairtrail/features/family/application/family_providers.dart';
import 'package:fairtrail/features/notifications/application/notifications_controller.dart';
import 'package:fairtrail/features/notifications/data/device_token_repository.dart';
import 'package:fairtrail/features/notifications/data/push_service.dart';
import 'package:fairtrail/features/notifications/presentation/notifications_banner.dart';
import 'package:fairtrail/core/routing/app_router.dart';
import 'package:fairtrail/features/profile/presentation/profile_page.dart';
import 'package:fairtrail/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fakes.dart';

class FakePushService implements PushService {
  FakePushService({this.perm = PushPermission.notAsked, this.token = 'tok-1'});

  PushPermission perm;
  String? token;
  bool grant = true;
  int requests = 0;
  String? initialId;
  final opened = StreamController<String>.broadcast();
  final refreshes = StreamController<String>.broadcast();
  final foreground = StreamController<void>.broadcast();

  @override
  Future<PushPermission> permission() async => perm;
  @override
  Future<String?> requestAndGetToken() async {
    requests++;
    if (!grant) return null;
    perm = PushPermission.granted;
    return token;
  }

  @override
  Future<String?> currentToken() async => token;
  @override
  Stream<String> tokenRefreshes() => refreshes.stream;
  @override
  Stream<String> openedExpenseIds() => opened.stream;
  @override
  Future<String?> initialExpenseId() async => initialId;
  @override
  Stream<void> foregroundMessages() => foreground.stream;
}

class FakeDeviceTokenRepository implements DeviceTokenRepository {
  final registered = <String>[];
  final unregistered = <String>[];
  bool fail = false;

  @override
  Future<void> register(String token) async {
    if (fail) throw Exception('network');
    registered.add(token);
  }

  @override
  Future<void> unregister(String token) async => unregistered.add(token);
}

ProviderContainer _container(
  FakePushService push,
  FakeDeviceTokenRepository repo,
) {
  final c = ProviderContainer(
    overrides: [
      pushServiceProvider.overrideWithValue(push),
      deviceTokenRepositoryProvider.overrideWithValue(repo),
      authRepositoryProvider.overrideWithValue(
        FakeAuthRepository(userId: 'user-1'),
      ),
    ],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  test('unavailable service reports unavailable and never prompts', () async {
    final push = FakePushService(perm: PushPermission.unavailable);
    final c = _container(push, FakeDeviceTokenRepository());
    c.listen(notificationsControllerProvider, (_, _) {});
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(
      c.read(notificationsControllerProvider),
      NotificationsStatus.unavailable,
    );
    expect(push.requests, 0);
  });

  test('enable asks permission once, registers the token, turns on', () async {
    final push = FakePushService();
    final repo = FakeDeviceTokenRepository();
    final c = _container(push, repo);
    c.listen(notificationsControllerProvider, (_, _) {});
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(c.read(notificationsControllerProvider), NotificationsStatus.off);
    expect(push.requests, 0, reason: 'no prompt before the user asks');

    final ok = await c.read(notificationsControllerProvider.notifier).enable();
    expect(ok, isTrue);
    expect(c.read(notificationsControllerProvider), NotificationsStatus.on);
    expect(repo.registered, ['tok-1']);
  });

  test('denied permission is remembered and nothing is registered', () async {
    final push = FakePushService()..grant = false;
    final repo = FakeDeviceTokenRepository();
    final c = _container(push, repo);
    c.listen(notificationsControllerProvider, (_, _) {});
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(
      await c.read(notificationsControllerProvider.notifier).enable(),
      isFalse,
    );
    expect(c.read(notificationsControllerProvider), NotificationsStatus.denied);
    expect(repo.registered, isEmpty);
  });

  test('a failed registration leaves notifications off', () async {
    final repo = FakeDeviceTokenRepository()..fail = true;
    final c = _container(FakePushService(), repo);
    c.listen(notificationsControllerProvider, (_, _) {});
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(
      await c.read(notificationsControllerProvider.notifier).enable(),
      isFalse,
    );
    expect(c.read(notificationsControllerProvider), NotificationsStatus.off);
  });

  test(
    'already granted: token re-registered at start and on refresh',
    () async {
      final push = FakePushService(perm: PushPermission.granted);
      final repo = FakeDeviceTokenRepository();
      final c = _container(push, repo);
      c.listen(authUserIdProvider, (_, _) {});
      await c.read(authUserIdProvider.future);
      c.listen(notificationsControllerProvider, (_, _) {});
      await Future<void>.delayed(const Duration(milliseconds: 10));
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(c.read(notificationsControllerProvider), NotificationsStatus.on);
      expect(repo.registered, ['tok-1']);
      push.refreshes.add('tok-2');
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(repo.registered, ['tok-1', 'tok-2']);
    },
  );

  test('unregisterThisDevice removes the token and swallows errors', () async {
    final repo = FakeDeviceTokenRepository();
    final c = _container(FakePushService(perm: PushPermission.granted), repo);
    await c
        .read(notificationsControllerProvider.notifier)
        .unregisterThisDevice();
    expect(repo.unregistered, ['tok-1']);
  });

  testWidgets('banner: prompt only on Enable, then disappears', (tester) async {
    final push = FakePushService();
    final repo = FakeDeviceTokenRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          pushServiceProvider.overrideWithValue(push),
          deviceTokenRepositoryProvider.overrideWithValue(repo),
        ],
        child: const MaterialApp(home: Scaffold(body: NotificationsBanner())),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Enable notifications'), findsOneWidget);
    expect(push.requests, 0);
    await tester.tap(find.text('Enable notifications'));
    await tester.pumpAndSettle();
    // The reason comes first; Android is not asked yet.
    expect(find.text('Turn on notifications?'), findsOneWidget);
    expect(find.textContaining('never show amounts'), findsWidgets);
    expect(push.requests, 0);
    await tester.tap(find.widgetWithText(PillButton, 'Turn on'));
    await tester.pumpAndSettle();
    expect(find.text('Turn on notifications?'), findsNothing);
    expect(push.requests, 1);
    expect(repo.registered, ['tok-1']);
    expect(find.text('Enable notifications'), findsNothing);
  });

  testWidgets('pre-prompt: Not now never asks Android and keeps the banner', (
    tester,
  ) async {
    final push = FakePushService();
    final repo = FakeDeviceTokenRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          pushServiceProvider.overrideWithValue(push),
          deviceTokenRepositoryProvider.overrideWithValue(repo),
        ],
        child: const MaterialApp(home: Scaffold(body: NotificationsBanner())),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enable notifications'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(InfoSheetContent),
        matching: find.text('Not now'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Turn on notifications?'), findsNothing);
    expect(push.requests, 0);
    expect(repo.registered, isEmpty);
    expect(find.text('Enable notifications'), findsOneWidget);
  });

  testWidgets('profile Turn on: reason first, Android asked only on Turn on', (
    tester,
  ) async {
    final push = FakePushService();
    final repo = FakeDeviceTokenRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          pushServiceProvider.overrideWithValue(push),
          deviceTokenRepositoryProvider.overrideWithValue(repo),
          authRepositoryProvider.overrideWithValue(
            FakeAuthRepository(userId: 'user-1'),
          ),
          familyRepositoryProvider.overrideWithValue(FakeFamilyRepository()),
        ],
        child: const MaterialApp(home: ProfilePage()),
      ),
    );
    await tester.pumpAndSettle();

    // Not now: nothing is asked.
    await tester.tap(find.text('Turn on'));
    await tester.pumpAndSettle();
    expect(find.text('Turn on notifications?'), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byType(InfoSheetContent),
        matching: find.text('Not now'),
      ),
    );
    await tester.pumpAndSettle();
    expect(push.requests, 0);

    // Turn on: now Android is asked and the token is registered.
    await tester.tap(find.text('Turn on'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(PillButton, 'Turn on'));
    await tester.pumpAndSettle();
    expect(push.requests, 1);
    expect(repo.registered, ['tok-1']);
    expect(find.text('On'), findsOneWidget);
  });

  testWidgets('banner: hidden when unavailable; Not now hides it', (
    tester,
  ) async {
    Future<void> pump(PushService push) => tester.pumpWidget(
      ProviderScope(
        overrides: [
          pushServiceProvider.overrideWithValue(push),
          deviceTokenRepositoryProvider.overrideWithValue(
            FakeDeviceTokenRepository(),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: NotificationsBanner())),
      ),
    );
    await pump(FakePushService(perm: PushPermission.unavailable));
    await tester.pumpAndSettle();
    expect(find.text('Enable notifications'), findsNothing);

    await pump(FakePushService());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    expect(find.text('Enable notifications'), findsNothing);
  });

  testWidgets(
    'tapping a notification opens that expense once the family loads',
    (tester) async {
      final push = FakePushService(perm: PushPermission.granted)
        ..initialId = 'exp-9';
      final fam = FakeFamilyRepository(family: null);
      final ledger = FakeLedgerRepository();
      tester.view.physicalSize = const Size(800, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      late WidgetRef capturedRef;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            pushServiceProvider.overrideWithValue(push),
            deviceTokenRepositoryProvider.overrideWithValue(
              FakeDeviceTokenRepository(),
            ),
            authRepositoryProvider.overrideWithValue(
              FakeAuthRepository(userId: 'user-1'),
            ),
            familyRepositoryProvider.overrideWithValue(fam),
            ledgerRepositoryProvider.overrideWithValue(ledger),
          ],
          child: Consumer(
            builder: (context, ref, _) {
              capturedRef = ref;
              return const FairtrailApp();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      // No family yet: the user is on family setup, the tap is held.
      final router = capturedRef.read(routerProvider);
      expect(router.state.uri.path, AppRoutes.familySetup);

      // Family appears (e.g. after joining): the held tap now opens the expense.
      await fam.createFamily(splitA: 50, childNames: ['Ava']);
      capturedRef.invalidate(familyProvider);
      await tester.pumpAndSettle();
      expect(router.state.uri.path, AppRoutes.expenseDetail('exp-9'));
    },
  );

  testWidgets('foreground push refreshes the ledger', (tester) async {
    final push = FakePushService(perm: PushPermission.granted);
    var loads = 0;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          pushServiceProvider.overrideWithValue(push),
          ledgerStateProvider.overrideWith((ref) async {
            loads++;
            return throw UnimplementedError();
          }),
        ],
        child: Consumer(
          builder: (context, ref, _) {
            ref.watch(notificationOpenerProvider);
            ref.listen(ledgerStateProvider, (_, _) {});
            return const SizedBox();
          },
        ),
      ),
    );
    await tester.pump();
    final before = loads;
    push.foreground.add(null);
    await tester.pump();
    await tester.pump();
    expect(loads, greaterThan(before));
  });
}
