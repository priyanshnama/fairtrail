/// Short fixed list of expense categories; this list is frozen forever because
/// old events store its [wire] values. Custom ones are [CategoryRef].
enum ExpenseCategory {
  school('school', 'School'),
  medical('medical', 'Medical'),
  clothing('clothing', 'Clothing'),
  activities('activities', 'Activities'),
  other('other', 'Other');

  const ExpenseCategory(this.wire, this.label);

  final String wire;
  final String label;

  /// Unknown values (from a newer app version) show as [other].
  static ExpenseCategory fromWire(String value) => ExpenseCategory.values
      .firstWhere((c) => c.wire == value, orElse: () => ExpenseCategory.other);
}

/// A category as stored on an expense: either one of the fixed
/// [ExpenseCategory] values or a family's custom category.
///
/// Custom categories are not stored as their own records. The expense payload
/// carries `category` = `custom:<slug>` plus `category_label` (the name the
/// parent typed), so the ledger stays append-only and the family's list is
/// derived by folding expenses. Old clients and old events only know the fixed
/// wires and read an unknown value as "Other".
class CategoryRef {
  const CategoryRef._(this.wire, this.label);

  /// The fixed category [c].
  CategoryRef.fixed(ExpenseCategory c) : this._(c.wire, c.label);

  static const customPrefix = 'custom:';
  static const maxLabelLength = 40;

  /// Value stored in the payload `category` field.
  final String wire;

  /// Text to show people.
  final String label;

  bool get isCustom => wire.startsWith(customPrefix);

  /// A new custom category from what the parent typed, or null when the name
  /// has no usable letters or digits.
  static CategoryRef? custom(String name) {
    final label = name.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (label.isEmpty) return null;
    final cut = label.length > maxLabelLength
        ? label.substring(0, maxLabelLength).trimRight()
        : label;
    final slug = slugOf(cut);
    if (slug.isEmpty) return null;
    // A name that matches a fixed category is that category.
    for (final c in ExpenseCategory.values) {
      if (c.wire == slug) return CategoryRef.fixed(c);
    }
    return CategoryRef._('$customPrefix$slug', cut);
  }

  /// Lowercase ASCII letters/digits joined by single hyphens. A name with any
  /// non-ASCII character uses the hex of its code points instead, so "Café"
  /// and "Caf" stay distinct and non-Latin names still get a slug.
  static String slugOf(String name) {
    final lower = name.toLowerCase();
    if (lower.runes.any((r) => r > 0x7F)) {
      return lower.runes
          .where((r) => String.fromCharCode(r).trim().isNotEmpty)
          .map((r) => r.toRadixString(16))
          .join('-');
    }
    return lower
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
  }

  /// Reads what an expense stores. Fixed wires use the fixed label; `custom:`
  /// uses [label] or, if missing, a readable form of the slug; anything else
  /// is [ExpenseCategory.other].
  static CategoryRef resolve(String wire, {String? label}) {
    for (final c in ExpenseCategory.values) {
      if (c.wire == wire) return CategoryRef.fixed(c);
    }
    if (wire.startsWith(customPrefix) && wire.length > customPrefix.length) {
      final text = label?.trim();
      if (text != null && text.isNotEmpty) return CategoryRef._(wire, text);
      final slug = wire.substring(customPrefix.length).replaceAll('-', ' ');
      return CategoryRef._(
        wire,
        '${slug[0].toUpperCase()}${slug.substring(1)}',
      );
    }
    return CategoryRef.fixed(ExpenseCategory.other);
  }

  @override
  bool operator ==(Object other) =>
      other is CategoryRef && other.wire == wire && other.label == label;

  @override
  int get hashCode => Object.hash(wire, label);
}

/// The family's custom categories, derived from the stored categories of its
/// expense versions (oldest first). The latest label for a slug wins.
List<CategoryRef> customCategoriesOf(
  Iterable<({String category, String? label})> stored,
) {
  final byWire = <String, CategoryRef>{};
  for (final s in stored) {
    final ref = CategoryRef.resolve(s.category, label: s.label);
    if (ref.isCustom) byWire[ref.wire] = ref;
  }
  return byWire.values.toList()..sort((a, b) => a.label.compareTo(b.label));
}
