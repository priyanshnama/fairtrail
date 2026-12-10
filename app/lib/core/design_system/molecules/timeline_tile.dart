import 'package:material_ui/material_ui.dart';

import '../tokens/app_tokens.dart';
import '../tokens/app_typography.dart';

/// One history entry: coloured dot on a rail, title, "actor · time", optional
/// detail lines and an optional quoted [note] box. Pure UI.
class TimelineTile extends StatelessWidget {
  const TimelineTile({
    super.key,
    required this.title,
    required this.meta,
    this.details = const [],
    this.note,
    this.alert = false,
    this.isLast = false,
  });

  final String title;

  /// e.g. "Other parent · Dec 10, 09:12 UTC".
  final String meta;
  final List<String> details;
  final String? note;

  /// Draws the dot and note in the disputed colour.
  final bool alert;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final dot = alert ? p.disputedFg : p.brand;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 14,
            child: Column(
              children: [
                const SizedBox(height: 4),
                Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.only(top: 4),
                      color: p.hairline,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppText.cardTitle.copyWith(color: p.ink)),
                  Text(meta, style: AppText.caption.copyWith(color: p.muted)),
                  for (final d in details)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.xs),
                      child: Text(
                        d,
                        style: AppText.label.copyWith(color: p.ink),
                      ),
                    ),
                  if (note != null)
                    Container(
                      margin: const EdgeInsets.only(top: AppSpacing.sm),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: alert ? p.disputedBg : p.neutralChip,
                        borderRadius: BorderRadius.circular(AppRadii.chip),
                      ),
                      child: Text(
                        note!,
                        style: AppText.body.copyWith(
                          color: alert ? p.disputedFg : p.ink,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
