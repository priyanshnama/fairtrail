import 'package:material_ui/material_ui.dart';

import '../atoms/amount_text.dart';
import '../atoms/category_tile.dart';
import '../atoms/pill_button.dart';
import '../atoms/status_pill.dart';
import '../molecules/accent_info_card.dart';
import '../molecules/expense_card.dart';
import '../molecules/form_field_card.dart';
import '../molecules/quick_action.dart';
import '../molecules/section_header.dart';
import '../molecules/timeline_tile.dart';
import '../organisms/app_bottom_bar.dart';
import '../organisms/hero_balance_card.dart';
import '../tokens/app_tokens.dart';

/// Every design-system widget on one scrollable page. Reachable in debug
/// builds at `/dev/design`; also built by a smoke test in both themes.
class DesignGalleryPage extends StatelessWidget {
  const DesignGalleryPage({super.key});

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: AppSpacing.md);
    return Scaffold(
      appBar: AppBar(title: const Text('Design system')),
      bottomNavigationBar: AppBottomBar(
        items: const [
          BottomBarItem(icon: Icons.home_outlined, label: 'Home'),
          BottomBarItem(icon: Icons.receipt_long_outlined, label: 'Expenses'),
          BottomBarItem(icon: Icons.search, label: 'Search'),
          BottomBarItem(icon: Icons.ios_share, label: 'Export'),
        ],
        currentIndex: 0,
        onSelected: (_) {},
        onAdd: () {},
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.gutter,
          AppSpacing.sm,
          AppSpacing.gutter,
          AppSpacing.xl + 24,
        ),
        children: [
          const HeroBalanceCard(
            title: 'The other parent owes you',
            amount: r'$6.25',
            chips: ['1 expense', 'Split 50/50'],
          ),
          gap,
          AccentInfoCard(
            title: 'Invite the other parent',
            body: 'Free for them. They can approve or dispute.',
            actionLabel: 'Share',
            onAction: () {},
          ),
          gap,
          Row(
            children: [
              for (final (i, a) in const [
                (Icons.search, 'Search'),
                (Icons.picture_as_pdf_outlined, 'Export PDF'),
                (Icons.event_repeat, 'Recurring'),
              ].indexed) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(
                  child: QuickAction(icon: a.$1, label: a.$2, onTap: () {}),
                ),
              ],
            ],
          ),
          gap,
          SectionHeader(
            title: 'Recent',
            actionLabel: 'See all',
            onAction: () {},
          ),
          gap,
          const ExpenseCard(
            title: 'Test expense',
            subtitle: 'School · Ava · Dec 10',
            amount: r'$12.50',
            status: StatusKind.pending,
            categoryIcon: Icons.school_outlined,
          ),
          const SizedBox(height: 10),
          const ExpenseCard(
            title: 'Dentist check-up',
            subtitle: 'Medical · Ava · Dec 3',
            amount: r'$85.00',
            status: StatusKind.approved,
            categoryIcon: Icons.medical_services_outlined,
            categoryTone: CategoryTone.coral,
            hasReceipt: true,
          ),
          gap,
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final k in StatusKind.values) StatusPill(kind: k),
              for (final w in const [
                'school',
                'medical',
                'clothing',
                'activities',
                'other',
                'custom:pets',
              ])
                CategoryTile.wire(w),
            ],
          ),
          gap,
          const FormFieldCard(label: 'For', value: 'Ava'),
          gap,
          const Row(
            children: [
              AmountText(r'$12.50', size: AmountSize.large),
              SizedBox(width: AppSpacing.md),
              AmountText(r'+$6.25', tone: AmountTone.positive),
              SizedBox(width: AppSpacing.md),
              AmountText(r'-$6.25', tone: AmountTone.negative),
            ],
          ),
          gap,
          const TimelineTile(
            title: 'Disputed',
            meta: 'Other parent · Dec 10, 09:12 UTC',
            note: 'I thought we agreed to split this 70/30.',
            alert: true,
          ),
          const TimelineTile(
            title: 'Created',
            meta: 'You · Dec 10, 05:04 UTC',
            details: [r'$12.50 · School'],
            isLast: true,
          ),
          PillButton(label: 'Save expense', onPressed: () {}),
          gap,
          PillButton(
            label: 'Mark as paid',
            variant: PillButtonVariant.secondary,
            onPressed: () {},
          ),
          gap,
          PillButton(
            label: 'Continue with Pro, yearly',
            variant: PillButtonVariant.amber,
            onPressed: () {},
          ),
        ],
      ),
    );
  }
}
