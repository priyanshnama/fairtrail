import 'dart:async';

import 'package:fairtrail/features/account/data/account_repository.dart';

import 'fakes.dart';

/// Stands in for the `delete-account` server function.
class FakeAccountRepository implements AccountRepository {
  int deleteCalls = 0;

  /// What the server would answer for `family_erased`.
  bool familyErased = true;

  /// When set, [deleteAccount] throws this instead of deleting.
  Object? failWith;

  /// When set, [deleteAccount] waits for it, so a test can see the busy state.
  Completer<void>? hold;

  @override
  Future<bool> deleteAccount() async {
    deleteCalls++;
    if (hold != null) await hold!.future;
    if (failWith != null) throw failWith!;
    return familyErased;
  }
}

/// Signing out fails, as it can once the server session is already gone.
class SignOutFailsAuthRepository extends FakeAuthRepository {
  SignOutFailsAuthRepository({super.userId});

  int signOutCalls = 0;

  @override
  Future<void> signOut() async {
    signOutCalls++;
    throw Exception('session_not_found');
  }
}
