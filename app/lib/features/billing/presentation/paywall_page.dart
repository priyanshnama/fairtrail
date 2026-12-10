import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/atoms/app_button.dart';
import '../../../core/design_system/tokens/app_tokens.dart';
import '../application/billing_controller.dart';
import '../data/billing_store.dart';

/// Explains the PDF export options. Logging stays free; only export is paid.
class PaywallPage extends ConsumerWidget {
  const PaywallPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(billingControllerProvider);
    final controller = ref.read(billingControllerProvider.notifier);
    final theme = Theme.of(context);
    final ent = state.entitlement;

    String priceOf(String id, String fallback) =>
        state.product(id)?.price ?? fallback;
    final canBuy = state.available && !state.busy;

    return Scaffold(
      appBar: AppBar(title: const Text('Export a PDF')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          Text(
            'Logging expenses, receipts, the balance, approving and disputing '
            'are free, for both parents, always. You only pay if you want a '
            'PDF copy of the record.',
            style: theme.textTheme.bodyLarge,
          ),
          const SizedBox(height: AppSpacing.lg),
          if (ent.isPro)
            _Note(
              icon: Icons.check_circle_outline,
              text: 'Pro is active. You can export as many PDFs as you like.',
            )
          else if (ent.exportCredits > 0)
            _Note(
              icon: Icons.check_circle_outline,
              text:
                  'You have ${ent.exportCredits} export '
                  '${ent.exportCredits == 1 ? 'credit' : 'credits'} ready. '
                  'Go back and export.',
            ),
          if (state.status == BillingStatus.loading)
            const Padding(
              padding: EdgeInsets.all(AppSpacing.lg),
              child: Center(child: CircularProgressIndicator()),
            ),
          if (!ent.isPro) ...[
            if (ent.exportCredits == 0) ...[
              _OptionCard(
                title: 'One export',
                price: priceOf(BillingIds.exportSingle, r'$4.99'),
                detail: 'Pay once for a single PDF. No subscription.',
                action: AppButton(
                  label: 'Buy one export',
                  busy: state.status == BillingStatus.purchasing,
                  onPressed: canBuy
                      ? () => controller.buy(BillingIds.exportSingle)
                      : null,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            _OptionCard(
              title: 'Pro, monthly',
              price: '${priceOf(BillingIds.proMonthly, r'$3.99')} / month',
              detail: 'Unlimited PDF exports. Cancel any time in Google Play.',
              action: AppButton(
                label: 'Go Pro monthly',
                onPressed: canBuy
                    ? () => controller.buy(BillingIds.proMonthly)
                    : null,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            _OptionCard(
              title: 'Pro, yearly',
              price: '${priceOf(BillingIds.proYearly, r'$29.99')} / year',
              detail:
                  'Unlimited PDF exports for the year. Cancel any time in '
                  'Google Play.',
              action: AppButton(
                label: 'Go Pro yearly',
                onPressed: canBuy
                    ? () => controller.buy(BillingIds.proYearly)
                    : null,
              ),
            ),
          ],
          if (state.message != null) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              state.message!,
              key: const Key('billing-message'),
              style: theme.textTheme.bodyMedium,
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          TextButton(
            onPressed: state.busy ? null : controller.restore,
            child: const Text('Restore purchases'),
          ),
          if (ent.canExport)
            TextButton(
              onPressed: () => context.pop(),
              child: const Text('Back to export'),
            ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'The PDF is a printable copy of the shared record. It is not legal '
            'advice.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.md),
    child: Row(
      children: [
        Icon(icon, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: AppSpacing.sm),
        Expanded(child: Text(text)),
      ],
    ),
  );
}

class _OptionCard extends StatelessWidget {
  const _OptionCard({
    required this.title,
    required this.price,
    required this.detail,
    required this.action,
  });

  final String title;
  final String price;
  final String detail;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: theme.textTheme.titleMedium),
            Text(price, style: theme.textTheme.titleLarge),
            const SizedBox(height: AppSpacing.xs),
            Text(detail),
            const SizedBox(height: AppSpacing.md),
            action,
          ],
        ),
      ),
    );
  }
}
