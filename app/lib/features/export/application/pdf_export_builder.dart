import 'dart:typed_data';

import 'package:barcode/barcode.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../domain/events/event_type.dart';
import '../../../domain/events/hash_chain.dart';
import '../../../domain/events/ledger_event.dart';
import '../../../domain/models/expense.dart';
import '../../../domain/models/expense_category.dart';
import '../../../domain/models/family.dart';
import '../../../domain/services/balance_calculator.dart';
import 'export_data.dart';

/// Wording on the title page. Deliberately makes no claim about legal weight.
const exportDisclaimer =
    'This document is an export of the expense records kept in Fairtrail. '
    'It is a record of what was logged and when. It is not legal advice and '
    'is not proof of anything by itself.';

/// Builds the export PDF. Pure Dart: no Flutter or Supabase.
///
/// [compress] is on for real use; tests turn it off to search the text.
Future<Uint8List> buildExportPdf(ExportData data, {bool compress = true}) {
  final doc = pw.Document(
    compress: compress,
    title: 'Fairtrail expense record',
    creator: 'Fairtrail',
  );
  final labels = _Labels(data.family);

  doc.addPage(_titlePage(data, labels));
  doc.addPage(_signaturePage(data));
  doc.addPage(_summaryPage(data, labels));
  for (final e in data.state.expenses) {
    doc.addPage(_expensePage(data, labels, e));
  }
  doc.addPage(_integrityPage(data));
  doc.addPage(_appendixPage(data));
  return doc.save();
}

// ---- formatting ----------------------------------------------------------

/// "1,250.50 USD". Uses the currency code: the built-in PDF font lacks some
/// currency symbols (for example the rupee sign).
String formatAmount(int minor, String currency) {
  final negative = minor < 0;
  final abs = minor.abs();
  final whole = (abs ~/ 100).toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );
  final cents = (abs % 100).toString().padLeft(2, '0');
  return '${negative ? '-' : ''}$whole.$cents $currency';
}

String _two(int n) => n.toString().padLeft(2, '0');

String formatDate(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';

String formatTimestamp(DateTime t) {
  final u = t.toUtc();
  return '${formatDate(u)} ${_two(u.hour)}:${_two(u.minute)}:${_two(u.second)}'
      ' UTC';
}

String statusLabel(ExpenseStatus s) => switch (s) {
  ExpenseStatus.pending => 'Pending',
  ExpenseStatus.approved => 'Approved',
  ExpenseStatus.disputed => 'Disputed',
  ExpenseStatus.paid => 'Paid',
};

class _Labels {
  _Labels(this.family);
  final Family family;

  String parent(String userId) {
    for (final m in family.members) {
      if (m.userId == userId) {
        return m.role == ParentRole.parentA ? 'Parent A' : 'Parent B';
      }
    }
    return 'Unknown parent';
  }

  String child(String id) {
    for (final c in family.children) {
      if (c.id == id) return c.name;
    }
    return 'Unknown child';
  }
}

String _title(Expense e) => e.current.description ?? e.current.categoryName;

// ---- pages ---------------------------------------------------------------

pw.Page _titlePage(ExportData data, _Labels labels) {
  final names = data.family.children.map((c) => c.name).join(', ');
  return pw.Page(
    build: (_) => pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.SizedBox(height: 80),
        pw.Text(
          'Fairtrail expense record',
          style: pw.TextStyle(fontSize: 28, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 24),
        _kv('Children', names.isEmpty ? 'None listed' : names),
        _kv(
          'Default split',
          'Parent A ${data.family.defaultSplitA}% / '
              'Parent B ${100 - data.family.defaultSplitA}%',
        ),
        _kv('Exported', formatTimestamp(data.exportedAt)),
        _kv('Expenses', '${data.state.expenses.length}'),
        _kv('Ledger events', '${data.events.length}'),
        pw.SizedBox(height: 32),
        pw.Text('About this document', style: _h2),
        pw.SizedBox(height: 6),
        pw.Text(exportDisclaimer),
      ],
    ),
  );
}

