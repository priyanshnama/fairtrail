import 'dart:async';

import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

/// Where uncaught errors are sent. Reports carry the error and its stack
/// trace only: no user id, name, email or amount is ever attached.
abstract class CrashReporter {
  /// An error caught by the Flutter framework (build, layout, gestures).
  Future<void> recordFlutterError(FlutterErrorDetails details);

  /// Any other error. [fatal] marks one that nothing caught.
  Future<void> recordError(Object error, StackTrace stack, {bool fatal});
}

/// Used when Firebase is not configured (no `google-services.json`) and in
/// tests.
class NoopCrashReporter implements CrashReporter {
  const NoopCrashReporter();

  @override
  Future<void> recordFlutterError(FlutterErrorDetails details) async {}

  @override
  Future<void> recordError(
    Object error,
    StackTrace stack, {
    bool fatal = false,
  }) async {}
}

/// Sends reports to Firebase Crashlytics. A failure to send is swallowed:
/// reporting a crash must never cause another one.
class CrashlyticsCrashReporter implements CrashReporter {
  CrashlyticsCrashReporter(this._crashlytics);

  final FirebaseCrashlytics _crashlytics;

  @override
  Future<void> recordFlutterError(FlutterErrorDetails details) {
    // Not `FirebaseCrashlytics.recordFlutterError`: that prints the error
    // again and attaches the framework's "information" lines, which describe
    // the widgets involved and can include the text they show.
    return _send(
      details.exceptionAsString(),
      details.stack,
      reason: details.context
          ?.toStringDeep(minLevel: DiagnosticLevel.info)
          .trim(),
      // Silent errors are ones the framework recovered from by itself.
      fatal: !details.silent,
    );
  }

  @override
  Future<void> recordError(
    Object error,
    StackTrace stack, {
    bool fatal = false,
  }) => _send(error, stack, fatal: fatal);

  Future<void> _send(
    Object error,
    StackTrace? stack, {
    String? reason,
    required bool fatal,
  }) async {
    try {
      await _crashlytics.recordError(
        error,
        stack,
        reason: reason,
        printDetails: false,
        fatal: fatal,
      );
    } catch (_) {}
  }
}

/// Picks the reporter for this run: Crashlytics when Firebase is available,
/// the no-op otherwise (or when Crashlytics cannot start, so that a reporting
/// problem never stops the app from launching).
///
/// [collectionEnabled] turns sending on or off; it is off in debug builds.
Future<CrashReporter> startCrashReporter({
  required bool firebaseAvailable,
  required bool collectionEnabled,
}) async {
  if (!firebaseAvailable) return const NoopCrashReporter();
  try {
    final crashlytics = FirebaseCrashlytics.instance;
    await crashlytics.setCrashlyticsCollectionEnabled(collectionEnabled);
    return CrashlyticsCrashReporter(crashlytics);
  } catch (_) {
    return const NoopCrashReporter();
  }
}

/// Routes every uncaught error to [reporter].
///
/// Framework errors still go to the handler that was installed before (by
/// default the one that prints them), and uncaught asynchronous errors are
/// still printed in debug builds, so nothing disappears during development.
void installCrashHandlers(CrashReporter reporter) {
  final previous = FlutterError.onError;
  FlutterError.onError = (details) {
    (previous ?? FlutterError.presentError)(details);
    unawaited(reporter.recordFlutterError(details));
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    if (kDebugMode) {
      FlutterError.presentError(
        FlutterErrorDetails(exception: error, stack: stack),
      );
    }
    unawaited(reporter.recordError(error, stack, fatal: true));
    return true;
  };
}
