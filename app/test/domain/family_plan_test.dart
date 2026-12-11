import 'package:fairtrail/domain/models/family_plan.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _json({
  String plan = 'free',
  int used = 0,
  int children = 1,
}) => {
  'plan': plan,
  'receipts_used': used,
  'receipts_limit': 5,
  'resets_at': '2027-01-01T00:00:00+00:00',
  'children': children,
  'children_limit': 1,
  'can_start_trial': plan == 'free',
  'trial_ends_at': null,
  'pro_until': plan == 'pro' ? '2027-12-11T10:00:00+00:00' : null,
};

void main() {
  test('reads the server answer', () {
    final p = FamilyPlan.fromJson(_json(plan: 'pro', used: 7));
    expect(p.tier, PlanTier.pro);
    expect(p.isPaid, isTrue);
    expect(p.receiptsUsed, 7);
    expect(p.resetsAt, DateTime.utc(2027));
    expect(p.proUntil, DateTime.utc(2027, 12, 11, 10));
    expect(p.trialEndsAt, isNull);
  });

  test('a free family with 5 of 5 receipts is at the limit', () {
    final p = FamilyPlan.fromJson(_json(used: 5));
    expect(p.atReceiptLimit, isTrue);
    expect(p.receiptsLeft, 0);
    expect(FamilyPlan.fromJson(_json(used: 4)).atReceiptLimit, isFalse);
    expect(FamilyPlan.fromJson(_json(used: 4)).receiptsLeft, 1);
  });

  test('paid plans are never at a limit', () {
    for (final plan in ['trial', 'pro']) {
      final p = FamilyPlan.fromJson(_json(plan: plan, used: 9, children: 3));
      expect(p.atReceiptLimit, isFalse, reason: plan);
      expect(p.atChildLimit, isFalse, reason: plan);
    }
  });

  test('a free family with one child cannot add another', () {
    expect(FamilyPlan.fromJson(_json()).atChildLimit, isTrue);
  });
}
