import 'package:material_ui/material_ui.dart';

import '../tokens/app_tokens.dart';

/// Icon + tint for an expense category, keyed by the category's wire value
/// (`school`, `medical`, `clothing`, `activities`, `other`, or `custom:<slug>`).
/// Strings in, so the design system never imports the domain layer.
class CategoryStyle {
  const CategoryStyle(this.icon, this.tone);

  final IconData icon;
  final CategoryTone tone;

  static CategoryStyle forWire(String wire) => switch (wire) {
    'school' => const CategoryStyle(Icons.school_outlined, CategoryTone.teal),
    'medical' => const CategoryStyle(
      Icons.medical_services_outlined,
      CategoryTone.coral,
    ),
    'clothing' => const CategoryStyle(
      Icons.checkroom_outlined,
      CategoryTone.amber,
    ),
    'activities' => const CategoryStyle(
      Icons.sports_soccer_outlined,
      CategoryTone.green,
    ),
    final w when w.startsWith('custom:') => const CategoryStyle(
      Icons.sell_outlined,
      CategoryTone.neutral,
    ),
    _ => const CategoryStyle(Icons.category_outlined, CategoryTone.neutral),
  };
}

enum CategoryTone { teal, coral, amber, green, neutral }

/// Rounded square tile holding a category icon. Use [CategoryTile.wire] to
/// derive icon and tint from a category's wire value (custom included).
class CategoryTile extends StatelessWidget {
  const CategoryTile({
    super.key,
    required this.icon,
    this.tone = CategoryTone.teal,
    this.size = 44,
  });

  CategoryTile.wire(String wire, {Key? key, double size = 44})
    : this(
        key: key,
        icon: CategoryStyle.forWire(wire).icon,
        tone: CategoryStyle.forWire(wire).tone,
        size: size,
      );

  final IconData icon;
  final CategoryTone tone;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (bg, fg) = switch (tone) {
      CategoryTone.teal => (p.brandSoft, p.onBrandSoft),
      CategoryTone.coral => (p.disputedBg, p.disputedFg),
      CategoryTone.amber => (p.pendingBg, p.pendingFg),
      CategoryTone.green => (p.approvedBg, p.approvedFg),
      CategoryTone.neutral => (p.neutralChip, p.muted),
    };
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadii.tile),
      ),
      child: Icon(icon, color: fg, size: size * 0.5),
    );
  }
}
