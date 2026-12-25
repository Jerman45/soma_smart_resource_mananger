enum AuthStatus {
  unknown,
  restoring,
  unauthenticated,
  authenticated,
  authorizationDenied,
}

class AuthFailure implements Exception {
  const AuthFailure(
    this.message, {
    this.code,
    this.isTransient = false,
    this.diagnosticCode,
  });

  final String message;
  final String? code;
  final bool isTransient;
  final String? diagnosticCode;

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

enum AuthEventType {
  signedIn,
  signedOut,
  tokenRefreshed,
  passwordRecovery,
  userUpdated,
  unknown,
}

class AuthEvent {
  const AuthEvent(this.type);
  final AuthEventType type;
}

abstract class AuthRepository {
  Future<void> initialize();
  Future<AuthSession> signInWithPassword({
    required String email,
    required String password,
  });
  Future<void> requestPasswordResetEmail({required String email});
  Future<void> updatePassword({required String newPassword});
  Future<void> handleAuthCallbackUri(Uri uri);
  Future<AuthSession?> refreshSession();
  Future<void> signOutLocal();
  Future<void> signOutRemoteBestEffort(String accessToken);
  Future<AuthSession?> getCurrentSession();
  Future<AdminVerificationResult> verifyAdministrator({String? accessToken});
  Stream<AuthEvent> authEvents();
  String get statusLabel;
}
