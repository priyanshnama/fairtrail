import 'package:material_ui/material_ui.dart';

import '../tokens/app_tokens.dart';
import '../tokens/app_typography.dart';

/// Tinted card with the "You x% · Them y%" heading, a proportional bar and a
/// caption. [child] (e.g. a preset/slider picker) sits between bar and caption.
/// Pure UI.
class SplitBar extends StatelessWidget {
  const SplitBar({
    super.key,
    required this.yourShare,
    required this.caption,
    this.child,
  });

  /// Percent the user bears, 0 to 100.
  final int yourShare;
  final String caption;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: BoxDecoration(
        color: p.brandSoft,
        borderRadius: BorderRadius.circular(AppRadii.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Split', style: AppText.bodyStrong.copyWith(color: p.ink)),
              Text(
                'You $yourShare% · Them ${100 - yourShare}%',
                style: AppText.bodyStrong.copyWith(color: p.onBrandSoft),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: SizedBox(
              height: 10,
              child: Row(
                children: [
                  Expanded(
                    flex: yourShare,
                    child: ColoredBox(color: p.brand),
                  ),
                  Expanded(
                    flex: 100 - yourShare,
                    child: ColoredBox(color: p.card),
                  ),
                ],
              ),
            ),
          ),
          ?child,
          const SizedBox(height: AppSpacing.sm),
          Text(caption, style: AppText.caption.copyWith(color: p.onBrandSoft)),
        ],
      ),
    );
  }
}
