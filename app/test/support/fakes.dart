import 'dart:async';

import 'package:fairtrail/domain/models/family.dart';
import 'package:fairtrail/features/auth/data/auth_repository.dart';
import 'package:fairtrail/features/family/data/family_repository.dart';

class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({this._userId});

  String? _userId;
  final _changes = StreamController<String?>.broadcast();

  final signInCalls = <({String email, String password})>[];
  final signUpCalls = <({String email, String password, String name})>[];
  AuthFailure? failWith;
  SignUpResult signUpResult = SignUpResult.signedIn;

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
  Future<void> signIn({required String email, required String password}) async {
    signInCalls.add((email: email, password: password));
    if (failWith != null) throw failWith!;
    _set('user-1');
  }

  @override
  Future<SignUpResult> signUp({
    required String email,
    required String password,
    required String displayName,
  }) async {
    signUpCalls.add((email: email, password: password, name: displayName));
    if (failWith != null) throw failWith!;
    if (signUpResult == SignUpResult.signedIn) _set('user-1');
    return signUpResult;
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
      members: const [
        FamilyMember(userId: 'user-1', role: ParentRole.parentA),
      ],
    );
  }
}
