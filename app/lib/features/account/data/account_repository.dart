import 'package:supabase_flutter/supabase_flutter.dart';

/// Deletes the signed-in user's account. The server does all of it (the
/// `delete-account` function); the app never deletes rows itself.
abstract class AccountRepository {
  /// Returns true when the user was the only parent, so the whole family was
  /// erased with the account. Throws if the account was not deleted.
  Future<bool> deleteAccount();
}

class SupabaseAccountRepository implements AccountRepository {
  SupabaseAccountRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<bool> deleteAccount() async {
    // A refusal or a server failure arrives as a FunctionException.
    final FunctionResponse res;
    try {
      res = await _client.functions.invoke(
        'delete-account',
        body: {'confirm': 'DELETE'},
      );
    } on FunctionException catch (e) {
      // 401 means the server no longer knows this sign-in. That is what a
      // retry sees when an earlier attempt did delete the account but its
      // answer was lost, so treat it as done: the page then signs out.
      if (e.status == 401) return false;
      rethrow;
    }
    final data = res.data;
    if (data is! Map || data['deleted'] != true) {
      throw StateError('delete-account did not confirm the deletion');
    }
    return data['family_erased'] == true;
  }
}
