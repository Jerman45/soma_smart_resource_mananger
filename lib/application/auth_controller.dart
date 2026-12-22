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
}

class AuthState {
  const AuthState({
    required this.status,
    this.userId,
    this.email,
    this.adminProfileId,
    this.message,
    this.canRetryVerification = false,
  });

  const AuthState.restoring() : this(status: AuthFlowStatus.restoring);
  const AuthState.unauthenticated({String? message})
      : this(status: AuthFlowStatus.unauthenticated, message: message);

  final AuthFlowStatus status;
  final String? userId;
  final String? email;
  final String? adminProfileId;
  final String? message;
  final bool canRetryVerification;

  bool get isAuthenticatedAdmin => status == AuthFlowStatus.authenticated;

  AuthState copyWith({
    AuthFlowStatus? status,
    String? userId,
    String? email,
    String? adminProfileId,
    String? message,
    bool clearMessage = false,
    bool? canRetryVerification,
  }) {
    return AuthState(
      status: status ?? this.status,
      userId: userId ?? this.userId,
      email: email ?? this.email,
      adminProfileId: adminProfileId ?? this.adminProfileId,
      message: clearMessage ? null : (message ?? this.message),
      canRetryVerification: canRetryVerification ?? this.canRetryVerification,
    );
  }
}

class AuthController extends Notifier<AuthState> {
  StreamSubscription<void>? _sub;
  int _opGeneration = 0;
  bool _verificationInFlight = false;

  AuthRepository get _repo => ref.read(authRepositoryProvider);

  @override
  AuthState build() {
    ref.onDispose(() => _sub?.cancel());
    Future.microtask(_bootstrap);
    return const AuthState.restoring();
  }

  bool _isCurrent(int generation) => generation == _opGeneration;

  void _invalidatePending() {
    _opGeneration++;
  }

  Future<void> _bootstrap() async {
    final generation = _opGeneration;
    try {
      await _repo.initialize();
      if (!_isCurrent(generation)) return;
      _sub ??= _repo.authStateChanges().listen((_) {
        final current = state;
        if (current.status == AuthFlowStatus.authenticated ||
            current.status == AuthFlowStatus.authorizationDenied ||
            current.status == AuthFlowStatus.verificationUnavailable) {
          unawaited(_refreshFromCurrentSession());
        }
      });
      if (!_isCurrent(generation)) return;
      if (state.status == AuthFlowStatus.restoring) {
        await _refreshFromCurrentSession(generation: generation);
      }
    } catch (e) {
      if (!_isCurrent(generation)) return;
      if (state.status == AuthFlowStatus.restoring) {
        state = AuthState.unauthenticated(message: 'Unable to initialize authentication: $e');
      }
    }
  }

  Future<void> _refreshFromCurrentSession({int? generation}) async {
    final gen = generation ?? ++_opGeneration;
    final session = await _repo.getCurrentSession();
    if (!_isCurrent(gen)) return;
    if (session == null) {
      state = const AuthState.unauthenticated();
      return;
    }
    await _verifyCurrentSession(
      accessToken: session.accessToken,
      email: session.email,
      userId: session.userId,
      generation: gen,
    );
  }

  Future<void> retryVerification() async {
    if (state.status != AuthFlowStatus.verificationUnavailable) return;
    await _refreshFromCurrentSession();
  }

