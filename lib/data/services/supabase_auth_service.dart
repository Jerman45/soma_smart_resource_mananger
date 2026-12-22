import 'dart:async';
import 'dart:convert';
import 'dart:io';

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
  SupabaseAuthService({http.Client? httpClient}) : _httpClient = httpClient ?? http.Client();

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
      final response = await _client.auth.signInWithPassword(email: email.trim(), password: password);
      final session = response.session ?? _client.auth.currentSession;
      final user = response.user ?? session?.user;
      if (session == null || user == null) {
        throw const AuthFailure('Sign-in did not return a valid session.');
      }
      return AuthSession(
        userId: user.id,
        email: user.email,
        accessToken: session.accessToken,
      );
    } on AuthException catch (e) {
      final msg = e.message.toLowerCase();
      if (msg.contains('invalid login credentials')) {
        throw const AuthFailure('Invalid email or password.', code: 'invalid_credentials');
      }
      if (msg.contains('email not confirmed')) {
        throw const AuthFailure('Email is not confirmed. Contact the system administrator.', code: 'email_not_confirmed');
      }
      throw AuthFailure(e.message, code: e.code);
    } on AuthFailure {
      rethrow;
    } catch (e) {
      if (_isTransient(e)) {
        throw AuthFailure('Network error while signing in. Check your connection and try again.', code: 'network_error', isTransient: true);
      }
      throw AuthFailure('Sign-in failed: $e');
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
      return AuthSession(userId: user.id, email: user.email, accessToken: session.accessToken);
    } on AuthException catch (e) {
      final msg = e.message.toLowerCase();
      if (msg.contains('refresh_token') || msg.contains('expired') || msg.contains('invalid')) {
        return null;
      }
      throw AuthFailure('Session refresh failed: ${e.message}', code: 'refresh_failed', isTransient: true);
    } catch (e) {
      if (_isTransient(e)) {
        throw const AuthFailure('Network error while refreshing session.', code: 'network_error', isTransient: true);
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
      // Local cleanup fallback.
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
      // Best-effort: caller distinguishes local-vs-remote by not claiming revocation.
      // We intentionally do not throw; local sign-out always follows.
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
    return AuthSession(userId: user.id, email: user.email, accessToken: session.accessToken);
  }

  @override
  Future<AdminVerificationResult> verifyAdministrator({String? accessToken}) async {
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
      throw AuthFailure('Administrator verification failed: $e', code: 'verification_failed');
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
      throw const AuthFailure('Your session expired or is invalid. Please sign in again.', code: 'unauthorized');
    }
    if (response.statusCode == 403) {
      final err = body['error']?.toString();
      if (err == 'admin_profile_not_found') {
        throw const AuthFailure('This account has no administrator profile. Access denied.', code: 'forbidden');
      }
      throw const AuthFailure('This account is not authorized for administrator access.', code: 'forbidden');
    }

    if (response.statusCode >= 500) {
      throw AuthFailure('Server is temporarily unavailable (${response.statusCode}).', code: 'server_unavailable', isTransient: true);
    }

    throw AuthFailure('Could not verify administrator access (${response.statusCode}).', code: 'verification_failed');
  }

  @override
  Stream<void> authStateChanges() async* {
    await initialize();
    yield* _client.auth.onAuthStateChange.map((_) {});
  }

  @override
  String get statusLabel => 'Supabase Auth (staging)';

  bool _isTransient(Object e) {
    return e is SocketException || e is TimeoutException || e is http.ClientException;
  }
}