pw.Widget _kv(String k, String v) => pw.Padding(
  padding: const pw.EdgeInsets.only(bottom: 4),
  child: pw.Row(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.SizedBox(
        width: 110,
        child: pw.Text(k, style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
      ),
      pw.Expanded(child: pw.Text(v)),
    ],
  ),
);

final _h2 = pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold);

pw.MultiPage _summaryPage(ExportData data, _Labels labels) {
  final balances = computeBalances(data.state.expenses);
  final expenses = data.state.expenses;
  return pw.MultiPage(
    build: (_) => [
      pw.Text('Balance summary', style: _h2),
      pw.SizedBox(height: 6),
      if (balances.isEmpty) pw.Text('No expenses have been logged.'),
      for (final b in balances) pw.Text(_balanceLine(b, labels)),
      pw.SizedBox(height: 4),
      pw.Text(
        'Pending and approved expenses count towards the balance. Paid '
        'expenses are settled. Disputed expenses are held out until resolved.',
        style: const pw.TextStyle(fontSize: 9),
      ),
      pw.SizedBox(height: 18),
      pw.Text('All expenses', style: _h2),
      pw.SizedBox(height: 6),
      if (expenses.isNotEmpty)
        pw.TableHelper.fromTextArray(
          headerStyle: pw.TextStyle(
            fontWeight: pw.FontWeight.bold,
            fontSize: 9,
          ),
          cellStyle: const pw.TextStyle(fontSize: 9),
          headers: const [
            '#',
            'Date',
            'Child',
            'Description',
            'Amount',
            'Payer share',
            'Paid by',
            'Status',
          ],
          data: [
            for (var i = 0; i < expenses.length; i++)
              [
                '${i + 1}',
                formatDate(expenses[i].current.date),
                labels.child(expenses[i].current.childId),
                _title(expenses[i]),
                formatAmount(
                  expenses[i].current.amountMinor,
                  expenses[i].current.currency,
                ),
                '${expenses[i].current.payerSharePercent}%',
                labels.parent(expenses[i].payerId),
                statusLabel(expenses[i].status) +
                    (expenses[i].wasCorrected ? ' (corrected)' : ''),
              ],
          ],
        ),
    ],
  );
}

String _balanceLine(Balance b, _Labels labels) {
  final disputed = b.disputedMinor > 0
      ? ' Disputed and held out: ${formatAmount(b.disputedMinor, b.currency)}.'
      : '';
  if (b.isSettled) return '${b.currency}: settled.$disputed';
  final owed = formatAmount(b.amountMinor, b.currency);
  final to = labels.parent(b.creditorId!);
  final from = b.debtorId == null
      ? 'the other parent'
      : labels.parent(b.debtorId!);
  return '${b.currency}: $from owes $to $owed.$disputed';
}

pw.MultiPage _expensePage(ExportData data, _Labels labels, Expense e) {
  final number = data.state.expenses.indexOf(e) + 1;
  final v = e.current;
  final events = data.events.where((x) => x.expenseId == e.id).toList()
    ..sort((a, b) => a.seq.compareTo(b.seq));
  final acceptedIds = {for (final x in e.events) x.id};

  return pw.MultiPage(
    build: (_) => [
      pw.Text('Expense $number: ${_title(e)}', style: _h2),
      pw.SizedBox(height: 6),
      _kv('Amount', formatAmount(v.amountMinor, v.currency)),
      _kv('Date', formatDate(v.date)),
      _kv('Child', labels.child(v.childId)),
      _kv('Category', v.categoryName),
      _kv('Paid by', labels.parent(e.payerId)),
      _kv(
        'Split',
        'Payer ${v.payerSharePercent}% / other parent '
            '${100 - v.payerSharePercent}% '
            '(other parent owes ${formatAmount(e.otherParentShareMinor, v.currency)})',
      ),
      _kv('Status', statusLabel(e.status)),
      if (e.disputeReason != null) _kv('Dispute reason', e.disputeReason!),
      pw.SizedBox(height: 10),
      pw.Text('Receipt', style: _h2),
      pw.SizedBox(height: 4),
      ..._receipts(data, e),
      pw.SizedBox(height: 10),
      pw.Text('History (server timestamps)', style: _h2),
      pw.SizedBox(height: 4),
      for (final ev in events)
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 5),
          child: pw.Text(
            _eventLine(ev, labels, accepted: acceptedIds.contains(ev.id)),
          ),
        ),
    ],
  );
}

