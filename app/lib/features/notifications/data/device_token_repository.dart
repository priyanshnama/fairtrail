import 'package:supabase_flutter/supabase_flutter.dart';

/// Stores this phone's push token against the signed-in user.
abstract class DeviceTokenRepository {
  Future<void> register(String token);
  Future<void> unregister(String token);
}

class SupabaseDeviceTokenRepository implements DeviceTokenRepository {
  SupabaseDeviceTokenRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<void> register(String token) => _client.rpc<dynamic>(
    'register_device_token',
    params: {'device_token': token, 'device_platform': 'android'},
  );

  @override
  Future<void> unregister(String token) =>
      _client.from('device_tokens').delete().eq('token', token);
}
