import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/atoms/pill_button.dart';
import '../../../core/design_system/tokens/app_tokens.dart';
import '../../../core/design_system/tokens/app_typography.dart';
import '../application/billing_controller.dart';
import '../application/play_billing_export_access.dart';
import '../data/billing_store.dart';

/// Whether developer-only controls (such as the test export unlock) are shown.
/// Defaults to [kDebugMode]; tests override it to prove release builds hide them.
final debugToolsEnabledProvider = Provider<bool>((ref) => kDebugMode);

/// Explains the PDF export options. Logging stays free; only export is paid.
class PaywallPage extends ConsumerStatefulWidget {
  const PaywallPage({super.key});

  @override
  ConsumerState<PaywallPage> createState() => _PaywallPageState();
}

class _PaywallPageState extends ConsumerState<PaywallPage> {
  String _selected = BillingIds.proYearly;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(billingControllerProvider);
    final controller = ref.read(billingControllerProvider.notifier);
    final p = context.palette;
    final ent = state.entitlement;

    String priceOf(String id, String fallback) =>
        state.product(id)?.price ?? fallback;
    final canBuy = state.available && !state.busy;
    final showSingle = !ent.isPro && ent.exportCredits == 0;
    // Pro is bought as a plan, so a credit holder only sees the Pro plans.
    final selected = (!showSingle && _selected == BillingIds.exportSingle)
        ? BillingIds.proYearly
        : _selected;

    final continueLabel = switch (selected) {
      BillingIds.exportSingle => 'Buy one export',
      BillingIds.proMonthly => 'Continue with Pro, monthly',
      _ => 'Continue with Pro, yearly',
    };

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.gutter,
                  AppSpacing.sm,
                  AppSpacing.gutter,
                  AppSpacing.lg,
                ),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: IconButton(
                      tooltip: 'Close',
                      style: IconButton.styleFrom(
                        side: BorderSide(color: p.hairline),
                        backgroundColor: p.card,
                        foregroundColor: p.ink,
                      ),
                      icon: const Icon(Icons.close),
                      onPressed: () => context.pop(),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: p.accent,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Icon(Icons.task_outlined, color: p.onAccent),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Take your record with you',
                    style: AppText.headline.copyWith(color: p.ink),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Logging expenses, receipts, the balance, approving and '
                    'disputing are free, for both parents, always. You only '
                    'pay if you want a PDF copy of the record.',
                    style: AppText.body.copyWith(color: p.muted),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  if (ent.isPro)
                    _Note(
                      text:
                          'Pro is active. You can export as many PDFs as you '
                          'like.',
                    )
                  else if (ent.exportCredits > 0)
                    _Note(
                      text:
                          'You have ${ent.exportCredits} export '
                          '${ent.exportCredits == 1 ? 'credit' : 'credits'} '
                          'ready. Go back and export.',
                    ),
                  if (state.status == BillingStatus.loading)
                    const Padding(
                      padding: EdgeInsets.all(AppSpacing.lg),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  if (!ent.isPro) ...[
                    if (showSingle) ...[
                      _PlanCard(
                        title: 'One export',
                        detail: 'Pay once for a single PDF. No subscription.',
                        price: priceOf(BillingIds.exportSingle, r'$4.99'),
                        selected: selected == BillingIds.exportSingle,
                        onTap: () =>
                            setState(() => _selected = BillingIds.exportSingle),
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],
                    _PlanCard(
                      title: 'Pro, yearly',
                      detail:
                          'Unlimited exports. Cancel any time in Google Play.',
                      price:
                          '${priceOf(BillingIds.proYearly, r'$29.99')} / year',
                      selected: selected == BillingIds.proYearly,
                      badge: 'Best value',
                      onTap: () =>
                          setState(() => _selected = BillingIds.proYearly),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    _PlanCard(
                      title: 'Pro, monthly',
                      detail:
                          'Unlimited exports and history search. Cancel any '
                          'time in Google Play.',
                      price:
                          '${priceOf(BillingIds.proMonthly, r'$3.99')} / month',
                      selected: selected == BillingIds.proMonthly,
                      onTap: () =>
                          setState(() => _selected = BillingIds.proMonthly),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    const _Benefit(
                      'Every expense, receipt and timestamp in one file',
                    ),
                    const _Benefit(
                      'Corrections and disputes shown, never hidden',
                    ),
                    const _Benefit('Integrity check of the full history'),
                  ],
                  if (state.message != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      state.message!,
                      key: const Key('billing-message'),
                      style: AppText.body.copyWith(color: p.ink),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'The PDF is a printable copy of the shared record. It is '
                    'not legal advice.',
                    style: AppText.caption.copyWith(color: p.muted),
                  ),
                  if (ref.watch(debugToolsEnabledProvider)) ...[
                    const SizedBox(height: AppSpacing.lg),
                    PillButton(
                      key: const Key('test-unlock-export'),
                      label: 'Test: export without paying',
                      variant: PillButtonVariant.secondary,
                      onPressed: () {
                        ref.read(testExportUnlockProvider.notifier).unlock();
                        context.pop();
                      },
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Debug builds only. Not shown in the released app.',
                      textAlign: TextAlign.center,
                      style: AppText.caption.copyWith(color: p.muted),
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.gutter,
                AppSpacing.sm,
                AppSpacing.gutter,
                AppSpacing.md,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!ent.isPro)
                    PillButton(
                      label: continueLabel,
                      variant: PillButtonVariant.amber,
                      busy: state.status == BillingStatus.purchasing,
                      onPressed: canBuy ? () => controller.buy(selected) : null,
                    ),
                  if (ent.canExport)
                    TextButton(
                      onPressed: () => context.pop(),
                      child: const Text('Back to export'),
                    ),
                  TextButton(
                    onPressed: state.busy ? null : controller.restore,
                    child: Text(
                      'Restore purchases',
                      style: AppText.label.copyWith(color: p.brandSecondary),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: p.approvedBg,
          borderRadius: BorderRadius.circular(AppRadii.card),
        ),
        child: Row(
          children: [
            Icon(Icons.check_circle_outline, color: p.approvedFg),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                text,
                style: AppText.bodyStrong.copyWith(color: p.approvedFg),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.title,
    required this.detail,
    required this.price,
    required this.selected,
    required this.onTap,
    this.badge,
  });

  final String title;
  final String detail;
  final String price;
  final bool selected;
  final String? badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final highlight = badge != null;
    final bg = highlight ? p.brand : p.card;
    final fg = highlight ? p.onBrand : p.ink;
    final sub = highlight ? p.onBrand.withValues(alpha: 0.75) : p.muted;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(24),
      side: BorderSide(
        color: selected ? p.accent : p.hairlineSoft,
        width: selected ? 2 : 1,
      ),
    );
    final card = Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: bg,
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: AppText.cardTitle.copyWith(color: fg)),
                      const SizedBox(height: AppSpacing.xxs),
                      Text(detail, style: AppText.caption.copyWith(color: sub)),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Text(price, style: AppText.amount.copyWith(color: fg)),
              ],
            ),
          ),
        ),
      ),
    );
    if (badge == null) return card;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        card,
        Positioned(
          top: -12,
          right: 18,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: p.accent,
              borderRadius: BorderRadius.circular(AppRadii.pill),
            ),
            child: Text(
              badge!,
              style: AppText.pill.copyWith(
                color: p.onAccent,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Benefit extends StatelessWidget {
  const _Benefit(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Row(
        children: [
          Icon(Icons.check, size: 18, color: p.approvedFg),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              text,
              style: AppText.label.copyWith(
                color: p.ink,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
