import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'hash_chain.dart';

/// Hex SHA-256 of a receipt image. It goes into the event payload, so a
/// receipt that is later swapped no longer matches the hashed ledger entry.
String receiptSha256(Uint8List bytes) => sha256.convert(bytes).toString();

/// Builds the canonical payload text for an `expense_created` event.
///
/// [date] is the calendar day the expense happened (not when it was logged;
/// the server records that). Optional fields are left out when empty.
String buildExpensePayload({
  required int amountMinor,
  required String currency,
  required DateTime date,
  required String childId,
  required String category,
  String? categoryLabel,
  required int payerSharePercent,
  String? description,
  String? receiptHash,
  String? recurringTemplateId,
  DateTime? recurringDueDate,
}) {
  String two(int n) => n.toString().padLeft(2, '0');
  final trimmed = description?.trim();
  final note = (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  return canonicalJson({
    'amount_minor': amountMinor,
    'currency': currency,
    'date':
        '${date.year.toString().padLeft(4, '0')}-${two(date.month)}-${two(date.day)}',
    'child_id': childId,
    'category': category,
    'category_label': ?(category.startsWith('custom:')
        ? categoryLabel?.trim()
        : null),
    'payer_share_percent': payerSharePercent,
    'description': ?note,
    'receipt_sha256': ?receiptHash,
    'recurring_template_id': ?recurringTemplateId,
    'recurring_due_date': ?(recurringDueDate == null
        ? null
        : '${recurringDueDate.year.toString().padLeft(4, '0')}-'
              '${two(recurringDueDate.month)}-${two(recurringDueDate.day)}'),
  });
}

/// Payload for `approved` and `marked_paid`: no fields, the event type and
/// `ref_event_id` say everything.
String buildEmptyPayload() => canonicalJson(<String, Object?>{});

/// Payload for `disputed`. The reason is required and kept verbatim (trimmed).
String buildDisputePayload(String reason) =>
    canonicalJson({'reason': reason.trim()});
