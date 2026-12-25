import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

Future<bool>? _available;

/// Initialises Firebase at most once and says whether it is available.
///
/// Firebase is only used to deliver push messages and to collect crash
/// reports; no ledger data is stored there. The answer is false when the app
/// was built without `google-services.json` (initialising throws), so callers
/// fall back to their no-op implementations and the app still runs.
///
/// Later calls return the first answer; [initialize] is only for tests.
Future<bool> initializeFirebaseOnce({
  @visibleForTesting Future<void> Function()? initialize,
}) => _available ??= _initialize(initialize ?? Firebase.initializeApp);

Future<bool> _initialize(Future<void> Function() initialize) async {
  try {
    await initialize();
    return true;
  } catch (_) {
    return false;
  }
}

@visibleForTesting
void resetFirebaseBootstrapForTest() => _available = null;
