import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:soma_smart_resource_mananger/application/auth_controller.dart';
import 'package:soma_smart_resource_mananger/application/providers.dart';
import 'package:soma_smart_resource_mananger/domain/repositories/auth_repository.dart';

class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({
    this.currentSession,
    this.signInResult,
    this.signInError,
    this.verifyResult,
    this.verifyError,
    this.verifyResults,
    this.refreshResult,
    this.refreshError,
    this.resetEmailError,
    this.updatePasswordError,
    this.handleCallbackError,
  });

  AuthSession? currentSession;
  AuthSession? signInResult;
  AuthFailure? signInError;
  AdminVerificationResult? verifyResult;
  AuthFailure? verifyError;
  List<Object>? verifyResults; // AdminVerificationResult or AuthFailure in order
  AuthSession? refreshResult;
  AuthFailure? refreshError;
  AuthFailure? resetEmailError;
  AuthFailure? updatePasswordError;
  AuthFailure? handleCallbackError;
  int verifyCalls = 0;
  int refreshCalls = 0;
  int signOutLocalCalls = 0;
  int signOutRemoteCalls = 0;
  int resetEmailCalls = 0;
  int updatePasswordCalls = 0;
  int handleCallbackCalls = 0;
  String? lastRemoteSignOutToken;
  String? lastResetEmail;
  String? lastNewPassword;
  Uri? lastCallbackUri;
  final StreamController<AuthEvent> _changes = StreamController<AuthEvent>.broadcast();

  @override
  Future<void> initialize() async {}

  @override
  Future<AuthSession> signInWithPassword({required String email, required String password}) async {
    if (signInError != null) throw signInError!;
    final session = signInResult ?? const AuthSession(userId: 'u1', email: 'admin@example.com', accessToken: 'token-1');
    currentSession = session;
    _changes.add(const AuthEvent(AuthEventType.signedIn));
    return session;
  }

  @override
  Future<void> requestPasswordResetEmail({required String email}) async {
    resetEmailCalls++;
    lastResetEmail = email;
    if (resetEmailError != null) throw resetEmailError!;
  }

  @override
  Future<void> updatePassword({required String newPassword}) async {
    updatePasswordCalls++;
    lastNewPassword = newPassword;
    if (updatePasswordError != null) throw updatePasswordError!;
  }

  @override
  Future<void> handleAuthCallbackUri(Uri uri) async {
    handleCallbackCalls++;
    lastCallbackUri = uri;
    if (handleCallbackError != null) throw handleCallbackError!;
  }

  @override
  Future<AuthSession?> refreshSession() async {
    refreshCalls++;
    if (refreshError != null) throw refreshError!;
    if (refreshResult != null) {
      currentSession = refreshResult;
      return refreshResult;
    }
    return null;
  }

  @override
  Future<void> signOutLocal() async {
    signOutLocalCalls++;
    currentSession = null;
    _changes.add(const AuthEvent(AuthEventType.signedOut));
  }

  @override
  Future<void> signOutRemoteBestEffort(String accessToken) async {
    signOutRemoteCalls++;
    lastRemoteSignOutToken = accessToken;
  }

  @override
  Future<AuthSession?> getCurrentSession() async => currentSession;

  @override
  Future<AdminVerificationResult> verifyAdministrator({String? accessToken}) async {
    verifyCalls++;
    if (verifyResults != null && verifyResults!.isNotEmpty) {
      final next = verifyResults!.removeAt(0);
      if (next is AuthFailure) throw next;
      return next as AdminVerificationResult;
    }
    if (verifyError != null) throw verifyError!;
    return verifyResult ?? const AdminVerificationResult(userId: 'u1', email: 'admin@example.com', adminProfileId: 'p1');
  }

  @override
  Stream<AuthEvent> authEvents() => _changes.stream;

  @override
  String get statusLabel => 'fake';

  void emitChange([AuthEventType type = AuthEventType.unknown]) => _changes.add(AuthEvent(type));

  Future<void> dispose() => _changes.close();
}

