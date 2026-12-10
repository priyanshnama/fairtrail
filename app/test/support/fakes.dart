import 'dart:async';

import 'package:fairtrail/domain/models/family.dart';
import 'package:fairtrail/features/auth/data/auth_repository.dart';
import 'package:fairtrail/features/family/data/family_repository.dart';

class FakeAuthRepository implements AuthRepository {
  // A private field cannot be a named initializing formal.
  // ignore: prefer_initializing_formals
  FakeAuthRepository({String? userId}) : _userId = userId;

  String? _userId;
  final _changes = StreamController<String?>.broadcast();

  int googleCalls = 0;
  AuthFailure? failWith;

  /// When true, simulates the user dismissing the Google account picker.
  bool cancel = false;

  @override
  Stream<String?> userIdChanges() async* {
    yield _userId;
    yield* _changes.stream;
  }

  void _set(String? id) {
    _userId = id;
    _changes.add(id);
  }

  @override
  Future<void> signInWithGoogle() async {
    googleCalls++;
    if (failWith != null) throw failWith!;
    if (cancel) return;
    _set('user-1');
  }

  @override
  Future<void> signOut() async => _set(null);
}

class FakeFamilyRepository implements FamilyRepository {
  FakeFamilyRepository({this.family});

  Family? family;
  bool failCreate = false;
  final createCalls = <({int splitA, List<String> names})>[];

  @override
  Future<Family?> fetchMyFamily() async => family;

  @override
  Future<Family> createFamily({
    required int splitA,
    required List<String> childNames,
  }) async {
    createCalls.add((splitA: splitA, names: childNames));
    if (failCreate) throw Exception('network');
    return family = Family(
      id: 'fam-1',
      defaultSplitA: splitA,
      children: [
        for (var i = 0; i < childNames.length; i++)
          Child(id: 'c$i', name: childNames[i]),
      ],
      members: const [FamilyMember(userId: 'user-1', role: ParentRole.parentA)],
    );
  }
}
