import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/atoms/pill_button.dart';
import '../../../core/design_system/tokens/app_tokens.dart';
import '../../../core/design_system/tokens/app_typography.dart';
import '../../../domain/models/family_plan.dart';
import '../application/billing_controller.dart';
import '../application/plan_providers.dart';
import '../data/billing_store.dart';
import 'plan_check.dart';

/// Explains Fairtrail Pro. Pro belongs to the whole family and either parent can
/// buy it. Reading the history and the shared record always stays free.
class PaywallPage extends ConsumerStatefulWidget {
  const PaywallPage({super.key});

  @override
  ConsumerState<PaywallPage> createState() => _PaywallPageState();
}

class _PaywallPageState extends ConsumerState<PaywallPage> {
  String _selected = BillingIds.proYearly;

  @override
  void initState() {
    super.initState();
    // The other parent may have bought Pro, or the trial may have ended,
    // since the plan was last read: read it again on opening. Not needed when
    // nothing has read it yet (the first build fetches it), and done after
    // the frame because providers cannot be invalidated while building.
    if (ref.read(familyPlanProvider.exists)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        // A lookup already under way is fresh enough.
        if (mounted && !ref.read(familyPlanProvider).isLoading) {
          ref.invalidate(familyPlanProvider);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(billingControllerProvider);
    final controller = ref.read(billingControllerProvider.notifier);
    // Null until the server has answered. Nothing is offered for sale, and no
    // trial, until it has: a family that already pays must not see offers
    // because the lookup failed or is slow.
    final plan = ref.watch(familyPlanProvider).value;
    final planFailed = ref.watch(planLookupFailedProvider);
    final p = context.palette;

    String priceOf(String id, String fallback) =>
        state.product(id)?.price ?? fallback;
    final canBuy = state.available && !state.busy;
    final isPro = plan?.tier == PlanTier.pro;
    final isTrial = plan?.tier == PlanTier.trial;
    final canStartTrial = plan?.canStartTrial ?? false;
    final offer = plan != null && !isPro;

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
                  // Aligned so the list does not stretch it to full width.
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      key: const Key('pro-badge'),
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: p.accent,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Icon(Icons.verified_outlined, color: p.onAccent),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Fairtrail Pro, for your whole family',
                    style: AppText.headline.copyWith(color: p.ink),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Reading your history and the balance is always free. Pro '
                    'removes the monthly receipt limit and adds the signed '
                    'record. One subscription covers both parents, and either '
                    'of you can buy it.',
                    style: AppText.body.copyWith(color: p.muted),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  if (isPro)
                    const _Note(
                      text:
                          'Pro is active for your family. Thank you. Manage '
                          'or cancel it in Google Play.',
                    )
                  else if (isTrial)
                    _Note(
                      text:
                          'Your free trial is active'
                          '${plan?.trialEndsAt == null ? '' : ' until ${_date(plan!.trialEndsAt!)}'}'
                          '. Everything in Pro is unlocked.',
                    ),
                  if (planFailed)
                    const PlanCheckFailed()
                  else if (plan == null ||
                      state.status == BillingStatus.loading)
                    const Padding(
                      padding: EdgeInsets.all(AppSpacing.lg),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  if (offer) ...[
                    _PlanCard(
                      title: 'Pro, yearly',
                      detail: 'Cancel any time in Google Play.',
                      price:
                          '${priceOf(BillingIds.proYearly, r'$29.99')} / year',
                      selected: _selected == BillingIds.proYearly,
                      badge: 'Best value',
                      onTap: () =>
                          setState(() => _selected = BillingIds.proYearly),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    _PlanCard(
                      title: 'Pro, monthly',
                      detail: 'Cancel any time in Google Play.',
                      price:
                          '${priceOf(BillingIds.proMonthly, r'$3.99')} / month',
                      selected: _selected == BillingIds.proMonthly,
                      onTap: () =>
                          setState(() => _selected = BillingIds.proMonthly),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                  ],
                  const _Benefit('A signed, independently checkable record'),
                  Padding(
                    padding: const EdgeInsets.only(
                      left: 26,
                      bottom: AppSpacing.sm,
                    ),
                    child: Text(
                      'Anyone can edit a screenshot. The signed record carries '
                      'a fingerprint that Fairtrail signed, and anyone can '
                      'check it on a public page without signing in. If a '
                      'single entry were changed, the check would fail.',
                      key: const Key('screenshot-note'),
                      style: AppText.caption.copyWith(color: p.muted),
                    ),
                  ),
                  const _Benefit('Unlimited receipts, every month'),
                  const _Benefit('Search your whole history'),
                  const _Benefit('Recurring reminders and custom categories'),
                  const _Benefit('More than one child'),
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
                    'The signed record proves the history has not been changed '
                    'since it was issued. It is a printable copy of the '
                    'shared record and is not legal advice.',
                    style: AppText.caption.copyWith(color: p.muted),
                  ),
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
                  if (offer && canStartTrial)
                    PillButton(
                      label: 'Start 7-day free trial',
                      variant: PillButtonVariant.amber,
                      busy: state.status == BillingStatus.purchasing,
                      onPressed: state.busy ? null : controller.startTrial,
                    ),
                  if (offer)
                    PillButton(
                      label: _selected == BillingIds.proMonthly
                          ? 'Continue with Pro, monthly'
                          : 'Continue with Pro, yearly',
                      variant: canStartTrial
                          ? PillButtonVariant.secondary
                          : PillButtonVariant.amber,
                      busy:
                          !canStartTrial &&
                          state.status == BillingStatus.purchasing,
                      onPressed: canBuy
                          ? () => controller.buy(_selected)
                          : null,
                    ),
                  if (isPro || isTrial)
                    TextButton(
                      onPressed: () => context.pop(),
                      child: const Text('Back'),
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

  /// "2 January 2027": a written month, because 2/1/2027 is 2 January to some
  /// readers and 1 February to others.
  static String _date(DateTime d) => DateFormat('d MMMM y').format(d.toLocal());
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
