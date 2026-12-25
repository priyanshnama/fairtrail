import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';

import '../../../core/firebase/firebase_bootstrap.dart';

enum PushPermission { unavailable, notAsked, granted, denied }

/// The phone-side push transport. FCM only delivers messages here; no ledger
/// data is stored in Firebase.
abstract class PushService {
  Future<PushPermission> permission();

  /// Asks the user for permission (if needed) and returns the device token,
  /// or null if they said no.
  Future<String?> requestAndGetToken();

  /// The current token when permission is already granted.
  Future<String?> currentToken();

  Stream<String> tokenRefreshes();

  /// Expense id of a notification tapped while the app was in the background.
  Stream<String> openedExpenseIds();

  /// Expense id of the notification that launched the app from closed.
  Future<String?> initialExpenseId();

  /// Fires when a push arrives while the app is open.
  Stream<void> foregroundMessages();
}

/// Used when push is not configured (no Firebase config) and in tests.
class NoopPushService implements PushService {
  const NoopPushService();

  @override
  Future<PushPermission> permission() async => PushPermission.unavailable;
  @override
  Future<String?> requestAndGetToken() async => null;
  @override
  Future<String?> currentToken() async => null;
  @override
  Stream<String> tokenRefreshes() => const Stream.empty();
  @override
  Stream<String> openedExpenseIds() => const Stream.empty();
  @override
  Future<String?> initialExpenseId() async => null;
  @override
  Stream<void> foregroundMessages() => const Stream.empty();
}

// getToken/onTokenRefresh are flagged deprecated in favour of a newer API that
// is not in the Android implementation yet; they are the working ones today.
// ignore_for_file: deprecated_member_use
class FcmPushService implements PushService {
  FcmPushService._(this._fcm);

  final FirebaseMessaging _fcm;

  /// Returns [NoopPushService] when Firebase is unavailable (the app was built
  /// without `google-services.json`), so the app still runs.
  static Future<PushService> tryCreate() async {
    if (!await initializeFirebaseOnce()) return const NoopPushService();
    try {
      return FcmPushService._(FirebaseMessaging.instance);
    } catch (_) {
      return const NoopPushService();
    }
  }

  static String? _expenseId(RemoteMessage? m) {
    final id = m?.data['expense_id'];
    return id is String && id.isNotEmpty ? id : null;
  }

  @override
  Future<PushPermission> permission() async {
    final s = await _fcm.getNotificationSettings();
    return switch (s.authorizationStatus) {
      AuthorizationStatus.authorized ||
      AuthorizationStatus.provisional => PushPermission.granted,
      AuthorizationStatus.denied ||
      AuthorizationStatus.deniedPermanently => PushPermission.denied,
      AuthorizationStatus.notDetermined => PushPermission.notAsked,
    };
  }

  @override
  Future<String?> requestAndGetToken() async {
    final s = await _fcm.requestPermission();
    final ok =
        s.authorizationStatus == AuthorizationStatus.authorized ||
        s.authorizationStatus == AuthorizationStatus.provisional;
    return ok ? _fcm.getToken() : null;
  }

  @override
  Future<String?> currentToken() => _fcm.getToken();

  @override
  Stream<String> tokenRefreshes() => _fcm.onTokenRefresh;

  @override
  Stream<String> openedExpenseIds() => FirebaseMessaging.onMessageOpenedApp
      .map(_expenseId)
      .where((id) => id != null)
      .cast<String>();

  @override
  Future<String?> initialExpenseId() async =>
      _expenseId(await _fcm.getInitialMessage());

  @override
  Stream<void> foregroundMessages() => FirebaseMessaging.onMessage.map((_) {});
}
