/// Which plan a family is on. The server decides; the app only reads it.
enum PlanTier {
  free,
  trial,
  pro;

  static PlanTier fromWire(String s) => switch (s) {
    'pro' => pro,
    'trial' => trial,
    _ => free,
  };
}

/// A family's plan and what is left of the free allowance. Pure data from the
/// `family_plan` RPC; no rules live here beyond reading it.
class FamilyPlan {
  const FamilyPlan({
    required this.tier,
    required this.receiptsUsed,
    required this.receiptsLimit,
    required this.resetsAt,
    required this.children,
    required this.childrenLimit,
    required this.canStartTrial,
    this.trialEndsAt,
    this.proUntil,
  });

  /// Used only until the first real answer arrives, and in tests.
  static const free = FamilyPlan(
    tier: PlanTier.free,
    receiptsUsed: 0,
    receiptsLimit: 5,
    resetsAt: null,
    children: 1,
    childrenLimit: 1,
    canStartTrial: true,
  );

  final PlanTier tier;
  final int receiptsUsed;
  final int receiptsLimit;

  /// Start of next UTC month, when the receipt count goes back to zero.
  final DateTime? resetsAt;
  final int children;
  final int childrenLimit;
  final bool canStartTrial;
  final DateTime? trialEndsAt;
  final DateTime? proUntil;

  /// Pro or an active trial: every limit lifted.
  bool get isPaid => tier != PlanTier.free;

  int get receiptsLeft =>
      (receiptsLimit - receiptsUsed).clamp(0, receiptsLimit).toInt();

  /// Free family that cannot log another expense this month.
  bool get atReceiptLimit => !isPaid && receiptsUsed >= receiptsLimit;

  /// Free family that cannot add another child.
  bool get atChildLimit => !isPaid && children >= childrenLimit;

  factory FamilyPlan.fromJson(Map<String, dynamic> j) => FamilyPlan(
    tier: PlanTier.fromWire(j['plan'] as String),
    receiptsUsed: (j['receipts_used'] as num).toInt(),
    receiptsLimit: (j['receipts_limit'] as num).toInt(),
    resetsAt: _time(j['resets_at']),
    children: (j['children'] as num).toInt(),
    childrenLimit: (j['children_limit'] as num).toInt(),
    canStartTrial: j['can_start_trial'] as bool,
    trialEndsAt: _time(j['trial_ends_at']),
    proUntil: _time(j['pro_until']),
  );

  static DateTime? _time(Object? v) =>
      v == null ? null : DateTime.parse(v as String).toUtc();
}
