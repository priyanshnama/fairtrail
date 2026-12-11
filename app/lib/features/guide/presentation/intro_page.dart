import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/atoms/page_dots.dart';
import '../../../core/design_system/atoms/pill_button.dart';
import '../../../core/design_system/tokens/app_tokens.dart';
import '../../../core/design_system/tokens/app_typography.dart';
import '../application/guide_providers.dart';
import '../data/seen_flags_store.dart';

class _IntroPage {
  const _IntroPage(this.icon, this.title, this.body);
  final IconData icon;
  final String title;
  final String body;
}

const _pages = [
  _IntroPage(
    Icons.groups_rounded,
    'One shared record',
    'Both parents see the same list of child expenses, so nobody has to dig '
        'through old messages.',
  ),
  _IntroPage(
    Icons.receipt_long_rounded,
    'Log it in seconds',
    'Add the amount, snap the receipt and pick the split. Done before you '
        'leave the shop.',
  ),
  _IntroPage(
    Icons.fact_check_outlined,
    'Approve or dispute',
    'The other parent can approve or dispute each expense. Fixes are added '
        'as new entries, so nothing is secretly edited.',
  ),
  _IntroPage(
    Icons.favorite_border_rounded,
    'Free to start',
    'Your history and balance are always free, and the other parent never '
        'has to pay. Pro removes the monthly receipt limit and adds a signed '
        'record, for the whole family.',
  ),
];

/// Swipeable welcome shown once, before the first sign-in. Skip and Get
/// started both mark it seen; the router then moves on to sign-in.
class IntroPage extends ConsumerStatefulWidget {
  const IntroPage({super.key});

  @override
  ConsumerState<IntroPage> createState() => _IntroPageState();
}

class _IntroPageState extends ConsumerState<IntroPage> {
  final _controller = PageController();
  int _index = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _finish() =>
      ref.read(seenFlagsProvider.notifier).markSeen(SeenKeys.intro);

  void _next() {
    if (_index == _pages.length - 1) {
      _finish();
    } else {
      _controller.nextPage(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final last = _index == _pages.length - 1;
    return Scaffold(
      backgroundColor: p.ground,
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: Visibility(
                  visible: !last,
                  maintainSize: true,
                  maintainAnimation: true,
                  maintainState: true,
                  child: TextButton(
                    onPressed: _finish,
                    child: Text(
                      'Skip',
                      style: AppText.bodyStrong.copyWith(color: p.muted),
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: PageView(
                controller: _controller,
                onPageChanged: (i) => setState(() => _index = i),
                children: [for (final page in _pages) _Slide(page: page)],
              ),
            ),
            PageDots(count: _pages.length, index: _index),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.gutter),
              child: PillButton(
                label: last ? 'Get started' : 'Next',
                variant: last
                    ? PillButtonVariant.amber
                    : PillButtonVariant.primary,
                onPressed: _next,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Slide extends StatelessWidget {
  const _Slide({required this.page});

  final _IntroPage page;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 200,
            height: 200,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 180,
                  height: 180,
                  decoration: BoxDecoration(
                    color: p.brandSoft,
                    shape: BoxShape.circle,
                  ),
                ),
                Container(
                  width: 110,
                  height: 110,
                  decoration: BoxDecoration(
                    color: p.brand,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(page.icon, size: 52, color: p.onBrand),
                ),
                Positioned(
                  top: 8,
                  right: 14,
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: p.accent,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                Positioned(
                  bottom: 14,
                  left: 10,
                  child: Container(
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      color: p.accentSoft,
                      shape: BoxShape.circle,
                      border: Border.all(color: p.accent),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          Semantics(
            header: true,
            child: Text(
              page.title,
              textAlign: TextAlign.center,
              style: AppText.headline.copyWith(color: p.ink),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            page.body,
            textAlign: TextAlign.center,
            style: AppText.body.copyWith(color: p.muted, fontSize: 16),
          ),
        ],
      ),
    );
  }
}
