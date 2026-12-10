import 'package:flutter_riverpod/flutter_riverpod.dart';

/// THE single switch for who may use full history search.
///
/// Free for now. FEATURES.md lists search as a Pro benefit; to gate it, change
/// the body to `ref.watch(billingControllerProvider).entitlement.isPro`
/// (import `features/billing/application/billing_controller.dart`). The
/// search page already shows a locked state with a link to the paywall when
/// this is false. Logging, receipts, balance, approve and dispute never read
/// it and stay free.
final canSearchHistoryProvider = Provider<bool>((ref) => true);
