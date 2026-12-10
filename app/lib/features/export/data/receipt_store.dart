import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

/// Reads receipt files from the private `receipts` bucket.
abstract class ReceiptStore {
  /// The file's bytes, or null if it cannot be fetched.
  Future<Uint8List?> download(String path);
}

class SupabaseReceiptStore implements ReceiptStore {
  SupabaseReceiptStore(this._client);
  final SupabaseClient _client;

  @override
  Future<Uint8List?> download(String path) async {
    try {
      return await _client.storage.from('receipts').download(path);
    } catch (_) {
      return null;
    }
  }
}
