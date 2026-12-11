import 'package:material_ui/material_ui.dart';

import '../tokens/app_tokens.dart';

/// The Fairtrail mark: a rounded tile with the rounded "F" and its amber
/// trail bar, matching the launcher icon. Sits on the teal hero or the cream
/// splash, so the tile uses the lighter brand teal.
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
      child: CustomPaint(
        painter: _FPainter(letter: p.onBrand, bar: p.accent),
      ),
    );
  }
}

/// The F from the launcher icon, in its 1024 design space (x 330..710,
/// y 240..780), scaled to fit with the same breathing room as the icon.
class _FPainter extends CustomPainter {
  _FPainter({required this.letter, required this.bar});

  final Color letter;
  final Color bar;

  @override
  void paint(Canvas canvas, Size size) {
    // The mark is 380x540 in the design; fit it in 62% of the tile height.
    final scale = size.height * 0.62 / 540;
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(scale);
    canvas.translate(-520, -510);
    RRect r(double x, double y, double w, double h, double rad) =>
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, y, w, h),
          Radius.circular(rad),
        );
    final fill = Paint()..color = letter;
    canvas.drawRRect(r(330, 240, 120, 540, 60), fill);
    canvas.drawRRect(r(330, 240, 380, 120, 60), fill);
    canvas.drawRRect(r(330, 470, 290, 110, 55), Paint()..color = bar);
  }

  @override
  bool shouldRepaint(_FPainter old) => old.letter != letter || old.bar != bar;
}
