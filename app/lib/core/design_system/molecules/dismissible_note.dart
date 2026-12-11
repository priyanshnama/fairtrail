import 'package:material_ui/material_ui.dart';

import '../tokens/app_tokens.dart';
import '../tokens/app_typography.dart';

/// A slim brand-soft note with an icon, one line of text that opens
/// something, and a close button. Pure UI.
class DismissibleNote extends StatelessWidget {
  const DismissibleNote({
    super.key,
    required this.text,
    required this.onTap,
    required this.onDismiss,
    this.icon = Icons.lightbulb_outline,
    this.dismissLabel = 'Dismiss',
  });

  final String text;
  final VoidCallback onTap;
  final VoidCallback onDismiss;
  final IconData icon;
  final String dismissLabel;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: p.brandSoft,
      borderRadius: BorderRadius.circular(AppRadii.card),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadii.card),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.only(left: AppSpacing.md),
          child: Row(
            children: [
              Icon(icon, color: p.onBrandSoft, size: 22),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  text,
                  style: AppText.bodyStrong.copyWith(color: p.onBrandSoft),
                ),
              ),
              IconButton(
                tooltip: dismissLabel,
                onPressed: onDismiss,
                icon: Icon(Icons.close, color: p.onBrandSoft, size: 20),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
