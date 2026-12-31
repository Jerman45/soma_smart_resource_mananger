import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/supabase_config.dart';
import '../../domain/repositories/auth_repository.dart';

class SecureLocalStorage extends LocalStorage {
  const SecureLocalStorage();

  static const FlutterSecureStorage _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(),
    wOptions: WindowsOptions(),
  );
  static const String _keyPrefix = 'soma_smart_supabase_auth';

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> hasAccessToken() async {
    final value = await _storage.read(key: _keyPrefix);
    return value != null && value.isNotEmpty;
  }

  @override
  Future<String?> accessToken() async {
    return _storage.read(key: _keyPrefix);
  }

  @override
  Future<void> persistSession(String persistSessionString) async {
    await _storage.write(key: _keyPrefix, value: persistSessionString);
  }

  @override
  Future<void> removePersistedSession() async {
    await _storage.delete(key: _keyPrefix);
  }
}

class SupabaseAuthService implements AuthRepository {
  SupabaseAuthService({http.Client? httpClient})
    : _httpClient = httpClient ?? http.Client();

  final http.Client _httpClient;
  bool _initialized = false;

  SupabaseClient get _client => Supabase.instance.client;

  @override
  Future<void> initialize() async {
    if (_initialized) return;
    final url = SupabaseConfig.url;
    final key = SupabaseConfig.anonKey;
    if (url.isEmpty || key.isEmpty) {
      throw const AuthFailure(
        'Missing Supabase public configuration. Provide SUPABASE_URL and SUPABASE_ANON_KEY via --dart-define.',
        code: 'missing_config',
      );
    }
    await Supabase.initialize(
      url: url,
      publishableKey: key,
      authOptions: const FlutterAuthClientOptions(
        localStorage: SecureLocalStorage(),
        autoRefreshToken: true,
        detectSessionInUri: false,
      ),
    );
    _initialized = true;
  }

  @override
  Future<AuthSession> signInWithPassword({
    required String email,
    required String password,
  }) async {
    await initialize();
    try {
      final response = await _client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      final session = response.session ?? _client.auth.currentSession;
      final user = response.user ?? session?.user;
      if (session == null || user == null) {
        throw const AuthFailure(
          'Sign-in did not return a valid session.',
          code: 'missing_session',
        );
      }
      return _sessionFromSupabaseSession(session, user);
    } on AuthException catch (e) {
      throw _toAuthFailure(e);
    } on AuthFailure {
      rethrow;
    } catch (e) {
      if (_isTransient(e)) {
        throw const AuthFailure(
          'Network error while signing in. Check your connection and try again.',
          code: 'network_error',
          isTransient: true,
        );
      }
      throw const AuthFailure('Sign-in failed.', code: 'sign_in_failed');
    }
  }

  @override
  Future<void> requestPasswordResetEmail({required String email}) async {
    await initialize();
    final normalized = email.trim();
    if (normalized.isEmpty) {
      throw const AuthFailure('Email is required.', code: 'invalid_email');
    }
    try {
      await _client.auth.resetPasswordForEmail(
        normalized,
        redirectTo: SupabaseConfig.authCallbackUrl,
      );
    } on AuthException catch (e) {
      final msg = e.message.toLowerCase();
      if (msg.contains('rate limit') ||
          msg.contains('over_email_send_rate_limit')) {
        throw const AuthFailure(
          'Too many requests. Please wait a moment and try again.',
          code: 'rate_limited',
        );
      }
      if (_isTransientMessage(msg)) {
        throw const AuthFailure(
          'Network error while requesting password reset. Check your connection and try again.',
          code: 'network_error',
          isTransient: true,
        );
      }
      // Do not reveal account existence. Generic failure.
      throw const AuthFailure(
        'Could not send password reset email. Please try again.',
        code: 'reset_request_failed',
      );
    } catch (e) {
      if (_isTransient(e)) {
        throw const AuthFailure(
          'Network error while requesting password reset. Check your connection and try again.',
          code: 'network_error',
          isTransient: true,
        );
      }
      throw const AuthFailure(
        'Could not send password reset email. Please try again.',
        code: 'reset_request_failed',
      );
    }
  }

