import 'package:material_ui/material_ui.dart';

import '../tokens/app_tokens.dart';
import '../tokens/app_typography.dart';

/// A small amber-soft bubble with an arrow, a line of text and a "Got it"
/// button. Pure UI: the caller decides when to show it and what dismissing
/// does. [arrowAlignment] runs from -1 (left) to 1 (right) along the bubble.
class FirstTimeTip extends StatelessWidget {
  const FirstTimeTip({
    super.key,
    required this.text,
    required this.onDismiss,
    this.dismissLabel = 'Got it',
    this.arrowOnTop = true,
    this.arrowAlignment = 0,
  });

  final String text;
  final VoidCallback onDismiss;
  final String dismissLabel;

  /// True when the bubble sits below what it points at.
  final bool arrowOnTop;
  final double arrowAlignment;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final arrow = Align(
      alignment: Alignment(arrowAlignment.clamp(-1.0, 1.0), 0),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        child: CustomPaint(
          size: const Size(18, 9),
          painter: _ArrowPainter(color: p.accent, pointsUp: arrowOnTop),
        ),
      ),
    );
    final bubble = Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.sm,
        AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: p.accentSoft,
        borderRadius: BorderRadius.circular(AppRadii.tile),
        border: Border.all(color: p.accent),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: AppText.body.copyWith(color: p.onAccentSoft),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: p.ink,
              minimumSize: const Size(0, 40),
            ),
            onPressed: onDismiss,
            child: Text(dismissLabel, style: AppText.bodyStrong),
          ),
        ],
      ),
    );
    return Semantics(
      container: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: arrowOnTop ? [arrow, bubble] : [bubble, arrow],
        ),
      ),
    );
  }
}

class _ArrowPainter extends CustomPainter {
  const _ArrowPainter({required this.color, required this.pointsUp});

  final Color color;
  final bool pointsUp;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();
    if (pointsUp) {
      path
        ..moveTo(0, size.height)
        ..lineTo(size.width / 2, 0)
        ..lineTo(size.width, size.height);
    } else {
      path
        ..moveTo(0, 0)
        ..lineTo(size.width / 2, size.height)
        ..lineTo(size.width, 0);
    }
    canvas.drawPath(path..close(), Paint()..color = color);
  }

  @override
  bool shouldRepaint(_ArrowPainter old) =>
      old.color != color || old.pointsUp != pointsUp;
}
