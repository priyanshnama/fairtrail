import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/routing/app_router.dart';
import '../../../core/supabase/supabase_providers.dart';
import '../../auth/application/auth_providers.dart';
import '../../expenses/application/expense_providers.dart';
import '../../family/application/family_providers.dart';
import '../data/device_token_repository.dart';
import '../data/push_service.dart';

final pushServiceProvider = Provider<PushService>(
  (ref) => const NoopPushService(),
);

final deviceTokenRepositoryProvider = Provider<DeviceTokenRepository>(
  (ref) => SupabaseDeviceTokenRepository(ref.watch(supabaseClientProvider)),
);

enum NotificationsStatus { checking, unavailable, off, on, denied }

class NotificationsController extends Notifier<NotificationsStatus> {
  @override
  NotificationsStatus build() {
    final push = ref.watch(pushServiceProvider);
    final refreshes = push.tokenRefreshes().listen((t) => _register(t));
    ref.onDispose(refreshes.cancel);
    // Signing in (or in as someone else) on a phone that already allows push:
    // claim the token for this user.
    ref.listen(authUserIdProvider, (_, next) {
      if (next.value != null && state == NotificationsStatus.on) {
        unawaited(_registerCurrent());
      }
    });
    unawaited(_init(push));
    return NotificationsStatus.checking;
  }

  Future<void> _init(PushService push) async {
    final p = await push.permission();
    state = switch (p) {
      PushPermission.unavailable => NotificationsStatus.unavailable,
      PushPermission.notAsked => NotificationsStatus.off,
      PushPermission.denied => NotificationsStatus.denied,
      PushPermission.granted => NotificationsStatus.on,
    };
    // Already allowed: keep the server's copy of the token fresh.
    if (p == PushPermission.granted &&
        ref.read(authUserIdProvider).value != null) {
      await _registerCurrent();
    }
  }

  Future<void> _registerCurrent() async {
    final token = await ref.read(pushServiceProvider).currentToken();
    if (token != null) await _register(token);
  }

  Future<bool> _register(String token) async {
    try {
      await ref.read(deviceTokenRepositoryProvider).register(token);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Asks for permission and registers the token. Returns false if it failed.
  Future<bool> enable() async {
    final token = await ref.read(pushServiceProvider).requestAndGetToken();
    if (token == null) {
      state = NotificationsStatus.denied;
      return false;
    }
    final ok = await _register(token);
    state = ok ? NotificationsStatus.on : NotificationsStatus.off;
    return ok;
  }

  /// Stops this phone receiving the signed-in user's pushes. Best effort: a
  /// failure must never block signing out.
  Future<void> unregisterThisDevice() async {
    try {
      final token = await ref.read(pushServiceProvider).currentToken();
      if (token != null) {
        await ref.read(deviceTokenRepositoryProvider).unregister(token);
      }
    } catch (_) {}
  }
}

final notificationsControllerProvider =
    NotifierProvider<NotificationsController, NotificationsStatus>(
      NotificationsController.new,
    );

/// Opens the expense a tapped notification is about, once the user is signed
/// in and their family has loaded. Also refreshes the ledger when a push
/// arrives while the app is open. Watch once from the app root.
final notificationOpenerProvider = Provider<void>((ref) {
  final push = ref.watch(pushServiceProvider);
  String? pending;

  void tryOpen() {
    final id = pending;
    if (id == null || ref.read(familyProvider).value == null) return;
    pending = null;
    final router = ref.read(routerProvider);
    router.go(AppRoutes.home);
    unawaited(router.push(AppRoutes.expenseDetail(id)));
  }

  void onTapped(String id) {
    pending = id;
    tryOpen();
  }

  final subs = [
    push.openedExpenseIds().listen(onTapped),
    push.foregroundMessages().listen(
      (_) => ref.invalidate(ledgerStateProvider),
    ),
  ];
  ref.onDispose(() {
    for (final s in subs) {
      s.cancel();
    }
  });
  push.initialExpenseId().then((id) {
    if (id != null) onTapped(id);
  });
  ref.listen(familyProvider, (_, _) => tryOpen());
});
