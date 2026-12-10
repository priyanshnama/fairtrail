import 'package:material_ui/material_ui.dart';

import '../tokens/app_tokens.dart';
import '../tokens/app_typography.dart';

/// Amber card with a round icon, title, body and one dark pill action
/// ("Invite the other parent  Share"). Pure UI.
class AccentInfoCard extends StatelessWidget {
  const AccentInfoCard({
    super.key,
    required this.title,
    required this.body,
    required this.actionLabel,
    required this.onAction,
    this.icon = Icons.person_add_alt_1_outlined,
    this.busy = false,
    this.error,
  });

  final String title;
  final String body;
  final String actionLabel;
  final VoidCallback? onAction;
  final IconData icon;
  final bool busy;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: p.accentSoft,
        borderRadius: BorderRadius.circular(AppRadii.card),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: p.accent, shape: BoxShape.circle),
            child: Icon(icon, color: p.onAccent, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppText.bodyStrong.copyWith(color: p.ink)),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  body,
                  style: AppText.caption.copyWith(color: p.onAccentSoft),
                ),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xs),
                    child: Text(
                      error!,
                      style: AppText.caption.copyWith(color: p.danger),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Material(
            color: p.ink,
            shape: const StadiumBorder(),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: busy ? null : onAction,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                child: busy
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: p.ground,
                        ),
                      )
                    : Text(
                        actionLabel,
                        style: AppText.label.copyWith(
                          color: p.ground,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
