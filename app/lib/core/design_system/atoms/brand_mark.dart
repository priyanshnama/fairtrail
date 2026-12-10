import 'package:material_ui/material_ui.dart';

import '../tokens/app_tokens.dart';

/// The Fairtrail mark: a rounded tile with a trail line. Sits on the teal
/// hero, so it uses a lighter teal fill with on-brand ink.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 56});

  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: p.brandSecondary,
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: Icon(Icons.timeline_rounded, size: size * 0.55, color: p.onBrand),
    );
  }
}
