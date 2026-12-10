enum ParentRole {
  parentA('parent_a'),
  parentB('parent_b');

  const ParentRole(this.wire);
  final String wire;

  static ParentRole fromWire(String v) =>
      ParentRole.values.firstWhere((r) => r.wire == v);
}

class Child {
  const Child({required this.id, required this.name});
  final String id;
  final String name;
}

class FamilyMember {
  const FamilyMember({required this.userId, required this.role});
  final String userId;
  final ParentRole role;
}

class Family {
  const Family({
    required this.id,
    required this.defaultSplitA,
    required this.children,
    required this.members,
  });

  final String id;

  /// Percent of shared expenses parent A bears by default. Each expense stores
  /// the split it was logged with, so this only seeds new expenses.
  final int defaultSplitA;
  final List<Child> children;
  final List<FamilyMember> members;

  /// The percent of an expense that [userId] bears when they pay: their share
  /// of the default split. Falls back to 50 for someone who is not a member.
  int shareFor(String userId) {
    for (final m in members) {
      if (m.userId == userId) {
        return m.role == ParentRole.parentA
            ? defaultSplitA
            : 100 - defaultSplitA;
      }
    }
    return 50;
  }

  /// True while the other parent has not joined. The app works fully this way.
  bool get isSolo => members.length < 2;
}