List<pw.Widget> _receipts(ExportData data, Expense e) {
  // The current receipt, plus earlier ones if a correction replaced it.
  final paths = <String>[];
  for (final v in e.versions.reversed) {
    final p = v.receiptPath;
    if (p != null && !paths.contains(p)) paths.add(p);
  }
  if (paths.isEmpty) return [pw.Text('No receipt attached.')];

  final out = <pw.Widget>[];
  for (final p in paths) {
    final bytes = data.receipts[p];
    pw.Widget? image;
    if (bytes != null) {
      try {
        image = pw.Image(
          pw.MemoryImage(bytes),
          height: 320,
          fit: pw.BoxFit.contain,
        );
      } catch (_) {
        image = null;
      }
    }
    out.add(image ?? pw.Text('Receipt could not be embedded (file: $p).'));
    out.add(pw.SizedBox(height: 6));
  }
  return out;
}

String _eventLine(LedgerEvent ev, _Labels labels, {required bool accepted}) {
  final who = labels.parent(ev.actorId);
  final when = formatTimestamp(ev.createdAt);
  final p = _safePayload(ev);
  final String what;
  switch (ev.type) {
    case EventType.expenseCreated:
      what = 'logged the expense (${_values(p)})';
    case EventType.expenseCorrected:
      what = 'corrected the expense, new values: ${_values(p)}';
    case EventType.approved:
      what = 'approved the expense';
    case EventType.disputed:
      what = 'disputed the expense. Reason: ${p['reason'] ?? 'none given'}';
    case EventType.markedPaid:
      what = 'marked their share as paid';
  }
  final note = accepted ? '' : ' [recorded but had no effect]';
  return '#${ev.seq}  $when  $who $what$note';
}

Map<String, dynamic> _safePayload(LedgerEvent ev) {
  try {
    return ev.payloadMap;
  } catch (_) {
    return const {};
  }
}

String _values(Map<String, dynamic> p) {
  final amount = p['amount_minor'];
  final currency = p['currency'];
  final parts = <String>[
    if (amount is int && currency is String) formatAmount(amount, currency),
    if (p['date'] is String) 'date ${p['date']}',
    if (p['category'] is String)
      CategoryRef.resolve(
        p['category'] as String,
        label: p['category_label'] is String
            ? p['category_label'] as String
            : null,
      ).label,
    if (p['payer_share_percent'] is int)
      'payer share ${p['payer_share_percent']}%',
    if (p['description'] is String && (p['description'] as String).isNotEmpty)
      '"${p['description']}"',
  ];
  return parts.join(', ');
}

pw.MultiPage _integrityPage(ExportData data) {
  final v = data.verification;
  return pw.MultiPage(
    build: (_) => [
      pw.Text('Integrity note', style: _h2),
      pw.SizedBox(height: 6),
      pw.Text(
        'Every entry in the ledger is linked to the one before it by a '
        'cryptographic hash, and entries cannot be edited or deleted. '
        'This export re-checked that chain over all '
        '${data.events.length} entries when it was made.',
      ),
      pw.SizedBox(height: 8),
      if (v.isValid) ...[
        pw.Text('Result: chain verified. No entry has been altered.'),
        pw.SizedBox(height: 4),
        pw.Text(
          'Head hash: ${v.headHash}',
          style: const pw.TextStyle(fontSize: 8),
        ),
      ] else
        pw.Text(
          'Result: chain check FAILED at entry #${v.brokenAtSeq}: '
          '${v.reason}. Treat this export with caution.',
        ),
      if (data.state.ignored.isNotEmpty) ...[
        pw.SizedBox(height: 10),
        pw.Text(
          'Entries recorded but not applied (${data.state.ignored.length}):',
        ),
        for (final i in data.state.ignored)
          pw.Text('#${i.event.seq}: ${i.reason}'),
      ],
    ],
  );
}

