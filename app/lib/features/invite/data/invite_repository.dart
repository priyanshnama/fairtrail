import 'package:supabase_flutter/supabase_flutter.dart';

/// An invite for the other parent to join. [token] is the secret in the link.
class Invite {
  const Invite({required this.token, required this.expiresAt});
  final String token;
  final DateTime expiresAt;
}

/// A message safe to show to the user.
class InviteFailure implements Exception {
  const InviteFailure(this.message);
  final String message;

  @override
  String toString() => message;
}

abstract class InviteRepository {
  /// The newest invite for the family that is still unused and unexpired.
  Future<Invite?> fetchOpenInvite(String familyId);

  Future<Invite> createInvite(String familyId);

  /// Joins the family the invite belongs to. Throws [InviteFailure].
  Future<void> acceptInvite(String token);
}

class SupabaseInviteRepository implements InviteRepository {
  SupabaseInviteRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<Invite?> fetchOpenInvite(String familyId) async {
    final rows = await _client
        .from('invites')
        .select('token, expires_at')
        .eq('family_id', familyId)
        .isFilter('accepted_at', null)
        .gt('expires_at', DateTime.now().toUtc().toIso8601String())
        .order('created_at', ascending: false)
        .limit(1);
    return rows.isEmpty ? null : _fromRow(rows.first);
  }

  @override
  Future<Invite> createInvite(String familyId) async {
    final userId = _client.auth.currentUser!.id;
    final row = await _client
        .from('invites')
        .insert({'family_id': familyId, 'created_by': userId})
        .select('token, expires_at')
        .single();
    return _fromRow(row);
  }

  @override
  Future<void> acceptInvite(String token) async {
    try {
      await _client.rpc<dynamic>(
        'accept_invite',
        params: {'invite_token': token},
      );
    } on PostgrestException catch (e) {
      throw InviteFailure(_friendly(e.message));
    }
  }

  Invite _fromRow(Map<String, dynamic> r) => Invite(
    token: r['token'] as String,
    expiresAt: DateTime.parse(r['expires_at'] as String).toUtc(),
  );

  String _friendly(String message) {
    final m = message.toLowerCase();
    if (m.contains('already belong')) {
      return 'You are already in a family, so you cannot join another.';
    }
    if (m.contains('two parents')) {
      return 'That family already has two parents.';
    }
    return 'This invite is invalid, expired or already used. '
        'Ask the other parent for a new one.';
  }
}
