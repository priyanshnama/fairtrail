import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../design_system/gallery/design_gallery_page.dart';
import '../../features/account/presentation/delete_account_page.dart';
import '../../features/auth/presentation/splash_view.dart';
import '../../features/auth/application/auth_providers.dart';
import '../../features/auth/presentation/auth_page.dart';
import '../../features/expenses/application/expense_providers.dart';
import '../../features/billing/presentation/paywall_page.dart';
import '../../features/expenses/presentation/add_expense_page.dart';
import '../../features/expenses/presentation/expense_detail_page.dart';
import '../../features/family/application/family_providers.dart';
import '../../features/family/presentation/family_setup_page.dart';
import '../../features/guide/application/guide_providers.dart';
import '../../features/guide/data/seen_flags_store.dart';
import '../../features/guide/presentation/guide_page.dart';
import '../../features/guide/presentation/intro_page.dart';
import '../../features/home/presentation/home_page.dart';
import '../../features/invite/presentation/join_page.dart';
import '../../features/recurring/presentation/new_recurring_page.dart';
import '../../features/recurring/presentation/recurring_list_page.dart';
import '../../domain/services/recurring_schedule.dart';
import '../../features/profile/presentation/profile_page.dart';
import '../../features/search/presentation/search_page.dart';

class AppRoutes {
  const AppRoutes._();

  static const loading = '/loading';
  static const auth = '/auth';
  static const intro = '/intro';
  static const guide = '/guide';
  static const familySetup = '/family/setup';
  static const join = '/join';
  static const home = '/';
  static const addExpense = '/expenses/new';
  static String expenseDetail(String id) => '/expenses/$id';
  static String correctExpense(String id) => '/expenses/$id/correct';
  static const paywall = '/paywall';
  static const recurring = '/recurring';
  static const newRecurring = '/recurring/new';
  static const search = '/search';
  static const profile = '/profile';
  static const deleteAccount = '/account/delete';

  /// Debug-only design-system gallery.
  static const designGallery = '/dev/design';
}

/// Where a user should be, given their auth and family state.
/// Returns null when [location] is already right.
@visibleForTesting
String? redirectFor({
  required AsyncValue<String?> auth,
  required AsyncValue<dynamic> family,
  required String location,
  bool introSeen = true,
}) {
  String? goto(String target) => location == target ? null : target;

  if (auth.isLoading && !auth.hasValue) return goto(AppRoutes.loading);
  if (auth.value == null) {
    // First run: show the intro once, before the first sign-in.
    return goto(introSeen ? AppRoutes.auth : AppRoutes.intro);
  }

  if (family.isLoading && !family.hasValue) return goto(AppRoutes.loading);
  if (family.hasError) return goto(AppRoutes.loading);
  if (family.value == null) {
    // The invited parent joins instead of setting up a family of their own.
    if (location == AppRoutes.join) return null;
    // Deleting the account must be possible before any family exists.
    if (location == AppRoutes.deleteAccount) return null;
    return goto(AppRoutes.familySetup);
  }

  // Signed in with a family: keep the user off the entry screens.
  if (location == AppRoutes.auth ||
      location == AppRoutes.intro ||
      location == AppRoutes.loading ||
      location == AppRoutes.familySetup ||
      location == AppRoutes.join) {
    return AppRoutes.home;
  }
  return null;
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.listen(authUserIdProvider, (_, _) => refresh.value++);
  ref.listen(familyProvider, (_, _) => refresh.value++);
  ref.listen(seenFlagsProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: AppRoutes.loading,
    refreshListenable: refresh,
    redirect: (context, state) => redirectFor(
      auth: ref.read(authUserIdProvider),
      family: ref.read(familyProvider),
      location: state.matchedLocation,
      introSeen: ref.read(seenFlagsProvider).contains(SeenKeys.intro),
    ),
    routes: [
      GoRoute(path: AppRoutes.loading, builder: (_, _) => const _LoadingPage()),
      GoRoute(path: AppRoutes.auth, builder: (_, _) => const AuthPage()),
      GoRoute(path: AppRoutes.intro, builder: (_, _) => const IntroPage()),
      GoRoute(path: AppRoutes.guide, builder: (_, _) => const GuidePage()),
      GoRoute(
        path: AppRoutes.familySetup,
        builder: (_, _) => const FamilySetupPage(),
      ),
      GoRoute(
        path: AppRoutes.join,
        builder: (_, state) =>
            JoinPage(initialToken: state.uri.queryParameters['token']),
      ),
      GoRoute(path: AppRoutes.home, builder: (_, _) => const HomePage()),
      GoRoute(
        path: AppRoutes.addExpense,
        builder: (_, state) =>
            AddExpensePage(fromTemplate: state.extra as DueItem?),
      ),
      GoRoute(
        path: '/expenses/:id',
        builder: (_, state) =>
            ExpenseDetailPage(expenseId: state.pathParameters['id']!),
        routes: [
          GoRoute(
            path: 'correct',
            builder: (_, state) =>
                _CorrectExpenseRoute(expenseId: state.pathParameters['id']!),
          ),
        ],
      ),
      GoRoute(path: AppRoutes.paywall, builder: (_, _) => const PaywallPage()),
      GoRoute(
        path: AppRoutes.recurring,
        builder: (_, _) => const RecurringListPage(),
      ),
      GoRoute(
        path: AppRoutes.newRecurring,
        builder: (_, _) => const NewRecurringPage(),
      ),
      GoRoute(path: AppRoutes.search, builder: (_, _) => const SearchPage()),
      GoRoute(path: AppRoutes.profile, builder: (_, _) => const ProfilePage()),
      GoRoute(
        path: AppRoutes.deleteAccount,
        builder: (_, _) => const DeleteAccountPage(),
      ),
      if (kDebugMode)
        GoRoute(
          path: AppRoutes.designGallery,
          builder: (_, _) => const DesignGalleryPage(),
        ),
    ],
  );
});

/// Looks the expense up, then shows the form in correction mode.
class _CorrectExpenseRoute extends ConsumerWidget {
  const _CorrectExpenseRoute({required this.expenseId});

  final String expenseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(ledgerStateProvider).value;
    if (state == null) return const _LoadingPage();
    for (final e in state.expenses) {
      if (e.id == expenseId) return AddExpensePage(correcting: e);
    }
    return const Scaffold(body: Center(child: Text('Expense not found.')));
  }
}

class _LoadingPage extends ConsumerWidget {
  const _LoadingPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // A failed family load parks the user here; offer a retry.
    final failed = ref.watch(familyProvider).hasError;
    return SplashView(
      failed: failed,
      onRetry: () => ref.invalidate(familyProvider),
    );
  }
}
