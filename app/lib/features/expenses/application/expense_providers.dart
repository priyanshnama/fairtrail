import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/supabase/supabase_providers.dart';
import '../../../domain/services/ledger_fold.dart';
import '../../family/application/family_providers.dart';
import '../data/image_picker_receipt_picker.dart';
import '../data/ledger_repository.dart';
import '../data/receipt_image.dart';

final ledgerRepositoryProvider = Provider<LedgerRepository>(
  (ref) => SupabaseLedgerRepository(ref.watch(supabaseClientProvider)),
);

final receiptPickerProvider = Provider<ReceiptPicker>(
  (ref) => ImagePickerReceiptPicker(),
);

/// The family's expenses, derived by folding its ledger. Invalidate after
/// appending an event.
final ledgerStateProvider = FutureProvider<LedgerState>((ref) async {
  final family = ref.watch(familyProvider).value;
  if (family == null) return const LedgerState(expenses: [], ignored: []);
  final events = await ref
      .watch(ledgerRepositoryProvider)
      .fetchEvents(family.id);
  return foldLedger(events);
}, retry: (retryCount, error) => null);

/// A signed link for a stored receipt, by storage path.
final receiptUrlProvider = FutureProvider.family<String, String>(
  (ref, path) => ref.watch(ledgerRepositoryProvider).receiptUrl(path),
);