  @override
  Future<void> updatePassword({required String newPassword}) async {
    await initialize();
    final session = _client.auth.currentSession;
    final user = _client.auth.currentUser ?? session?.user;
    if (session == null || user == null) {
      throw const AuthFailure(
        'Recovery session is missing or expired. Request a new password reset email.',
        code: 'missing_recovery_session',
      );
    }
    try {
      final res = await _client.auth.updateUser(
        UserAttributes(password: newPassword),
      );
      if (res.user == null) {
        throw const AuthFailure(
          'Password update did not complete. Please try again.',
          code: 'password_update_failed',
        );
      }
    } on AuthException catch (e) {
      final msg = e.message.toLowerCase();
      if (msg.contains('password') &&
          (msg.contains('different') || msg.contains('same'))) {
        throw const AuthFailure(
          'New password must be different from the old password.',
          code: 'same_password',
        );
      }
      if (msg.contains('expired') ||
          msg.contains('invalid') ||
          msg.contains('otp')) {
        throw const AuthFailure(
          'Recovery session is invalid or expired. Request a new password reset email.',
          code: 'recovery_session_invalid',
        );
      }
      if (_isTransientMessage(msg)) {
        throw const AuthFailure(
          'Network error while updating password. Check your connection and try again.',
          code: 'network_error',
          isTransient: true,
        );
      }
      throw AuthFailure(
        'Could not update password. ${e.message}',
        code: e.code,
      );
    } catch (e) {
      if (e is AuthFailure) rethrow;
      if (_isTransient(e)) {
        throw const AuthFailure(
          'Network error while updating password. Check your connection and try again.',
          code: 'network_error',
          isTransient: true,
        );
      }
      throw const AuthFailure(
        'Could not update password. Please try again.',
        code: 'password_update_failed',
      );
    }
  }

  @override
  Future<void> handleAuthCallbackUri(Uri uri) async {
    await initialize();
    try {
      await _client.auth.getSessionFromUrl(uri);
    } on AuthException catch (e) {
      final msg = e.message.toLowerCase();
      if (msg.contains('expired') ||
          msg.contains('invalid') ||
          msg.contains('otp')) {
        throw const AuthFailure(
          'This recovery link is invalid or expired. Request a new password reset email.',
          code: 'recovery_link_invalid',
        );
      }
      throw AuthFailure(
        'Could not open recovery link: ${e.message}',
        code: e.code,
      );
    } catch (e) {
      if (e is AuthFailure) rethrow;
      if (_isTransient(e)) {
        throw const AuthFailure(
          'Network error while opening recovery link. Check your connection and try again.',
          code: 'network_error',
          isTransient: true,
        );
      }
      throw const AuthFailure(
        'This recovery link could not be processed. Request a new password reset email.',
        code: 'recovery_link_invalid',
      );
    }
  }

  @override
  Future<AuthSession?> refreshSession() async {
    await initialize();
    try {
      final res = await _client.auth.refreshSession();
      final session = res.session ?? _client.auth.currentSession;
      final user = session?.user ?? _client.auth.currentUser;
      if (session == null || user == null) return null;
      return _sessionFromSupabaseSession(session, user);
    } on AuthException catch (e) {
      final msg = e.message.toLowerCase();
      if (msg.contains('refresh_token') ||
          msg.contains('expired') ||
          msg.contains('invalid')) {
        return null;
      }
      throw AuthFailure(
        'Session refresh failed: ${e.message}',
        code: 'refresh_failed',
        isTransient: true,
      );
    } catch (e) {
      if (_isTransient(e)) {
        throw const AuthFailure(
          'Network error while refreshing session.',
          code: 'network_error',
          isTransient: true,
        );
      }
      rethrow;
    }
  }

  @override
  Future<void> signOutLocal() async {
    await initialize();
    try {
      await _client.auth.signOut(scope: SignOutScope.local);
    } catch (_) {
      try {
        await const SecureLocalStorage().removePersistedSession();
      } catch (_) {}
    }
  }

  @override
  Future<void> signOutRemoteBestEffort(String accessToken) async {
    if (accessToken.trim().isEmpty) return;
    try {
      final response = await _httpClient
          .post(
            Uri.parse(SupabaseConfig.adminLogoutFunctionUrl),
            headers: {
              'Authorization': 'Bearer $accessToken',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({}),
          )
          .timeout(const Duration(seconds: 10));
      if (response.statusCode >= 500) {
        return;
      }
    } catch (_) {
      // Best effort only. Local sign-out still happens.
    }
  }

  @override
  Future<AuthSession?> getCurrentSession() async {
    await initialize();
    final session = _client.auth.currentSession;
    final user = _client.auth.currentUser ?? session?.user;
    if (session == null || user == null) return null;
    return _sessionFromSupabaseSession(session, user);
  }

  @override
  Future<AdminVerificationResult> verifyAdministrator({
    String? accessToken,
  }) async {
    await initialize();
    final token = accessToken ?? _client.auth.currentSession?.accessToken;
    if (token == null || token.isEmpty) {
      throw const AuthFailure('You are not signed in.', code: 'missing_token');
    }

    final http.Response response;
    try {
      response = await _httpClient
          .get(
            Uri.parse(SupabaseConfig.adminSessionFunctionUrl),
            headers: {
              'Authorization': 'Bearer $token',
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 15));
    } catch (e) {
      if (_isTransient(e)) {
        throw const AuthFailure(
          'Cannot verify administrator access right now. Check your connection and try again.',
          code: 'network_error',
          isTransient: true,
        );
      }
      throw AuthFailure(
        'Administrator verification failed: $e',
        code: 'verification_failed',
      );
    }

    Map<String, dynamic> body = const {};
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) body = decoded;
    } catch (_) {}

