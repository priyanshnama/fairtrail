import 'package:material_ui/material_ui.dart';

import '../tokens/app_tokens.dart';

/// Lets the user choose their share of shared expenses: a few common presets
/// or any value with a slider. Pure UI: value in, change callback out.
class SplitPicker extends StatelessWidget {
  const SplitPicker({
    super.key,
    required this.yourShare,
    required this.onChanged,
  });

  /// Percent the user bears, 0 to 100.
  final int yourShare;
  final ValueChanged<int> onChanged;

  static const presets = [50, 60, 70];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: AppSpacing.sm,
          children: [
            for (final p in presets)
              ChoiceChip(
                label: Text('$p/${100 - p}'),
                selected: yourShare == p,
                onSelected: (_) => onChanged(p),
              ),
          ],
        ),
        Slider(
          value: yourShare.toDouble(),
          min: 0,
          max: 100,
          divisions: 100,
          label: '$yourShare%',
          onChanged: (v) => onChanged(v.round()),
        ),
        Text(
          'You pay $yourShare%, the other parent pays ${100 - yourShare}%.',
          style: theme.textTheme.bodyMedium,
        ),
      ],
    );
  }
}
