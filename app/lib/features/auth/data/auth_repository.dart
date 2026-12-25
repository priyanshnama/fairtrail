import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/app_config.dart';

/// A message safe to show to the user.
class AuthFailure implements Exception {
  const AuthFailure(this.message);
  final String message;

  @override
  String toString() => message;
}

abstract class AuthRepository {
  /// Emits the signed-in user's id (or null), starting with the current value.
  Stream<String?> userIdChanges();

  /// Signs in with a Google account. Returns normally, without signing in, if
  /// the user dismisses the account picker. Throws [AuthFailure] on errors.
  Future<void> signInWithGoogle();

  Future<void> signOut();
}

class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository(this._client);

  final SupabaseClient _client;
  Future<void>? _googleReady;

  Future<void> _initGoogle() => _googleReady ??= GoogleSignIn.instance
      .initialize(serverClientId: AppConfig.googleWebClientId);

  @override
  Stream<String?> userIdChanges() async* {
    yield _client.auth.currentUser?.id;
    yield* _client.auth.onAuthStateChange
        .map((state) => state.session?.user.id)
        .distinct();
  }

  @override
  Future<void> signInWithGoogle() async {
    try {
      if (kIsWeb) {
        // The browser flow redirects away; the session arrives on return.
        await _client.auth.signInWithOAuth(OAuthProvider.google);
        return;
      }
      await _initGoogle();
      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) {
        throw const AuthFailure(
          'Google did not return an ID token. Try again.',
        );
      }
      await _client.auth.signInWithIdToken(
        provider: OAuthProvider.google,
        idToken: idToken,
      );
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return;
      throw const AuthFailure('Google sign-in failed. Please try again.');
    } on AuthException catch (e) {
      throw AuthFailure(e.message);
    }
  }

  @override
  Future<void> signOut() async {
    if (!kIsWeb) {
      // Best effort: a Google hiccup must never leave the user signed in to
      // Fairtrail (above all right after they deleted their account).
      try {
        await _initGoogle();
        await GoogleSignIn.instance.signOut();
      } catch (_) {}
    }
    await _client.auth.signOut();
  }
}
