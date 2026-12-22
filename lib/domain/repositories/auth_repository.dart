enum AuthStatus {
  unknown,
  restoring,
  unauthenticated,
  authenticated,
  authorizationDenied,
}

class AuthFailure implements Exception {
  const AuthFailure(this.message, {this.code, this.isTransient = false});

  final String message;
  final String? code;
  final bool isTransient;

  @override
  String toString() => message;
}

class AuthSession {
  const AuthSession({
    required this.userId,
    required this.email,
    required this.accessToken,
  });

  final String userId;
  final String? email;
  final String accessToken;
}

class AdminVerificationResult {
  const AdminVerificationResult({
    required this.userId,
    required this.email,
    required this.adminProfileId,
  });

  final String userId;
  final String? email;
  final String adminProfileId;
}

abstract class AuthRepository {
  Future<void> initialize();
  Future<AuthSession> signInWithPassword({
    required String email,
    required String password,
  });
  Future<AuthSession?> refreshSession();
  Future<void> signOutLocal();
  Future<void> signOutRemoteBestEffort(String accessToken);
  Future<AuthSession?> getCurrentSession();
  Future<AdminVerificationResult> verifyAdministrator({String? accessToken});
  Stream<void> authStateChanges();
  String get statusLabel;
}
