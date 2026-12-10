import 'package:material_ui/material_ui.dart';

import '../tokens/app_tokens.dart';
import '../tokens/app_typography.dart';

enum AmountSize { small, medium, large, display }

enum AmountTone { normal, positive, negative, onBrand }

/// An already formatted money string in the app's heavy numeric style.
class AmountText extends StatelessWidget {
  const AmountText(
    this.text, {
    super.key,
    this.size = AmountSize.small,
    this.tone = AmountTone.normal,
    this.textAlign,
  });

  final String text;
  final AmountSize size;
  final AmountTone tone;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final base = switch (size) {
      AmountSize.small => AppText.amount,
      AmountSize.medium => AppText.title,
      AmountSize.large => AppText.headline.copyWith(fontSize: 34),
      AmountSize.display => AppText.display,
    };
    final color = switch (tone) {
      AmountTone.normal => p.ink,
      AmountTone.positive => p.approvedFg,
      AmountTone.negative => p.danger,
      AmountTone.onBrand => p.onBrand,
    };
    return Text(
      text,
      textAlign: textAlign,
      style: base.copyWith(color: color, fontFeatures: const []),
    );
  }
}