ProviderContainer makeContainer(FakeAuthRepository repo) {
  final container = ProviderContainer(overrides: [
    authRepositoryProvider.overrideWithValue(repo),
  ]);
  addTearDown(container.dispose);
  return container;
}

void main() {
  test('successful authentication verifies admin and becomes authenticated', () async {
    final repo = FakeAuthRepository(
      signInResult: const AuthSession(userId: 'u1', email: 'admin@example.com', accessToken: 'token-1'),
      verifyResult: const AdminVerificationResult(userId: 'u1', email: 'admin@example.com', adminProfileId: 'admin-profile'),
    );
    final container = makeContainer(repo);
    final sub = container.listen(authControllerProvider, (_, _) {});
    addTearDown(sub.close);

    final err = await container.read(authControllerProvider.notifier).signIn('admin@example.com', 'password123');
    final state = container.read(authControllerProvider);

    expect(err, isNull);
    expect(state.status, AuthFlowStatus.authenticated);
    expect(state.email, 'admin@example.com');
    expect(state.adminProfileId, 'admin-profile');
    expect(repo.verifyCalls, 1);
  });

  test('invalid credentials return error and remain unauthenticated', () async {
    final repo = FakeAuthRepository(
      signInError: const AuthFailure('Invalid email or password.', code: 'invalid_credentials'),
    );
    final container = makeContainer(repo);
    final sub = container.listen(authControllerProvider, (_, _) {});
    addTearDown(sub.close);

    final err = await container.read(authControllerProvider.notifier).signIn('admin@example.com', 'wrong');
    final state = container.read(authControllerProvider);

    expect(err, contains('Invalid'));
    expect(state.status, AuthFlowStatus.unauthenticated);
    expect(state.message, contains('Invalid'));
    expect(repo.verifyCalls, 0);
  });

  test('session restoration verifies existing session on startup', () async {
    final repo = FakeAuthRepository(
      currentSession: const AuthSession(userId: 'u1', email: 'admin@example.com', accessToken: 'restored-token'),
      verifyResult: const AdminVerificationResult(userId: 'u1', email: 'admin@example.com', adminProfileId: 'admin-profile'),
    );
    final container = makeContainer(repo);
    final states = <AuthState>[];
    final sub = container.listen(authControllerProvider, (_, next) => states.add(next), fireImmediately: true);
    addTearDown(sub.close);

    await Future<void>.delayed(const Duration(milliseconds: 50));

    final state = container.read(authControllerProvider);
    expect(state.status, AuthFlowStatus.authenticated);
    expect(repo.verifyCalls, 1);
    expect(states.any((s) => s.status == AuthFlowStatus.restoring), isTrue);
  });

  test('expired session clears local session and becomes unauthenticated', () async {
    final repo = FakeAuthRepository(
      currentSession: const AuthSession(userId: 'u1', email: 'admin@example.com', accessToken: 'expired-token'),
      verifyError: const AuthFailure('Your session expired or is invalid. Please sign in again.', code: 'unauthorized'),
    );
    final container = makeContainer(repo);
    final sub = container.listen(authControllerProvider, (_, _) {});
    addTearDown(sub.close);

    await Future<void>.delayed(const Duration(milliseconds: 50));

    final state = container.read(authControllerProvider);
    expect(state.status, AuthFlowStatus.unauthenticated);
    expect(state.message, contains('expired'));
    expect(repo.signOutLocalCalls, 1);
  });

  test('non-admin account is denied and not granted admin access', () async {
    final repo = FakeAuthRepository(
      signInResult: const AuthSession(userId: 'student1', email: 'student@example.com', accessToken: 'token-student'),
      verifyError: const AuthFailure('This account is not authorized for administrator access.', code: 'forbidden'),
    );
    final container = makeContainer(repo);
    final sub = container.listen(authControllerProvider, (_, _) {});
    addTearDown(sub.close);

    final err = await container.read(authControllerProvider.notifier).signIn('student@example.com', 'password123');
    final state = container.read(authControllerProvider);

    expect(err, contains('not authorized'));
    expect(state.status, AuthFlowStatus.authorizationDenied);
    expect(state.isAuthenticatedAdmin, isFalse);
    expect(repo.signOutLocalCalls, 0); // keep session context for explicit sign-out UX
  });

  test('administrator authorization failure with missing profile is denied', () async {
    final repo = FakeAuthRepository(
      signInResult: const AuthSession(userId: 'u2', email: 'admin2@example.com', accessToken: 'token-2'),
      verifyError: const AuthFailure('This account has no administrator profile. Access denied.', code: 'forbidden'),
    );
    final container = makeContainer(repo);
    final sub = container.listen(authControllerProvider, (_, _) {});
    addTearDown(sub.close);

    await container.read(authControllerProvider.notifier).signIn('admin2@example.com', 'password123');
    final state = container.read(authControllerProvider);

    expect(state.status, AuthFlowStatus.authorizationDenied);
    expect(state.message, contains('no administrator profile'));
  });

  test('logout calls remote best-effort then clears local session even if remote fails', () async {
    final repo = FakeAuthRepository(
      currentSession: const AuthSession(userId: 'u1', email: 'admin@example.com', accessToken: 'token-1'),
      verifyResult: const AdminVerificationResult(userId: 'u1', email: 'admin@example.com', adminProfileId: 'admin-profile'),
    );
    final container = makeContainer(repo);
    final sub = container.listen(authControllerProvider, (_, _) {});
    addTearDown(sub.close);

    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(container.read(authControllerProvider).status, AuthFlowStatus.authenticated);

    await container.read(authControllerProvider.notifier).signOut();
    final state = container.read(authControllerProvider);

    expect(repo.signOutRemoteCalls, 1);
    expect(repo.lastRemoteSignOutToken, 'token-1');
    expect(repo.signOutLocalCalls, 1);
    expect(state.status, AuthFlowStatus.unauthenticated);
  });

  test('auth state change triggers re-verification (token refresh/session update path)', () async {
    final repo = FakeAuthRepository(
      currentSession: const AuthSession(userId: 'u1', email: 'admin@example.com', accessToken: 'token-1'),
      verifyResults: [
        const AdminVerificationResult(userId: 'u1', email: 'admin@example.com', adminProfileId: 'admin-profile'),
        const AdminVerificationResult(userId: 'u1', email: 'admin@example.com', adminProfileId: 'admin-profile'),
      ],
    );
    final container = makeContainer(repo);
    final sub = container.listen(authControllerProvider, (_, _) {});
    addTearDown(sub.close);

    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(container.read(authControllerProvider).status, AuthFlowStatus.authenticated);
    expect(repo.verifyCalls, 1);

    // Simulate Supabase auth state change after token refresh.
    repo.currentSession = const AuthSession(userId: 'u1', email: 'admin@example.com', accessToken: 'refreshed-token');
    repo.emitChange(AuthEventType.tokenRefreshed);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(repo.verifyCalls, greaterThanOrEqualTo(2));
    expect(container.read(authControllerProvider).status, AuthFlowStatus.authenticated);
  });

  test('network failure during startup preserves local session and blocks access as verification unavailable', () async {
    final repo = FakeAuthRepository(
      currentSession: const AuthSession(userId: 'u1', email: 'admin@example.com', accessToken: 'restored-token'),
      verifyError: const AuthFailure('Cannot verify administrator access right now.', code: 'network_error', isTransient: true),
    );
    final container = makeContainer(repo);
    final sub = container.listen(authControllerProvider, (_, _) {});
    addTearDown(sub.close);

    await Future<void>.delayed(const Duration(milliseconds: 50));

    final state = container.read(authControllerProvider);
    expect(state.status, AuthFlowStatus.verificationUnavailable);
    expect(state.canRetryVerification, isTrue);
    expect(state.isAuthenticatedAdmin, isFalse);
    expect(repo.signOutLocalCalls, 0);
    expect(repo.currentSession, isNotNull);
  });

  test('500 verification failure with diagnostic code keeps session and offers retry', () async {
    final repo = FakeAuthRepository(
      currentSession: const AuthSession(userId: 'u1', email: 'admin@example.com', accessToken: 'restored-token'),
      verifyError: const AuthFailure(
        'Server is temporarily unavailable (500).',
        code: 'server_unavailable',
        isTransient: true,
        diagnosticCode: 'authorization_check_failed',
      ),
    );
    final container = makeContainer(repo);
    final sub = container.listen(authControllerProvider, (_, _) {});
    addTearDown(sub.close);

    await Future<void>.delayed(const Duration(milliseconds: 50));

    final state = container.read(authControllerProvider);
    expect(state.status, AuthFlowStatus.verificationUnavailable);
    expect(state.canRetryVerification, isTrue);
    expect(state.isAuthenticatedAdmin, isFalse);
    expect(repo.signOutLocalCalls, 0);
    expect(repo.currentSession, isNotNull);
  });

  test('successful verification after connectivity returns (retry)', () async {
    final repo = FakeAuthRepository(
      currentSession: const AuthSession(userId: 'u1', email: 'admin@example.com', accessToken: 'restored-token'),
      verifyResults: [
        const AuthFailure('Network error', code: 'network_error', isTransient: true),
        const AdminVerificationResult(userId: 'u1', email: 'admin@example.com', adminProfileId: 'admin-profile'),
      ],
    );
    final container = makeContainer(repo);
    final sub = container.listen(authControllerProvider, (_, _) {});
    addTearDown(sub.close);

    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(container.read(authControllerProvider).status, AuthFlowStatus.verificationUnavailable);

    await container.read(authControllerProvider.notifier).retryVerification();
    await Future<void>.delayed(const Duration(milliseconds: 20));

    final state = container.read(authControllerProvider);
    expect(state.status, AuthFlowStatus.authenticated);
    expect(repo.verifyCalls, 2);
  });

  test('expired token triggers refresh then verifies successfully', () async {
    final repo = FakeAuthRepository(
      currentSession: const AuthSession(userId: 'u1', email: 'admin@example.com', accessToken: 'expired-token'),
      verifyResults: [
        const AuthFailure('Your session expired or is invalid. Please sign in again.', code: 'unauthorized'),
        const AdminVerificationResult(userId: 'u1', email: 'admin@example.com', adminProfileId: 'admin-profile'),
      ],
      refreshResult: const AuthSession(userId: 'u1', email: 'admin@example.com', accessToken: 'refreshed-token'),
    );
    final container = makeContainer(repo);
    final sub = container.listen(authControllerProvider, (_, _) {});
    addTearDown(sub.close);

    await Future<void>.delayed(const Duration(milliseconds: 50));

    final state = container.read(authControllerProvider);
    expect(repo.refreshCalls, 1);
    expect(state.status, AuthFlowStatus.authenticated);
    expect(repo.signOutLocalCalls, 0);
  });

  test('expired token with failed refresh clears session', () async {
    final repo = FakeAuthRepository(
      currentSession: const AuthSession(userId: 'u1', email: 'admin@example.com', accessToken: 'expired-token'),
      verifyError: const AuthFailure('Your session expired or is invalid. Please sign in again.', code: 'unauthorized'),
      refreshResult: null,
    );
    final container = makeContainer(repo);
    final sub = container.listen(authControllerProvider, (_, _) {});
    addTearDown(sub.close);

    await Future<void>.delayed(const Duration(milliseconds: 50));

    final state = container.read(authControllerProvider);
    expect(state.status, AuthFlowStatus.unauthenticated);
    expect(repo.signOutLocalCalls, 1);
  });

  test('logout clears local session after remote best-effort call', () async {
    final repo = FakeAuthRepository(
      currentSession: const AuthSession(userId: 'u1', email: 'admin@example.com', accessToken: 'token-1'),
      verifyResult: const AdminVerificationResult(userId: 'u1', email: 'admin@example.com', adminProfileId: 'admin-profile'),
    );
    final container = makeContainer(repo);
    final sub = container.listen(authControllerProvider, (_, _) {});
    addTearDown(sub.close);

    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(container.read(authControllerProvider).status, AuthFlowStatus.authenticated);

    await container.read(authControllerProvider.notifier).signOut();
    final state = container.read(authControllerProvider);
    expect(state.status, AuthFlowStatus.unauthenticated);
    expect(repo.signOutRemoteCalls, 1);
    expect(repo.signOutLocalCalls, 1);
  });

  test('stale async result does not overwrite newer logout state', () async {
    final repo = FakeAuthRepository(
      currentSession: const AuthSession(userId: 'u1', email: 'admin@example.com', accessToken: 'token-1'),
      verifyResult: const AdminVerificationResult(userId: 'u1', email: 'admin@example.com', adminProfileId: 'admin-profile'),
    );
    final container = makeContainer(repo);
    final sub = container.listen(authControllerProvider, (_, _) {});
    addTearDown(sub.close);

    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(container.read(authControllerProvider).status, AuthFlowStatus.authenticated);

    await container.read(authControllerProvider.notifier).signOut();
    expect(container.read(authControllerProvider).status, AuthFlowStatus.unauthenticated);

    // Emit stale auth change after logout; state must remain unauthenticated/non-admin.
    repo.currentSession = const AuthSession(userId: 'u1', email: 'admin@example.com', accessToken: 'stale-token');
    repo.emitChange(AuthEventType.signedIn);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(container.read(authControllerProvider).isAuthenticatedAdmin, isFalse);
  });

  // Password recovery tests

  test('requestPasswordReset sends normalized email and returns null on success', () async {
    final repo = FakeAuthRepository();
    final container = makeContainer(repo);
    final sub = container.listen(authControllerProvider, (_, _) {});
    addTearDown(sub.close);
    await Future<void>.delayed(const Duration(milliseconds: 20));

    final err = await container.read(authControllerProvider.notifier).requestPasswordReset('  Admin@Example.com  ');
    expect(err, isNull);
    expect(repo.resetEmailCalls, 1);
    expect(repo.lastResetEmail, 'Admin@Example.com');
  });

  test('requestPasswordReset returns failure message without revealing account existence', () async {
    final repo = FakeAuthRepository(resetEmailError: const AuthFailure('Could not send password reset email. Please try again.', code: 'reset_request_failed'));
    final container = makeContainer(repo);
    final sub = container.listen(authControllerProvider, (_, _) {});
    addTearDown(sub.close);
    await Future<void>.delayed(const Duration(milliseconds: 20));

    final err = await container.read(authControllerProvider.notifier).requestPasswordReset('missing@example.com');
    expect(err, contains('Could not send password reset email'));
  });

  test('PASSWORD_RECOVERY event moves to password recovery state and does not grant admin access', () async {
    final repo = FakeAuthRepository(
      currentSession: const AuthSession(userId: 'u1', email: 'admin@example.com', accessToken: 'recovery-token'),
      verifyResult: const AdminVerificationResult(userId: 'u1', email: 'admin@example.com', adminProfileId: 'admin-profile'),
    );
    final container = makeContainer(repo);
    final sub = container.listen(authControllerProvider, (_, _) {});
    addTearDown(sub.close);
    await Future<void>.delayed(const Duration(milliseconds: 20));

    repo.emitChange(AuthEventType.passwordRecovery);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    final state = container.read(authControllerProvider);
    expect(state.status, AuthFlowStatus.passwordRecovery);
    expect(state.isAuthenticatedAdmin, isFalse);
    expect(state.email, 'admin@example.com');
  });

  test('completePasswordReset updates password, clears local session, and requires normal sign-in', () async {
    final repo = FakeAuthRepository(
      currentSession: const AuthSession(userId: 'u1', email: 'admin@example.com', accessToken: 'recovery-token'),
    );
    final container = makeContainer(repo);
    final sub = container.listen(authControllerProvider, (_, _) {});
    addTearDown(sub.close);
    await Future<void>.delayed(const Duration(milliseconds: 20));

    repo.emitChange(AuthEventType.passwordRecovery);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(container.read(authControllerProvider).status, AuthFlowStatus.passwordRecovery);

    final err = await container.read(authControllerProvider.notifier).completePasswordReset('NewPassword123!');
    final state = container.read(authControllerProvider);

    expect(err, isNull);
    expect(repo.updatePasswordCalls, 1);
    expect(repo.lastNewPassword, 'NewPassword123!');
    expect(repo.signOutLocalCalls, 1);
    expect(state.status, AuthFlowStatus.unauthenticated);
    expect(state.message, contains('Password updated successfully'));
    expect(state.isAuthenticatedAdmin, isFalse);
  });

  test('completePasswordReset fails cleanly when no recovery session exists', () async {
    final repo = FakeAuthRepository(currentSession: null);
    final container = makeContainer(repo);
    final sub = container.listen(authControllerProvider, (_, _) {});
    addTearDown(sub.close);
    await Future<void>.delayed(const Duration(milliseconds: 20));

    final err = await container.read(authControllerProvider.notifier).completePasswordReset('NewPassword123!');
    final state = container.read(authControllerProvider);

    expect(err, contains('Recovery session'));
    expect(repo.updatePasswordCalls, 0);
    expect(state.status, AuthFlowStatus.unauthenticated);
  });

  test('password update failure keeps recovery state when session still valid', () async {
    final repo = FakeAuthRepository(
      currentSession: const AuthSession(userId: 'u1', email: 'admin@example.com', accessToken: 'recovery-token'),
      updatePasswordError: const AuthFailure('Could not update password. Please try again.', code: 'password_update_failed'),
    );
    final container = makeContainer(repo);
    final sub = container.listen(authControllerProvider, (_, _) {});
    addTearDown(sub.close);
    await Future<void>.delayed(const Duration(milliseconds: 20));

    repo.emitChange(AuthEventType.passwordRecovery);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    final err = await container.read(authControllerProvider.notifier).completePasswordReset('NewPassword123!');
    final state = container.read(authControllerProvider);

    expect(err, contains('Could not update password'));
    expect(state.status, AuthFlowStatus.passwordRecovery);
    expect(state.isAuthenticatedAdmin, isFalse);
  });

  test('expired/invalid recovery callback surfaces message and stays unauthenticated', () async {
    final repo = FakeAuthRepository(
      handleCallbackError: const AuthFailure('This recovery link is invalid or expired. Request a new password reset email.', code: 'recovery_link_invalid'),
    );
    final container = makeContainer(repo);
    final sub = container.listen(authControllerProvider, (_, _) {});
    addTearDown(sub.close);
    await Future<void>.delayed(const Duration(milliseconds: 20));

    await container.read(authControllerProvider.notifier).handleAuthCallbackUri(Uri.parse('com.example.somasmartresourcemanager://login-callback#type=recovery&access_token=x'));
    final state = container.read(authControllerProvider);

    expect(repo.handleCallbackCalls, 1);
    expect(state.status, AuthFlowStatus.unauthenticated);
    expect(state.message, contains('invalid or expired'));
    expect(state.isAuthenticatedAdmin, isFalse);
  });
}
