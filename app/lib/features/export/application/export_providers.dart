import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/supabase/supabase_providers.dart';
import '../../expenses/application/expense_providers.dart';
import '../data/certificate_repository.dart';
import '../data/pdf_sharer.dart';
import '../data/receipt_store.dart';
import 'export_service.dart';

final receiptStoreProvider = Provider<ReceiptStore>(
  (ref) => SupabaseReceiptStore(ref.watch(supabaseClientProvider)),
);

final certificateRepositoryProvider = Provider<CertificateRepository>(
  (ref) => SupabaseCertificateRepository(ref.watch(supabaseClientProvider)),
);

final pdfSharerProvider = Provider<PdfSharer>(
  (ref) => const SharePlusPdfSharer(),
);

final exportServiceProvider = Provider<ExportService>(
  (ref) => ExportService(
    ledger: ref.watch(ledgerRepositoryProvider),
    receipts: ref.watch(receiptStoreProvider),
    certificates: ref.watch(certificateRepositoryProvider),
  ),
);
