/// What Fairtrail signed when it issued a record: a fingerprint of the ledger
/// (the hash of its last event) at a moment in time. Pure data.
class RecordCertificate {
  const RecordCertificate({
    required this.id,
    required this.headSeq,
    required this.headHash,
    required this.periodStart,
    required this.periodEnd,
    required this.issuedAt,
    required this.keyId,
    required this.signedString,
    required this.signature,
    required this.verifyUrl,
  });

  final String id;

  /// Number of the last event covered; also the number of events covered.
  final int headSeq;
  final String headHash;
  final DateTime periodStart;
  final DateTime periodEnd;
  final DateTime issuedAt;
  final String keyId;

  /// Exactly the text that was signed, and its Ed25519 signature (base64url).
  final String signedString;
  final String signature;
  final String verifyUrl;

  factory RecordCertificate.fromJson(Map<String, dynamic> j) =>
      RecordCertificate(
        id: j['id'] as String,
        headSeq: (j['head_seq'] as num).toInt(),
        headHash: j['head_hash'] as String,
        periodStart: _micros(j['period_start_micros']),
        periodEnd: _micros(j['period_end_micros']),
        issuedAt: _micros(j['issued_at_micros']),
        keyId: j['key_id'] as String,
        signedString: j['signed_string'] as String,
        signature: j['signature'] as String,
        verifyUrl: j['verify_url'] as String,
      );

  static DateTime _micros(Object? v) =>
      DateTime.fromMicrosecondsSinceEpoch((v as num).toInt(), isUtc: true);
}
