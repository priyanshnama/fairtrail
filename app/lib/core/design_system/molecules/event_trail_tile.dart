import 'package:material_ui/material_ui.dart';

import '../tokens/app_tokens.dart';

/// One entry in an expense's event trail: what happened, who did it, when the
/// server recorded it, and optional detail lines. Pure UI.
class EventTrailTile extends StatelessWidget {
  const EventTrailTile({
    super.key,
    required this.title,
    required this.actor,
    required this.timestamp,
    this.details = const [],
    this.isLast = false,
  });

  final String title;
  final String actor;
  final String timestamp;
  final List<String> details;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 24,
            child: Column(
              children: [
                const SizedBox(height: 6),
                Icon(
                  Icons.circle,
                  size: 10,
                  color: Theme.of(context).colorScheme.primary,
                ),
                if (!isLast)
                  Expanded(
                    child: Container(width: 2, color: theme.dividerColor),
                  ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.titleSmall),
                  Text('$actor · $timestamp', style: theme.textTheme.bodySmall),
                  for (final d in details)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.xs),
                      child: Text(d, style: theme.textTheme.bodyMedium),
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
