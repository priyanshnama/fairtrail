import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/supabase/supabase_providers.dart';
import '../../family/application/family_providers.dart';
import '../data/invite_repository.dart';
import '../data/share_service.dart';

final inviteRepositoryProvider = Provider<InviteRepository>(
  (ref) => SupabaseInviteRepository(ref.watch(supabaseClientProvider)),
);

final shareServiceProvider = Provider<ShareService>(
  (ref) => const SharePlusShareService(),
);

/// The family's unused, unexpired invite, if one exists. Invalidate after
/// creating one.
final openInviteProvider = FutureProvider<Invite?>((ref) async {
  final family = ref.watch(familyProvider).value;
  if (family == null) return null;
  return ref.watch(inviteRepositoryProvider).fetchOpenInvite(family.id);
}, retry: (retryCount, error) => null);
