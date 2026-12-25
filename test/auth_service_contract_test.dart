import 'package:flutter_test/flutter_test.dart';
import 'package:soma_smart_resource_mananger/core/config/supabase_config.dart';

void main() {
  test('admin auth endpoint contract uses staging function URLs and no secrets', () {
    expect(SupabaseConfig.adminSessionFunctionUrl, '${SupabaseConfig.url}/functions/v1/admin-session');
    expect(SupabaseConfig.adminLogoutFunctionUrl, '${SupabaseConfig.url}/functions/v1/admin-logout');
    expect(SupabaseConfig.projectRef, isNotEmpty);
    expect(SupabaseConfig.url, startsWith('https://'));
    expect(SupabaseConfig.anonKey, isNotEmpty);
    // Public publishable/anon key is expected; service-role key must never appear.
    expect(SupabaseConfig.anonKey.toLowerCase().contains('service_role'), isFalse);
  });

  test('password recovery callback config is explicit and non-secret', () {
    expect(SupabaseConfig.authCallbackUrl, isNotEmpty);
    expect(SupabaseConfig.authCallbackUrl, contains('://login-callback'));
    expect(SupabaseConfig.authCallbackUrl.contains('service_role'), isFalse);
  });
}