    if (response.statusCode == 200 && body['ok'] == true) {
      return AdminVerificationResult(
        userId: (body['user_id'] ?? '').toString(),
        email: body['email']?.toString(),
        adminProfileId: (body['admin_profile_id'] ?? '').toString(),
      );
    }

    if (response.statusCode == 401) {
      throw const AuthFailure(
        'Your session expired or is invalid. Please sign in again.',
        code: 'unauthorized',
      );
    }
    if (response.statusCode == 403) {
      final err = body['error']?.toString();
      if (err == 'admin_profile_not_found') {
        throw const AuthFailure(
          'This account has no administrator profile. Access denied.',
          code: 'forbidden',
        );
      }
      throw const AuthFailure(
        'This account is not authorized for administrator access.',
        code: 'forbidden',
      );
    }

    if (response.statusCode >= 500) {
      final diagnosticCode = _diagnosticCodeForServerError(
        body,
        response.statusCode,
      );
      if (kDebugMode) {
        debugPrint(
          '[admin-session] verification failed status=${response.statusCode} code=$diagnosticCode',
        );
      }
      throw AuthFailure(
        'Server is temporarily unavailable (${response.statusCode}).',
        code: 'server_unavailable',
        isTransient: true,
        diagnosticCode: diagnosticCode,
      );
    }

    throw AuthFailure(
      'Could not verify administrator access (${response.statusCode}).',
      code: 'verification_failed',
    );
  }

  @override
  Stream<AuthEvent> authEvents() async* {
    await initialize();
    yield* _client.auth.onAuthStateChange.map((data) {
      switch (data.event) {
        case AuthChangeEvent.passwordRecovery:
          return const AuthEvent(AuthEventType.passwordRecovery);
        case AuthChangeEvent.signedIn:
          return const AuthEvent(AuthEventType.signedIn);
        case AuthChangeEvent.signedOut:
          return const AuthEvent(AuthEventType.signedOut);
        case AuthChangeEvent.tokenRefreshed:
          return const AuthEvent(AuthEventType.tokenRefreshed);
        case AuthChangeEvent.userUpdated:
          return const AuthEvent(AuthEventType.userUpdated);
        default:
          return const AuthEvent(AuthEventType.unknown);
      }
    });
  }

  @override
  String get statusLabel => 'Supabase Auth (staging)';

  AuthSession _sessionFromSupabaseSession(Session session, User user) {
    return AuthSession(
      userId: user.id,
      email: user.email,
      accessToken: session.accessToken,
    );
  }

  AuthFailure _toAuthFailure(AuthException e) {
    final msg = e.message.toLowerCase();
    if (msg.contains('invalid login credentials')) {
      return const AuthFailure(
        'Invalid email or password.',
        code: 'invalid_credentials',
      );
    }
    if (msg.contains('email not confirmed')) {
      return const AuthFailure(
        'Email is not confirmed. Contact the system administrator.',
        code: 'email_not_confirmed',
      );
    }
    if (msg.contains('over_email_send_rate_limit') ||
        msg.contains('rate limit')) {
      return const AuthFailure(
        'Too many sign-in attempts. Please wait and try again.',
        code: 'rate_limited',
      );
    }
    if (_isTransientMessage(msg)) {
      return const AuthFailure(
        'Network error while signing in. Check your connection and try again.',
        code: 'network_error',
        isTransient: true,
      );
    }
    return AuthFailure(e.message, code: e.code);
  }

  bool _isTransient(Object e) {
    return e is SocketException ||
        e is TimeoutException ||
        e is http.ClientException;
  }

  bool _isTransientMessage(String msg) {
    return msg.contains('network') ||
        msg.contains('socket') ||
        msg.contains('timeout') ||
        msg.contains('failed host lookup');
  }

  static final RegExp _diagnosticCodePattern = RegExp(
    r'^[A-Za-z0-9_.-]{1,64}$',
  );

  static const Set<String> _knownServerErrorCodes = {
    'admin_auth_unavailable',
    'auth_user_lookup_failed',
    'authorization_check_failed',
  };

  String? _sanitizeDiagnosticCode(Object? value) {
    if (value is! String) return null;
    final code = value.trim();
    if (!_diagnosticCodePattern.hasMatch(code)) return null;
    return code;
  }

  String _diagnosticCodeForServerError(
    Map<String, dynamic> body,
    int statusCode,
  ) {
    final code =
        _sanitizeDiagnosticCode(body['error']) ??
        _sanitizeDiagnosticCode(body['code']);
    if (code != null && _knownServerErrorCodes.contains(code)) return code;
    return 'http_$statusCode';
  }
}
