import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../domain/models/family_plan.dart';

/// Plan state lives on the server. This reads it, starts the trial, and hands a
/// Play purchase to the server to verify; the app never decides who is Pro.
abstract class FamilyPlanRepository {
  Future<FamilyPlan> fetch(String familyId);

  /// Starts the family's once-only 7-day trial. Throws if already used.
  Future<FamilyPlan> startTrial(String familyId);

  /// Sends a Play purchase token for server-side verification. Returns false
  /// when Google does not confirm it as a Pro subscription.
  Future<bool> verifyPurchase(String familyId, String purchaseToken);
}

class SupabaseFamilyPlanRepository implements FamilyPlanRepository {
  SupabaseFamilyPlanRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<FamilyPlan> fetch(String familyId) async {
    final json = await _client.rpc<Map<String, dynamic>>(
      'family_plan',
      params: {'fid': familyId},
    );
    return FamilyPlan.fromJson(json);
  }

  @override
  Future<FamilyPlan> startTrial(String familyId) async {
    final json = await _client.rpc<Map<String, dynamic>>(
      'start_trial',
      params: {'fid': familyId},
    );
    return FamilyPlan.fromJson(json);
  }

  @override
  Future<bool> verifyPurchase(String familyId, String purchaseToken) async {
    try {
      await _client.functions.invoke(
        'verify-purchase',
        body: {'family_id': familyId, 'purchase_token': purchaseToken},
      );
      return true;
    } on FunctionException {
      return false;
    }
  }
}
