import 'dart:async';

import 'package:fairtrail/domain/models/recurring_template.dart';
import 'package:fairtrail/features/recurring/data/recurring_repository.dart';
import 'package:fairtrail/features/recurring/data/reminder_scheduler.dart';

class FakeRecurringRepository implements RecurringRepository {
  final entries = <RecurringTemplateEntry>[];
  bool failAppend = false;

  /// Seeds an entry directly (as if already stored).
  void seed({
    String id = 't1',
    String? templateId,
    int? seq,
    bool ended = false,
    String payerId = 'user-1',
    int amountMinor = 5000,
    String? description = 'School fees',
    Cadence cadence = Cadence.monthly,
    int day = 10,
    DateTime? start,
  }) {
    entries.add(
      RecurringTemplateEntry(
        id: id,
        templateId: templateId ?? id,
        familyId: 'fam-1',
        seq: seq ?? entries.length + 1,
        createdBy: 'user-1',
        createdAt: DateTime.utc(2026, 12, 1),
        ended: ended,
        payerId: payerId,
        amountMinor: amountMinor,
        currency: 'USD',
        childId: 'c0',
        category: 'school',
        description: description,
        payerSharePercent: 60,
        cadence: cadence,
        day: day,
        startDate: start ?? DateTime.utc(2026, 11, 1),
      ),
    );
  }

  @override
  Future<List<RecurringTemplateEntry>> fetchEntries(String familyId) async =>
      List.of(entries);

  @override
  Future<void> append({
    required String id,
    required String templateId,
    required String familyId,
    required String createdBy,
    required bool ended,
    required String payerId,
    required int amountMinor,
    required String currency,
    required String childId,
    required String category,
    required String? description,
    required int payerSharePercent,
    required Cadence cadence,
    required int day,
    required DateTime startDate,
  }) async {
    if (failAppend) throw Exception('network');
    entries.add(
      RecurringTemplateEntry(
        id: id,
        templateId: templateId,
        familyId: familyId,
        seq: entries.length + 1,
        createdBy: createdBy,
        createdAt: DateTime.utc(2026, 12, 10),
        ended: ended,
        payerId: payerId,
        amountMinor: amountMinor,
        currency: currency,
        childId: childId,
        category: category,
        description: description,
        payerSharePercent: payerSharePercent,
        cadence: cadence,
        day: day,
        startDate: startDate,
      ),
    );
  }
}

class FakeReminderScheduler implements ReminderScheduler {
  bool permissionGranted = true;
  int permissionRequests = 0;
  List<Reminder> scheduled = const [];
  int replaceCalls = 0;
  final tapController = StreamController<String>.broadcast();

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    return permissionGranted;
  }

  @override
  Future<bool> get enabled async => permissionGranted;

  @override
  Future<void> replaceAll(List<Reminder> reminders) async {
    replaceCalls++;
    scheduled = reminders;
  }

  @override
  Stream<String> taps() => tapController.stream;
}
