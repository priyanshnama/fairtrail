import 'package:material_ui/material_ui.dart';

import '../tokens/app_tokens.dart';
import '../tokens/app_typography.dart';

/// White card with a small label over a value (For / Date / Split in Add
/// expense). Tappable when [onTap] is set. [child] replaces [value] to host an
/// input.
class FormFieldCard extends StatelessWidget {
  const FormFieldCard({
    super.key,
    required this.label,
    this.value,
    this.child,
    this.onTap,
    this.trailing,
  }) : assert(value != null || child != null);

  final String label;
  final String? value;
  final Widget? child;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadii.field),
      side: BorderSide(color: p.hairlineSoft),
    );
    return Material(
      color: p.card,
      shape: shape,
      child: InkWell(
        customBorder: shape,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: AppText.pill.copyWith(
                        color: p.muted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    child ??
                        Text(
                          value!,
                          style: AppText.bodyStrong.copyWith(
                            color: p.ink,
                            fontSize: 15,
                          ),
                        ),
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
        ),
      ),
    );
  }
}
