---
title: "feat: PDF export of the ledger (FEATURES.md section 6)"
type: feat
status: active
date: 2026-12-10
---

# PDF export

## Goal
One PDF with: title page (children names, export time, record-export disclaimer, no "court-approved"/"admissible"), per-currency balance summary (`computeBalances`), table of all expenses (current values + status), one section per expense (receipt image + full timestamped event history, original and corrections), and an integrity note (`verifyChain` result + head hash). Offered from home via an "Export PDF" app-bar action.

## Decisions
- **share_plus over printing.** We already depend on `pdf` for generation. `printing` adds native print/preview plugins and its own PDF layout we do not need; we only need to hand a file to the OS share sheet (Save to Files / Drive / email). `share_plus` is the maintained, small, Flutter-Favorite option and works with `XFile.fromData`.
- **Pure-Dart builder** (`application/pdf_export_builder.dart`): takes an `ExportData` value (family, derived state, events, verification, receipt bytes by path, exportedAt, actor-label resolver) and returns `Uint8List`. No Flutter/Supabase imports; testable with plain `test`.
- **data/** owns Supabase: `ReceiptStore` (downloads bytes from private `receipts` bucket) and `PdfSharer` (share_plus). Events come from the existing `LedgerRepository.fetchEvents` (no edits to it).
- **application/export_service.dart** orchestrates: fetch events -> fold -> verifyChain -> fetch receipts (all versions' receipt paths; failures tolerated and noted) -> build.
- **export_access.dart**: exact contract file from the paywall session. Action calls `canExport()` before, `recordExport()` after success; false -> snackbar "Export is not available".
- Actors have no display names in the data model: label them "Parent A"/"Parent B" from `FamilyMember.role`; unknown -> "Unknown parent".
- Default PDF font is Helvetica (no ₹ glyph), so amounts print as `1,200.50 INR` (code, not symbol). Non-Latin text may not render; documented limitation (bundling a Unicode font is a follow-up).
- Receipt images: pdf supports JPEG/PNG only; undecodable bytes -> "Receipt could not be embedded" line.

## Units
1. `export_access.dart` (exact contract).
2. `export_data.dart` + `pdf_export_builder.dart` (+ tests: valid PDF header/EOF, disclaimer present, forbidden words absent, key figures, integrity result, multi-expense/corrections, broken chain, empty ledger).
3. `data/receipt_store.dart`, `data/pdf_sharer.dart`, `application/export_providers.dart`, `application/export_service.dart`.
4. `presentation/export_pdf_action.dart` + minimal additive edit to `home_page.dart` (+ widget test with fakes: allowed -> shares and records; denied -> snackbar, no export).
5. Verify `flutter analyze && flutter test`.

## Test notes
PDF streams are compressed by default; builder uses `PdfDocument(compress: false)` so text is searchable in tests (acceptable for production size trade-off? keep compression on via parameter `compress`, default true; tests pass false).
