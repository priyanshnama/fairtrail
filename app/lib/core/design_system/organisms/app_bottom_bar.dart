import 'package:material_ui/material_ui.dart';

import '../tokens/app_tokens.dart';
import '../tokens/app_typography.dart';

class BottomBarItem {
  const BottomBarItem({required this.icon, required this.label});

  final IconData icon;
  final String label;
}

/// Bottom bar with a raised amber add button in the centre. [items] are split
/// evenly either side of it (2 + 2 in the mock). Pure UI.
class AppBottomBar extends StatelessWidget {
  const AppBottomBar({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onSelected,
    required this.onAdd,
    this.addLabel = 'Add expense',
  });

  final List<BottomBarItem> items;
  final int currentIndex;
  final ValueChanged<int> onSelected;
  final VoidCallback onAdd;

  /// Accessibility label for the add button.
  final String addLabel;

  Widget _item(BuildContext context, int i) {
    final p = context.palette;
    final selected = i == currentIndex;
    final color = selected ? p.onBrandSoft : p.muted;
    return Expanded(
      child: InkWell(
        onTap: () => onSelected(i),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(items[i].icon, color: color),
              const SizedBox(height: 4),
              Text(
                items[i].label,
                style: AppText.pill.copyWith(
                  color: color,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final half = items.length ~/ 2;
    return Container(
      decoration: BoxDecoration(
        color: p.card,
        border: Border(top: BorderSide(color: p.hairlineSoft)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 80,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < half; i++) _item(context, i),
                    const SizedBox(width: 88),
                    for (var i = half; i < items.length; i++) _item(context, i),
                  ],
                ),
              ),
              Positioned(
                top: -30,
                child: Semantics(
                  button: true,
                  label: addLabel,
                  child: GestureDetector(
                    onTap: onAdd,
                    child: Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: p.accent,
                        shape: BoxShape.circle,
                        border: Border.all(color: p.ground, width: 5),
                        boxShadow: [
                          BoxShadow(
                            color: p.accent.withValues(alpha: 0.5),
                            blurRadius: 20,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Icon(Icons.add, color: p.onAccent, size: 30),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
