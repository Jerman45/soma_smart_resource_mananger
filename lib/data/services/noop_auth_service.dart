import '../../domain/repositories/auth_repository.dart';

/// Placeholder auth service.
///
/// This intentionally does NOT grant admin access and does NOT call the backend.
/// Real Supabase Edge Function authentication should be connected here after the
/// staging ADMIN_PROFILE_ID configuration issue is resolved.
class NoopAuthService implements AuthRepository {
  const NoopAuthService();

  @override
  Future<bool> isAuthenticated() async => false;

  @override
  Future<void> signOut() async {}

  @override
  String get statusLabel => 'Not connected (backend auth pending)';
}
