import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/routing/app_router.dart';
import '../../family/application/family_providers.dart';
import '../application/export_access.dart';
import '../application/export_providers.dart';

/// App-bar button that exports the family's ledger as a PDF.
class ExportPdfAction extends ConsumerStatefulWidget {
  const ExportPdfAction({super.key});

  @override
  ConsumerState<ExportPdfAction> createState() => _ExportPdfActionState();
}

class _ExportPdfActionState extends ConsumerState<ExportPdfAction> {
  bool _busy = false;

  Future<void> _export() async {
    final messenger = ScaffoldMessenger.of(context);
    final family = ref.read(familyProvider).value;
    if (family == null || _busy) return;

    setState(() => _busy = true);
    try {
      final access = ref.read(exportAccessProvider);
      if (!await access.canExport()) {
        if (!mounted) return;
        await context.push(AppRoutes.paywall);
        // Back from the paywall: only go on if they now have access.
        if (!mounted || !await access.canExport()) return;
      }
      final bytes = await ref.read(exportServiceProvider).build(family);
      await ref
          .read(pdfSharerProvider)
          .share(bytes, 'fairtrail-expense-record.pdf');
      await access.recordExport();
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not export the PDF.')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Export PDF',
      onPressed: _busy ? null : _export,
      icon: _busy
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.picture_as_pdf_outlined),
    );
  }
}
