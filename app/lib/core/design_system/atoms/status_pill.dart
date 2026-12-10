import 'package:material_ui/material_ui.dart';

import '../tokens/app_tokens.dart';
import '../tokens/app_typography.dart';

enum StatusKind {
  pending('Pending'),
  approved('Approved'),
  disputed('Disputed'),
  paid('Paid');

  const StatusKind(this.defaultLabel);
  final String defaultLabel;

  /// Best-effort mapping from display text such as "Approved · Corrected".
  /// Unknown text is treated as pending.
  static StatusKind fromLabel(String label) {
    final l = label.toLowerCase();
    for (final k in values) {
      if (l.startsWith(k.name)) return k;
    }
    return StatusKind.pending;
  }
}

/// Small coloured pill showing an expense status. Pure UI.
class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.kind, this.label});

  final StatusKind kind;

  /// Defaults to the English name of [kind].
  final String? label;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (bg, fg) = switch (kind) {
      StatusKind.pending => (p.pendingBg, p.pendingFg),
      StatusKind.approved => (p.approvedBg, p.approvedFg),
      StatusKind.disputed => (p.disputedBg, p.disputedFg),
      StatusKind.paid => (p.paidBg, p.paidFg),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadii.pill),
      ),
      child: Text(
        label ?? kind.defaultLabel,
        style: AppText.pill.copyWith(color: fg),
      ),
    );
  }
}
