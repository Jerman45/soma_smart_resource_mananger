import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/repositories/auth_repository.dart';
import 'providers.dart';

enum AuthFlowStatus {
  restoring,
  unauthenticated,
  signingIn,
  verifying,
  authenticated,
  authorizationDenied,
  verificationUnavailable,
  passwordRecovery,
  passwordResetting,
}

class AuthState {
  const AuthState({
    required this.status,
    this.userId,
    this.email,
    this.adminProfileId,
    this.message,
    this.diagnosticCode,
    this.canRetryVerification = false,
  });

  const AuthState.restoring() : this(status: AuthFlowStatus.restoring);
  const AuthState.unauthenticated({String? message, String? diagnosticCode})
      : this(status: AuthFlowStatus.unauthenticated, message: message, diagnosticCode: diagnosticCode);

  final AuthFlowStatus status;
  final String? userId;
  final String? email;
  final String? adminProfileId;
  final String? message;
  final String? diagnosticCode;
  final bool canRetryVerification;

  bool get isAuthenticatedAdmin => status == AuthFlowStatus.authenticated;
  bool get isPasswordRecovery => status == AuthFlowStatus.passwordRecovery || status == AuthFlowStatus.passwordResetting;

  AuthState copyWith({
    AuthFlowStatus? status,
    String? userId,
    String? email,
    String? adminProfileId,
    String? message,
    String? diagnosticCode,
    bool clearMessage = false,
    bool clearDiagnosticCode = false,
    bool? canRetryVerification,
  }) {
    return AuthState(
      status: status ?? this.status,
      userId: userId ?? this.userId,
      email: email ?? this.email,
      adminProfileId: adminProfileId ?? this.adminProfileId,
      message: clearMessage ? null : (message ?? this.message),
      diagnosticCode: clearDiagnosticCode ? null : (diagnosticCode ?? this.diagnosticCode),
      canRetryVerification: canRetryVerification ?? this.canRetryVerification,
    );
  }
}

class AuthController extends Notifier<AuthState> {
  late final AuthRepository _repo;
  StreamSubscription<AuthEvent>? _sub;
  int _op = 0;
  bool _signInInFlight = false;
  bool _recoveryMode = false;

  @override
  AuthState build() {
    _repo = ref.watch(authRepositoryProvider);
    ref.onDispose(() {
      _sub?.cancel();
    });
    unawaited(_bootstrap());
    return const AuthState.restoring();
  }

  Future<void> _bootstrap() async {
    await _repo.initialize();
    _sub?.cancel();
    _sub = _repo.authEvents().listen((event) {
      if (event.type == AuthEventType.passwordRecovery) {
        unawaited(_enterRecoveryMode());
        return;
      }
      if (_recoveryMode || _signInInFlight) return; // sign-in flow handles its own verification
      unawaited(_handleAuthChange());
    });
    await _handleAuthChange(initial: true);
  }

  Future<void> _handleAuthChange({bool initial = false}) async {
    if (_recoveryMode || _signInInFlight) return;
    final session = await _repo.getCurrentSession();
    if (_recoveryMode || _signInInFlight) return;
    if (session == null) {
      if (state.status == AuthFlowStatus.unauthenticated) return;
      _op++;
      state = const AuthState.unauthenticated();
      return;
    }

    if (initial || state.status == AuthFlowStatus.authenticated || state.status == AuthFlowStatus.restoring || state.status == AuthFlowStatus.verificationUnavailable) {
      final op = ++_op;
      await _verifySession(session, op: op);
    }
  }

  Future<void> _verifySession(AuthSession session, {required int op}) async {
    if (_recoveryMode) return;
    if (op != _op) return;
    state = AuthState(status: AuthFlowStatus.verifying, userId: session.userId, email: session.email);
    try {
      final admin = await _repo.verifyAdministrator(accessToken: session.accessToken);
      if (op != _op) return;
      state = AuthState(
        status: AuthFlowStatus.authenticated,
        userId: admin.userId,
        email: admin.email ?? session.email,
        adminProfileId: admin.adminProfileId,
      );
    } on AuthFailure catch (e) {
      if (op != _op) return;
      await _handleVerificationFailure(e, session, op: op);
    } catch (_) {
      if (op != _op) return;
      state = const AuthState.unauthenticated(message: 'Unable to verify administrator access. Please sign in again.');
      await _repo.signOutLocal();
    }
  }

  Future<void> _handleVerificationFailure(AuthFailure e, AuthSession session, {required int op}) async {
    if (e.code == 'unauthorized') {
      try {
        final refreshed = await _repo.refreshSession();
        if (op != _op) return;
        if (refreshed != null) {
          final admin = await _repo.verifyAdministrator(accessToken: refreshed.accessToken);
          if (op != _op) return;
          state = AuthState(
            status: AuthFlowStatus.authenticated,
            userId: admin.userId,
            email: admin.email ?? refreshed.email,
            adminProfileId: admin.adminProfileId,
          );
          return;
        }
      } on AuthFailure catch (e2) {
        if (op != _op) return;
        if (e2.code == 'forbidden') {
          state = AuthState(status: AuthFlowStatus.authorizationDenied, userId: session.userId, email: session.email, message: e2.message);
          return;
        }
        if (e2.isTransient || e2.code == 'network_error' || e2.code == 'server_unavailable' || e2.code == 'refresh_failed') {
          _setVerificationUnavailable(session, e2.message, diagnosticCode: e2.diagnosticCode);
          return;
        }
      } catch (_) {
        if (op != _op) return;
        _setVerificationUnavailable(session, 'Cannot verify administrator access right now. Check your connection and try again.', diagnosticCode: 'network_error');
        return;
      }
      await _repo.signOutLocal();
      if (op != _op) return;
      state = AuthState.unauthenticated(message: e.message);
      return;
    }

    if (e.code == 'forbidden') {
      state = AuthState(status: AuthFlowStatus.authorizationDenied, userId: session.userId, email: session.email, message: e.message);
      return;
    }

    if (e.isTransient || e.code == 'network_error' || e.code == 'server_unavailable' || e.code == 'refresh_failed') {
      _setVerificationUnavailable(session, e.message, diagnosticCode: e.diagnosticCode);
      return;
    }

    state = AuthState.unauthenticated(message: e.message, diagnosticCode: e.diagnosticCode);
  }