  Future<void> _verifyCurrentSession({
    String? accessToken,
    String? email,
    String? userId,
    int? generation,
    bool allowRefreshRetry = true,
  }) async {
    final gen = generation ?? ++_opGeneration;
    if (_verificationInFlight && generation == null) {
      // Explicit new call supersedes by generation; bootstrap/internal calls share generation.
    }
    _verificationInFlight = true;
    state = AuthState(status: AuthFlowStatus.verifying, email: email, userId: userId);
    try {
      final result = await _repo.verifyAdministrator(accessToken: accessToken);
      if (!_isCurrent(gen)) return;
      state = AuthState(
        status: AuthFlowStatus.authenticated,
        userId: result.userId,
        email: result.email ?? email,
        adminProfileId: result.adminProfileId,
      );
    } on AuthFailure catch (e) {
      if (!_isCurrent(gen)) return;
      if (e.code == 'forbidden') {
        state = AuthState(
          status: AuthFlowStatus.authorizationDenied,
          email: email,
          userId: userId,
          message: e.message,
        );
        return;
      }
      if (e.code == 'unauthorized' && allowRefreshRetry) {
        // Token may be expired; attempt SDK refresh once, then retry verification once.
        try {
          final refreshed = await _repo.refreshSession();
          if (!_isCurrent(gen)) return;
          if (refreshed != null) {
            _verificationInFlight = false;
            await _verifyCurrentSession(
              accessToken: refreshed.accessToken,
              email: refreshed.email ?? email,
              userId: refreshed.userId,
              generation: gen,
              allowRefreshRetry: false,
            );
            return;
          }
        } on AuthFailure catch (refreshErr) {
          if (!_isCurrent(gen)) return;
          if (refreshErr.isTransient) {
            state = AuthState(
              status: AuthFlowStatus.verificationUnavailable,
              email: email,
              userId: userId,
              message: 'Session exists but administrator verification is temporarily unavailable. Check your connection and retry.',
              canRetryVerification: true,
            );
            return;
          }
          // Refresh failed definitively; fall through to clear session.
        } catch (_) {
          if (!_isCurrent(gen)) return;
          state = AuthState(
            status: AuthFlowStatus.verificationUnavailable,
            email: email,
            userId: userId,
            message: 'Session exists but administrator verification is temporarily unavailable. Check your connection and retry.',
            canRetryVerification: true,
          );
          return;
        }
      }
      if (e.isTransient || e.code == 'network_error' || e.code == 'server_unavailable' || e.code == 'verification_failed') {
        // Preserve local session; do not grant admin access.
        state = AuthState(
          status: AuthFlowStatus.verificationUnavailable,
          email: email,
          userId: userId,
          message: e.message.isNotEmpty
              ? e.message
              : 'Administrator verification is temporarily unavailable. Check your connection and retry.',
          canRetryVerification: true,
        );
        return;
      }
      // Unauthorized/expired/other definitive auth failure: clear local session.
      await _repo.signOutLocal();
      if (!_isCurrent(gen)) return;
      state = AuthState.unauthenticated(message: e.message);
    } catch (_) {
      if (!_isCurrent(gen)) return;
      // Unknown failure: preserve session but block access.
      state = AuthState(
        status: AuthFlowStatus.verificationUnavailable,
        email: email,
        userId: userId,
        message: 'Administrator verification is temporarily unavailable. Check your connection and retry.',
        canRetryVerification: true,
      );
    } finally {
      if (_isCurrent(gen)) _verificationInFlight = false;
    }
  }

  Future<String?> signIn(String email, String password) async {
    final gen = ++_opGeneration;
    state = const AuthState(status: AuthFlowStatus.signingIn);
    try {
      final session = await _repo.signInWithPassword(email: email, password: password);
      if (!_isCurrent(gen)) return null;
      await _verifyCurrentSession(
        accessToken: session.accessToken,
        email: session.email,
        userId: session.userId,
        generation: gen,
      );
      if (!_isCurrent(gen)) return null;
      final s = state;
      if (s.status == AuthFlowStatus.authenticated) return null;
      return s.message ?? (s.status == AuthFlowStatus.verificationUnavailable
          ? 'Signed in, but administrator verification is temporarily unavailable. Please retry.'
          : 'Sign-in failed.');
    } on AuthFailure catch (e) {
      if (!_isCurrent(gen)) return null;
      if (e.isTransient) {
        state = AuthState.unauthenticated(message: e.message);
      } else {
        state = AuthState.unauthenticated(message: e.message);
      }
      return e.message;
    } catch (_) {
      if (!_isCurrent(gen)) return null;
      state = const AuthState.unauthenticated(message: 'Sign-in failed. Please try again.');
      return 'Sign-in failed. Please try again.';
    }
  }

  Future<void> signOut() async {
    _invalidatePending();
    final signOutGen = _opGeneration;
    final session = await _repo.getCurrentSession();
    final token = session?.accessToken;
    // Show signed-out immediately; local clear happens regardless of remote outcome.
    state = const AuthState.unauthenticated();
    if (token != null && token.isNotEmpty) {
      await _repo.signOutRemoteBestEffort(token);
    }
    await _repo.signOutLocal();
    if (_isCurrent(signOutGen)) {
      state = const AuthState.unauthenticated();
    }
  }
}

