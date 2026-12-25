import 'dart:ui';

import 'package:fairtrail/core/crash/crash_reporter.dart';
import 'package:fairtrail/core/firebase/firebase_bootstrap.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

class RecordingCrashReporter implements CrashReporter {
  final flutterErrors = <FlutterErrorDetails>[];
  final errors = <({Object error, StackTrace stack, bool fatal})>[];

  @override
  Future<void> recordFlutterError(FlutterErrorDetails details) async {
    flutterErrors.add(details);
  }

  @override
  Future<void> recordError(
    Object error,
    StackTrace stack, {
    bool fatal = false,
  }) async {
    errors.add((error: error, stack: stack, fatal: fatal));
  }
}

void main() {
  group('installCrashHandlers', () {
    late FlutterExceptionHandler? originalOnError;
    late FlutterExceptionHandler originalPresentError;
    late ErrorCallback? originalPlatformOnError;
    late List<FlutterErrorDetails> presented;

    setUp(() {
      originalOnError = FlutterError.onError;
      originalPresentError = FlutterError.presentError;
      originalPlatformOnError = PlatformDispatcher.instance.onError;
      // Keep the test output quiet and see what would have been printed.
      presented = [];
      FlutterError.onError = presented.add;
      FlutterError.presentError = presented.add;
    });

    tearDown(() {
      FlutterError.onError = originalOnError;
      FlutterError.presentError = originalPresentError;
      PlatformDispatcher.instance.onError = originalPlatformOnError;
    });

    test('a Flutter framework error reaches the reporter and is still '
        'handed to the handler that was there before', () {
      final reporter = RecordingCrashReporter();
      installCrashHandlers(reporter);

      final details = FlutterErrorDetails(
        exception: StateError('boom'),
        stack: StackTrace.current,
      );
      FlutterError.reportError(details);

      expect(reporter.flutterErrors, [details]);
      expect(reporter.errors, isEmpty);
      expect(presented, [details]);
    });

    test('with no earlier handler the error is still printed', () {
      FlutterError.onError = null;
      final reporter = RecordingCrashReporter();
      installCrashHandlers(reporter);

      final details = FlutterErrorDetails(exception: StateError('boom'));
      FlutterError.reportError(details);

      expect(reporter.flutterErrors, [details]);
      expect(presented, [details]);
    });

    test('an uncaught asynchronous error reaches the reporter as fatal '
        'and is marked handled', () {
      final reporter = RecordingCrashReporter();
      installCrashHandlers(reporter);

      final error = StateError('async boom');
      final stack = StackTrace.current;
      final handled = PlatformDispatcher.instance.onError!(error, stack);

      expect(handled, isTrue);
      expect(reporter.errors, hasLength(1));
      expect(reporter.errors.single.error, same(error));
      expect(reporter.errors.single.stack, same(stack));
      expect(reporter.errors.single.fatal, isTrue);
      expect(reporter.flutterErrors, isEmpty);
      // Tests run in debug mode, where the error is also printed.
      expect(presented.single.exception, same(error));
    });
  });

  group('NoopCrashReporter', () {
    test('does nothing and never throws', () async {
      const reporter = NoopCrashReporter();

      await reporter.recordFlutterError(
        FlutterErrorDetails(exception: StateError('boom')),
      );
      await reporter.recordError(StateError('boom'), StackTrace.empty);
      await reporter.recordError(
        StateError('boom'),
        StackTrace.current,
        fatal: true,
      );
    });
  });

  group('startCrashReporter', () {
    test('uses the no-op reporter when Firebase is unavailable', () async {
      final reporter = await startCrashReporter(
        firebaseAvailable: false,
        collectionEnabled: true,
      );

      expect(reporter, isA<NoopCrashReporter>());
    });

    test('falls back to the no-op reporter when Crashlytics cannot start, '
        'instead of stopping the app from launching', () async {
      // No Firebase app exists in a unit test, so Crashlytics cannot start.
      final reporter = await startCrashReporter(
        firebaseAvailable: true,
        collectionEnabled: true,
      );

      expect(reporter, isA<NoopCrashReporter>());
    });
  });

  group('initializeFirebaseOnce', () {
    tearDown(resetFirebaseBootstrapForTest);

    test('reports Firebase as available and initialises only once', () async {
      var calls = 0;
      Future<void> initialize() async => calls++;

      expect(await initializeFirebaseOnce(initialize: initialize), isTrue);
      expect(await initializeFirebaseOnce(initialize: initialize), isTrue);
      expect(calls, 1);
    });

    test('reports Firebase as unavailable when initialising throws, as it '
        'does in a build without google-services.json', () async {
      var calls = 0;
      Future<void> initialize() async {
        calls++;
        throw StateError('no Firebase options');
      }

      expect(await initializeFirebaseOnce(initialize: initialize), isFalse);
      expect(await initializeFirebaseOnce(initialize: initialize), isFalse);
      expect(calls, 1);
    });
  });
}