// ---- signed record -------------------------------------------------------

/// Wording for the signature page. "Tamper-evident" and "independently
/// verifiable" are the claims; it never says the record is court-approved or
/// admissible.
const signatureExplanation =
    'Fairtrail signed the fingerprint of this ledger when this record was '
    'issued. The fingerprint is the hash of the last entry, which depends on '
    'every entry before it, so the record is tamper-evident: if any entry '
    'were changed, added or removed, the fingerprint would no longer match. '
    'Anyone can check the signature and the fingerprint on the verification '
    'page without signing in. The signature does not say that what was '
    'logged is true, only that the history listed here is unchanged since it '
    'was issued.';

pw.Page _signaturePage(ExportData data) {
  final c = data.certificate;
  return pw.Page(
    build: (_) => pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          'Signed record',
          style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 10),
        pw.Text(signatureExplanation),
        pw.SizedBox(height: 14),
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.BarcodeWidget(
              barcode: Barcode.qrCode(),
              data: c.verifyUrl,
              width: 110,
              height: 110,
            ),
            pw.SizedBox(width: 14),
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text('Verify this record', style: _h2),
                  pw.SizedBox(height: 4),
                  pw.Text('Scan the code or open:'),
                  pw.Text(c.verifyUrl, style: const pw.TextStyle(fontSize: 8)),
                ],
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 14),
        _kv('Certificate', c.id),
        _kv('Events covered', '${c.headSeq}'),
        _kv(
          'Period',
          '${formatTimestamp(c.periodStart)} to ${formatTimestamp(c.periodEnd)}',
        ),
        _kv('Issued', formatTimestamp(c.issuedAt)),
        _kv('Signing key', c.keyId),
        pw.SizedBox(height: 6),
        pw.Text(
          'Fingerprint',
          style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
        ),
        pw.Text(c.headHash, style: _mono),
        pw.SizedBox(height: 6),
        pw.Text(
          'Signed text',
          style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
        ),
        pw.Text(c.signedString, style: _mono),
        pw.SizedBox(height: 6),
        pw.Text(
          'Signature (Ed25519)',
          style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
        ),
        pw.Text(c.signature, style: _mono),
      ],
    ),
  );
}

final _mono = pw.TextStyle(font: pw.Font.courier(), fontSize: 7);

/// Splits one hash-input line into pieces that fit the page. Every piece but
/// the last ends with a backslash, which the verify page strips and joins on.
/// A hash input always ends with `}` (the payload), so the last piece never
/// carries a marker.
List<String> appendixSegments(String input, {int width = 100}) {
  if (input.length <= width) return [input];
  final out = <String>[];
  for (var i = 0; i < input.length; i += width) {
    final end = i + width < input.length ? i + width : input.length;
    out.add(input.substring(i, end) + (end < input.length ? '\\' : ''));
  }
  return out;
}

pw.MultiPage _appendixPage(ExportData data) => pw.MultiPage(
  build: (_) => [
    pw.Text('Verification appendix', style: _h2),
    pw.SizedBox(height: 6),
    pw.Text(
      'One entry per line group: the exact text that is hashed for each ledger '
      'entry, in order. A line ending in a backslash continues on the next '
      'line. Paste these lines into the verification page to recompute the '
      'chain in your browser and compare it with the fingerprint above.',
    ),
    pw.SizedBox(height: 8),
    for (final e in data.events) ...[
      for (final line in appendixSegments(eventHashInput(e)))
        pw.Text(line, style: _mono),
      pw.SizedBox(height: 3),
    ],
  ],
);