  void _setVerificationUnavailable(AuthSession session, String message, {String? diagnosticCode}) {
    state = AuthState(
      status: AuthFlowStatus.verificationUnavailable,
      userId: session.userId,
      email: session.email,
      message: message,
      diagnosticCode: diagnosticCode,
      canRetryVerification: true,
    );
  }

  Future<String?> signIn(String email, String password) async {
    if (_signInInFlight) return null;
    _signInInFlight = true;
    _recoveryMode = false;
    final op = ++_op;
    state = const AuthState(status: AuthFlowStatus.signingIn);
    try {
      final session = await _repo.signInWithPassword(email: email, password: password);
      if (op != _op) return null;
      await _verifySession(session, op: op);
      if (op != _op) return null;
      final s = state;
      if (s.status == AuthFlowStatus.authenticated) return null;
      return s.message ?? (s.status == AuthFlowStatus.verificationUnavailable
          ? 'Administrator access could not be verified right now.'
          : 'Sign-in could not be completed.');
    } on AuthFailure catch (e) {
      if (op != _op) return null;
      state = AuthState.unauthenticated(message: e.message, diagnosticCode: e.diagnosticCode);
      return e.message;
    } catch (_) {
      if (op != _op) return null;
      const msg = 'Unexpected sign-in error. Please try again.';
      state = const AuthState.unauthenticated(message: msg);
      return msg;
    } finally {
      _signInInFlight = false;
    }
  }

  Future<void> retryVerification() async {
    if (_recoveryMode) return;
    final session = await _repo.getCurrentSession();
    if (session == null) {
      state = const AuthState.unauthenticated(message: 'No local session found. Please sign in again.');
      return;
    }
    await _verifySession(session, op: ++_op);
  }

  Future<String?> requestPasswordReset(String email) async {
    try {
      await _repo.requestPasswordResetEmail(email: email.trim());
      return null;
    } on AuthFailure catch (e) {
      return e.message;
    } catch (_) {
      return 'Could not send password reset email. Please try again.';
    }
  }

  Future<void> handleAuthCallbackUri(Uri uri) async {
    try {
      await _repo.handleAuthCallbackUri(uri);
      // PASSWORD_RECOVERY event will be emitted by Supabase and handled by listener.
    } on AuthFailure catch (e) {
      state = AuthState.unauthenticated(message: e.message);
    } catch (_) {
      state = const AuthState.unauthenticated(message: 'This recovery link could not be processed. Request a new password reset email.');
    }
  }

  Future<void> _enterRecoveryMode() async {
    final session = await _repo.getCurrentSession();
    if (session == null) {
      _recoveryMode = false;
      state = const AuthState.unauthenticated(message: 'Recovery session is missing or expired. Request a new password reset email.');
      return;
    }
    _recoveryMode = true;
    state = AuthState(
      status: AuthFlowStatus.passwordRecovery,
      userId: session.userId,
      email: session.email,
    );
  }

  Future<String?> completePasswordReset(String newPassword) async {
    if (!_recoveryMode) {
      return 'Recovery session is missing or expired. Request a new password reset email.';
    }
    final session = await _repo.getCurrentSession();
    if (session == null) {
      _recoveryMode = false;
      state = const AuthState.unauthenticated(message: 'Recovery session is missing or expired. Request a new password reset email.');
      return state.message;
    }
    final op = ++_op;
    state = AuthState(status: AuthFlowStatus.passwordResetting, userId: session.userId, email: session.email);
    try {
      await _repo.updatePassword(newPassword: newPassword);
      // Sign out local recovery session; user must sign in with new password and pass admin verification.
      await _repo.signOutLocal();
      if (op != _op) return null;
      _recoveryMode = false;
      state = const AuthState.unauthenticated(message: 'Password updated successfully. Sign in with your new password.');
      return null;
    } on AuthFailure catch (e) {
      if (op != _op) return null;
      final stillHasSession = await _repo.getCurrentSession() != null;
      if (!stillHasSession || e.code == 'missing_recovery_session' || e.code == 'recovery_session_invalid') {
        _recoveryMode = false;
        state = AuthState.unauthenticated(message: e.message);
      } else {
        state = AuthState(status: AuthFlowStatus.passwordRecovery, userId: session.userId, email: session.email, message: e.message);
      }
      return e.message;
    } catch (_) {
      if (op != _op) return null;
      state = AuthState(status: AuthFlowStatus.passwordRecovery, userId: session.userId, email: session.email, message: 'Could not update password. Please try again.');
      return state.message;
    }
  }

  Future<void> cancelPasswordRecovery() async {
    _recoveryMode = false;
    ++_op;
    await _repo.signOutLocal();
    state = const AuthState.unauthenticated();
  }

  Future<void> signOut() async {
    ++_op;
    _recoveryMode = false;
    final token = (await _repo.getCurrentSession())?.accessToken;
    await _repo.signOutRemoteBestEffort(token ?? '');
    await _repo.signOutLocal();
    ++_op;
    state = const AuthState.unauthenticated();
  }
}





