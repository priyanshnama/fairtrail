import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:fairtrail/domain/events/event_type.dart';
import 'package:fairtrail/domain/events/ledger_event.dart';
import 'package:fairtrail/domain/models/family.dart';
import 'package:fairtrail/features/auth/data/auth_repository.dart';
import 'package:fairtrail/features/expenses/data/ledger_repository.dart';
import 'package:fairtrail/features/expenses/data/receipt_image.dart';
import 'package:fairtrail/features/family/data/family_repository.dart';
import 'package:fairtrail/features/invite/data/invite_repository.dart';
import 'package:fairtrail/features/invite/data/share_service.dart';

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

/// A valid 1x1 PNG so `Image.memory` can decode it in widget tests.
final tinyPng = Uint8List.fromList(
  base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
  ),
);

class FakeReceiptPicker implements ReceiptPicker {
  /// What the picker returns. Null simulates the user cancelling.
  ReceiptImage? result = ReceiptImage(bytes: tinyPng, extension: 'png');
  final requested = <ReceiptSource>[];

  @override
  Future<ReceiptImage?> pick(ReceiptSource source) async {
    requested.add(source);
    return result;
  }
}

class FakeLedgerRepository implements LedgerRepository {
  final events = <LedgerEvent>[];
  bool failAdd = false;

  /// The receipt passed to the last [addExpense], if any.
  ReceiptImage? lastReceipt;

  @override
  Future<List<LedgerEvent>> fetchEvents(String familyId) async =>
      List.of(events);

  @override
  Future<void> addExpense({
    required String familyId,
    required String actorId,
    required String payload,
    ReceiptImage? receipt,
  }) => appendEvent(
    familyId: familyId,
    actorId: actorId,
    type: EventType.expenseCreated,
    refEventId: null,
    payload: payload,
    receipt: receipt,
  );

  @override
  Future<void> appendEvent({
    required String familyId,
    required String actorId,
    required EventType type,
    required String? refEventId,
    required String payload,
    ReceiptImage? receipt,
  }) async {
    if (failAdd) throw Exception('network');
    lastReceipt = receipt;
    final n = events.length + 1;
    events.add(
      LedgerEvent(
        id: 'event-$n',
        familyId: familyId,
        seq: n,
        type: type,
        actorId: actorId,
        refEventId: refEventId,
        createdAt: DateTime.utc(2026, 12, 10, 8, n),
        payload: payload,
        prevHash: '0' * 64,
        hash: 'hash-$n',
        receiptPath: receipt == null
            ? null
            : '$familyId/$n.${receipt.extension}',
      ),
    );
  }

  @override
  Future<String> receiptUrl(String path) async =>
      'https://example.invalid/$path';
}

class FakeShareService implements ShareService {
  final shared = <String>[];

  @override
  Future<void> shareText(String text) async => shared.add(text);
}

class FakeInviteRepository implements InviteRepository {
  FakeInviteRepository(this._families);

  final FakeFamilyRepository _families;
  Invite? open;
  int created = 0;
  InviteFailure? acceptFails;
  final accepted = <String>[];

  static const token = 'a1b2c3d4e5f60718293a4b5c6d7e8f901234';

  @override
  Future<Invite?> fetchOpenInvite(String familyId) async => open;

  @override
  Future<Invite> createInvite(String familyId) async {
    created++;
    return open = Invite(token: token, expiresAt: DateTime.utc(2026, 12, 17));
  }

  @override
  Future<void> acceptInvite(String token) async {
    if (acceptFails != null) throw acceptFails!;
    accepted.add(token);
    // Joining makes the other parent's family appear for this user.
    _families.family = const Family(
      id: 'fam-9',
      defaultSplitA: 60,
      children: [Child(id: 'c0', name: 'Ava')],
      members: [
        FamilyMember(userId: 'someone-else', role: ParentRole.parentA),
        FamilyMember(userId: 'user-1', role: ParentRole.parentB),
      ],
    );
  }
}
