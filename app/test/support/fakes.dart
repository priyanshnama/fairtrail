import 'package:fairtrail/domain/events/event_type.dart';
import 'package:fairtrail/domain/events/hash_chain.dart';
import 'package:fairtrail/domain/events/ledger_event.dart';
import 'package:fairtrail/domain/models/family_plan.dart';
import 'package:fairtrail/domain/models/record_certificate.dart';
import 'package:fairtrail/features/export/data/certificate_repository.dart';
import 'package:fairtrail/features/billing/data/family_plan_repository.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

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

  final addedChildren = <String>[];

  @override
  Future<void> addChild({
    required String familyId,
    required String name,
  }) async {
    addedChildren.add(name);
    family = Family(
      id: family!.id,
      defaultSplitA: family!.defaultSplitA,
      children: [
        ...family!.children,
        Child(id: 'c${family!.children.length}', name: name),
      ],
      members: family!.members,
    );
  }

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

  /// When set, appends throw this text (for example `plan_limit_receipts`).
  String? failWith;

  /// The receipt passed to the last [addExpense], if any.
  ReceiptImage? lastReceipt;

  /// How many times an append was attempted, whether it failed or not.
  int appendCalls = 0;

  /// Runs at the start of every append, before it fails or succeeds. Lets a
  /// test change what the server would answer next (for example the plan).
  void Function()? onAppend;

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
    appendCalls++;
    onAppend?.call();
    if (failWith != null) throw Exception(failWith);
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

/// Plan answers for tests. Defaults to a free family with nothing used.
class FakeFamilyPlanRepository implements FamilyPlanRepository {
  FakeFamilyPlanRepository({this.plan = FamilyPlan.free});

  FamilyPlan plan;
  bool verifyResult = true;
  final verified = <String>[];
  int trialStarts = 0;

  /// How many times [fetch] was called.
  int fetchCount = 0;

  /// While set, [fetch] throws this (a failed plan lookup).
  Object? failWith;

  /// While set, [fetch] waits for it to complete before answering.
  Completer<void>? gate;

  @override
  Future<FamilyPlan> fetch(String familyId) async {
    fetchCount++;
    await gate?.future;
    if (failWith != null) throw failWith!;
    return plan;
  }

  @override
  Future<FamilyPlan> startTrial(String familyId) async {
    if (!plan.canStartTrial) throw Exception('trial_already_used');
    trialStarts++;
    return plan = FamilyPlan(
      tier: PlanTier.trial,
      receiptsUsed: plan.receiptsUsed,
      receiptsLimit: plan.receiptsLimit,
      resetsAt: plan.resetsAt,
      children: plan.children,
      childrenLimit: plan.childrenLimit,
      canStartTrial: false,
      trialEndsAt: DateTime.now().toUtc().add(const Duration(days: 7)),
    );
  }

  @override
  Future<bool> verifyPurchase(String familyId, String purchaseToken) async {
    verified.add(purchaseToken);
    if (verifyResult) {
      plan = FamilyPlan(
        tier: PlanTier.pro,
        receiptsUsed: plan.receiptsUsed,
        receiptsLimit: plan.receiptsLimit,
        resetsAt: plan.resetsAt,
        children: plan.children,
        childrenLimit: plan.childrenLimit,
        canStartTrial: plan.canStartTrial,
        proUntil: DateTime.now().toUtc().add(const Duration(days: 365)),
      );
    }
    return verifyResult;
  }
}

/// An active Pro family, for tests of paid features.
const proPlan = FamilyPlan(
  tier: PlanTier.pro,
  receiptsUsed: 0,
  receiptsLimit: 5,
  resetsAt: null,
  children: 1,
  childrenLimit: 1,
  canStartTrial: true,
);

/// Builds a valid hash chain of expense events for [familyId], for tests that
/// need the ledger to verify (export). Payloads are minimal but valid.
List<LedgerEvent> chainedEvents(String familyId, {int count = 2}) {
  final out = <LedgerEvent>[];
  var prev = genesisHash;
  for (var i = 1; i <= count; i++) {
    final draft = LedgerEvent(
      id: 'event-$i',
      familyId: familyId,
      seq: i,
      type: EventType.expenseCreated,
      actorId: 'user-1',
      refEventId: null,
      createdAt: DateTime.utc(2026, 12, 10, 8, i),
      payload: canonicalJson({
        'amount_minor': 1000 * i,
        'currency': 'USD',
        'date': '2026-12-10',
        'child_id': 'c0',
        'category': 'school',
        'payer_share_percent': 50,
      }),
      prevHash: prev,
      hash: '',
    );
    final e = LedgerEvent(
      id: draft.id,
      familyId: familyId,
      seq: i,
      type: draft.type,
      actorId: draft.actorId,
      refEventId: null,
      createdAt: draft.createdAt,
      payload: draft.payload,
      prevHash: prev,
      hash: computeEventHash(draft),
    );
    out.add(e);
    prev = e.hash;
  }
  return out;
}

/// Issues certificates for whatever the fake ledger currently ends with.
class FakeCertificateRepository implements CertificateRepository {
  FakeCertificateRepository(this.ledger);

  final FakeLedgerRepository ledger;
  final requested = <int>[];

  /// Throw this once (for example a [StaleHeadException]) before succeeding.
  Object? failOnce;
  Object? failAlways;

  @override
  Future<RecordCertificate> issue({
    required String familyId,
    required int headSeq,
  }) async {
    requested.add(headSeq);
    if (failAlways != null) throw failAlways!;
    if (failOnce != null) {
      final e = failOnce!;
      failOnce = null;
      throw e;
    }
    // The real server certifies the highest sequence number, whatever order
    // the caller happened to hold its events in.
    final ordered = [...ledger.events]..sort((a, b) => a.seq.compareTo(b.seq));
    final head = ordered.last;
    return RecordCertificate(
      id: '6f1f0d2e-6b7c-4a0e-9d57-0c2a8f6f1c11',
      headSeq: head.seq,
      headHash: head.hash,
      periodStart: ordered.first.createdAt,
      periodEnd: head.createdAt,
      issuedAt: DateTime.utc(2026, 12, 11, 9),
      keyId: 'k1',
      signedString: 'fairtrail-record-v1|signed',
      signature: 'c2ln',
      verifyUrl: 'https://fairtrail.ganax.app/verify/?c=6f1f0d2e#${head.hash}',
    );
  }
}
