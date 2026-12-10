import 'package:material_ui/material_ui.dart';

import '../tokens/app_tokens.dart';
import '../tokens/app_typography.dart';

/// Tinted tile showing whether a receipt is attached; tappable when it is.
/// Pure UI.
class ReceiptTile extends StatelessWidget {
  const ReceiptTile({super.key, required this.attached, this.onView});

  final bool attached;
  final VoidCallback? onView;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadii.card),
    );
    return Material(
      color: p.brandSoft,
      shape: shape,
      child: InkWell(
        customBorder: shape,
        onTap: attached ? onView : null,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: p.card,
                  borderRadius: BorderRadius.circular(AppRadii.tile),
                ),
                child: Icon(Icons.receipt_long_outlined, color: p.brand),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Receipt',
                      style: AppText.bodyStrong.copyWith(color: p.ink),
                    ),
                    Text(
                      attached ? 'View receipt' : 'No receipt attached.',
                      style: AppText.caption.copyWith(color: p.onBrandSoft),
                    ),
                  ],
                ),
              ),
              if (attached) Icon(Icons.chevron_right, color: p.onBrandSoft),
            ],
          ),
        ),
      ),
    );
  }
}
