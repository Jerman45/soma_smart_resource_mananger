import '../../domain/repositories/auth_repository.dart';

/// Placeholder auth service (not used by production flow).
class NoopAuthService implements AuthRepository {
  const NoopAuthService();

  @override
  Future<void> initialize() async {}

  @override
  Future<AuthSession> signInWithPassword({required String email, required String password}) {
    throw const AuthFailure('Authentication not configured.');
  }

  @override
  Future<void> requestPasswordResetEmail({required String email}) async {
    throw const AuthFailure('Authentication not configured.');
  }

  @override
  Future<void> updatePassword({required String newPassword}) async {
    throw const AuthFailure('Authentication not configured.');
  }

  @override
  Future<void> handleAuthCallbackUri(Uri uri) async {
    throw const AuthFailure('Authentication not configured.');
  }

  @override
  Future<AuthSession?> refreshSession() async => null;

  @override
  Future<void> signOutLocal() async {}

  @override
  Future<void> signOutRemoteBestEffort(String accessToken) async {}

  @override
  Future<AuthSession?> getCurrentSession() async => null;

  @override
  Future<AdminVerificationResult> verifyAdministrator({String? accessToken}) {
    throw const AuthFailure('Authentication not configured.');
  }

  @override
  Stream<AuthEvent> authEvents() => const Stream<AuthEvent>.empty();

  @override
  String get statusLabel => 'Not connected';
}
