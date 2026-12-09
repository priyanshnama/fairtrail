import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/supabase/supabase_providers.dart';
import '../../../domain/models/family.dart';
import '../../auth/application/auth_providers.dart';
import '../data/family_repository.dart';

final familyRepositoryProvider = Provider<FamilyRepository>(
  (ref) => SupabaseFamilyRepository(ref.watch(supabaseClientProvider)),
);

/// The signed-in user's family; null when signed out or not yet set up.
/// Invalidate it after creating a family so the router moves on.
final familyProvider = FutureProvider<Family?>(
  (ref) async {
    final userId = ref.watch(authUserIdProvider).value;
    if (userId == null) return null;
    return ref.watch(familyRepositoryProvider).fetchMyFamily();
  },
  retry: (retryCount, error) => null, // show errors immediately
);
