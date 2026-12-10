import 'package:material_ui/material_ui.dart';

import 'timeline_tile.dart';

/// One entry in an expense's event trail: what happened, who did it, when the
/// server recorded it, and optional detail lines. Thin wrapper over
/// [TimelineTile]. Pure UI.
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
  Widget build(BuildContext context) => TimelineTile(
    title: title,
    meta: '$actor · $timestamp',
    details: details,
    isLast: isLast,
  );
}
