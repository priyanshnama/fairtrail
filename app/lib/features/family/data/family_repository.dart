import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../domain/models/family.dart';

abstract class FamilyRepository {
  /// The signed-in user's family, or null if they have not set one up.
  Future<Family?> fetchMyFamily();

  /// Creates a family with the caller as parent A.
  /// [splitA] is the percent the caller bears by default.
  Future<Family> createFamily({
    required int splitA,
    required List<String> childNames,
  });

  /// Adds a child. The server refuses it for a free family
  /// (`plan_limit_children`); callers check the plan first.
  Future<void> addChild({required String familyId, required String name});
}

class SupabaseFamilyRepository implements FamilyRepository {
  SupabaseFamilyRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<Family?> fetchMyFamily() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return null;

    final memberships = await _client
        .from('family_members')
        .select('family_id')
        .eq('user_id', userId)
        .limit(1);
    if (memberships.isEmpty) return null;

    return _load(memberships.first['family_id'] as String);
  }

  @override
  Future<Family> createFamily({
    required int splitA,
    required List<String> childNames,
  }) async {
    final id = await _client.rpc<String>(
      'create_family',
      params: {'split_a': splitA, 'child_names': childNames},
    );
    return _load(id);
  }

  @override
  Future<void> addChild({
    required String familyId,
    required String name,
  }) async {
    await _client.from('children').insert({
      'family_id': familyId,
      'name': name.trim(),
    });
  }

  Future<Family> _load(String familyId) async {
    final row = await _client
        .from('families')
        .select(
          'id, default_split_a, children(id, name, created_at), family_members(user_id, role)',
        )
        .eq('id', familyId)
        .order('created_at', referencedTable: 'children')
        .single();

    return Family(
      id: row['id'] as String,
      defaultSplitA: (row['default_split_a'] as num).toInt(),
      children: [
        for (final c in row['children'] as List)
          Child(id: c['id'] as String, name: c['name'] as String),
      ],
      members: [
        for (final m in row['family_members'] as List)
          FamilyMember(
            userId: m['user_id'] as String,
            role: ParentRole.fromWire(m['role'] as String),
          ),
      ],
    );
  }
}
