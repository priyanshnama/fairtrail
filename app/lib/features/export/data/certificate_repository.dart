import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../domain/models/record_certificate.dart';

/// The ledger moved on between reading it and asking for a certificate.
class StaleHeadException implements Exception {
  const StaleHeadException(this.currentHeadSeq);
  final int currentHeadSeq;
}

/// The server says this family has no Pro or trial.
class PlanRequiredException implements Exception {
  const PlanRequiredException();
}

/// Asks the server to sign the ledger's current head. Only Pro and trial
/// families get a certificate.
abstract class CertificateRepository {
  Future<RecordCertificate> issue({
    required String familyId,
    required int headSeq,
  });
}

class SupabaseCertificateRepository implements CertificateRepository {
  SupabaseCertificateRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<RecordCertificate> issue({
    required String familyId,
    required int headSeq,
  }) async {
    try {
      final res = await _client.functions.invoke(
        'issue-record',
        body: {'family_id': familyId, 'head_seq': headSeq},
      );
      return RecordCertificate.fromJson(
        Map<String, dynamic>.from(res.data as Map),
      );
    } on FunctionException catch (e) {
      final details = e.details;
      if (e.status == 409 && details is Map) {
        throw StaleHeadException((details['current_head_seq'] as num).toInt());
      }
      if (e.status == 402) throw const PlanRequiredException();
      rethrow;
    }
  }
}
