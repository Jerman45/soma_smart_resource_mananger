import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:soma_smart_resource_mananger/data/services/supabase_auth_service.dart';
import 'package:soma_smart_resource_mananger/domain/repositories/auth_repository.dart';

class _TestSupabaseAuthService extends SupabaseAuthService {
  _TestSupabaseAuthService(http.Client client) : super(httpClient: client);

  @override
  Future<void> initialize() async {}
}

Future<AuthFailure> _captureFailure(Future<void> future) async {
  try {
    await future;
    fail('Expected AuthFailure');
  } on AuthFailure catch (e) {
    return e;
  }
}

http.Response _jsonResponse(int status, Map<String, dynamic> body) {
  return http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );
}

void main() {
  test('500 authorization_check_failed is transient and exposes the safe diagnostic code', () async {
    final service = _TestSupabaseAuthService(
      MockClient(
        (_) async => _jsonResponse(500, {
          'ok': false,
          'error': 'authorization_check_failed',
        }),
      ),
    );

    final failure = await _captureFailure(
      service.verifyAdministrator(accessToken: 'test-token'),
    );

    expect(failure.code, 'server_unavailable');
    expect(failure.isTransient, isTrue);
    expect(failure.diagnosticCode, 'authorization_check_failed');
    expect(failure.message, contains('500'));
    expect(failure.message, isNot(contains('authorization_check_failed')));
  });

  test(
    '500 auth_user_lookup_failed exposes the safe diagnostic code',
    () async {
      final service = _TestSupabaseAuthService(
        MockClient(
          (_) async => _jsonResponse(500, {
            'ok': false,
            'error': 'auth_user_lookup_failed',
          }),
        ),
      );

      final failure = await _captureFailure(
        service.verifyAdministrator(accessToken: 'test-token'),
      );

      expect(failure.code, 'server_unavailable');
      expect(failure.isTransient, isTrue);
      expect(failure.diagnosticCode, 'auth_user_lookup_failed');
    },
  );

  test('503 admin_auth_unavailable exposes the safe diagnostic code', () async {
    final service = _TestSupabaseAuthService(
      MockClient(
        (_) async => _jsonResponse(503, {
          'ok': false,
          'error': 'admin_auth_unavailable',
        }),
      ),
    );

    final failure = await _captureFailure(
      service.verifyAdministrator(accessToken: 'test-token'),
    );

    expect(failure.code, 'server_unavailable');
    expect(failure.isTransient, isTrue);
    expect(failure.diagnosticCode, 'admin_auth_unavailable');
    expect(failure.message, contains('503'));
  });

  test(
    '500 malformed JSON falls back to a safe status-based diagnostic code',
    () async {
      final service = _TestSupabaseAuthService(
        MockClient(
          (_) async => http.Response(
            '<html><body>Service Unavailable</body></html>',
            500,
          ),
        ),
      );

      final failure = await _captureFailure(
        service.verifyAdministrator(accessToken: 'test-token'),
      );

      expect(failure.code, 'server_unavailable');
      expect(failure.isTransient, isTrue);
      expect(failure.diagnosticCode, 'http_500');
      expect(failure.message, isNot(contains('Service Unavailable')));
    },
  );

  test(
    '500 empty body falls back to a safe status-based diagnostic code',
    () async {
      final service = _TestSupabaseAuthService(
        MockClient((_) async => http.Response('', 500)),
      );

      final failure = await _captureFailure(
        service.verifyAdministrator(accessToken: 'test-token'),
      );

      expect(failure.diagnosticCode, 'http_500');
    },
  );

  test('500 JSON without a usable error code falls back safely', () async {
    final noCode = _TestSupabaseAuthService(
      MockClient((_) async => _jsonResponse(500, {'ok': false})),
    );
    final nonStringCode = _TestSupabaseAuthService(
      MockClient((_) async => _jsonResponse(500, {'ok': false, 'error': 123})),
    );
    final unsafeCode = _TestSupabaseAuthService(
      MockClient(
        (_) async => _jsonResponse(500, {'ok': false, 'error': 'bad code!'}),
      ),
    );

    expect(
      (await _captureFailure(
        noCode.verifyAdministrator(accessToken: 'test-token'),
      )).diagnosticCode,
      'http_500',
    );
    expect(
      (await _captureFailure(
        nonStringCode.verifyAdministrator(accessToken: 'test-token'),
      )).diagnosticCode,
      'http_500',
    );
    expect(
      (await _captureFailure(
        unsafeCode.verifyAdministrator(accessToken: 'test-token'),
      )).diagnosticCode,
      'http_500',
    );
  });

  test('500 with an unrecognized safe-looking code falls back to http_500', () async {
    final service = _TestSupabaseAuthService(
      MockClient((_) async => _jsonResponse(500, {'ok': false, 'error': 'unknown_stage_code'})),
    );

    final failure = await _captureFailure(service.verifyAdministrator(accessToken: 'test-token'));

    expect(failure.diagnosticCode, 'http_500');
  });

  test('500 never exposes token-like fields from the response body', () async {
    final service = _TestSupabaseAuthService(
      MockClient(
        (_) async => _jsonResponse(500, {
          'ok': false,
          'error': 'authorization_check_failed',
          'access_token': 'SUPER-SECRET-ACCESS-TOKEN',
          'password': 'SUPER-SECRET-PASSWORD',
        }),
      ),
    );

    final failure = await _captureFailure(
      service.verifyAdministrator(accessToken: 'test-token'),
    );

    expect(failure.diagnosticCode, 'authorization_check_failed');
    expect(failure.message, isNot(contains('SUPER-SECRET-ACCESS-TOKEN')));
    expect(failure.message, isNot(contains('SUPER-SECRET-PASSWORD')));
    expect(failure.toString(), isNot(contains('SUPER-SECRET-ACCESS-TOKEN')));
    expect(failure.toString(), isNot(contains('SUPER-SECRET-PASSWORD')));
  });

  test(
    '401 remains unauthorized, non-transient, and carries no diagnostic code',
    () async {
      final service = _TestSupabaseAuthService(
        MockClient((_) async => _jsonResponse(401, {'error': 'invalid_token'})),
      );

      final failure = await _captureFailure(
        service.verifyAdministrator(accessToken: 'test-token'),
      );

      expect(failure.code, 'unauthorized');
      expect(failure.isTransient, isFalse);
      expect(failure.diagnosticCode, isNull);
      expect(failure.message, contains('expired or is invalid'));
    },
  );

  test(
    '403 admin_profile_not_found remains forbidden without a diagnostic code',
    () async {
      final service = _TestSupabaseAuthService(
        MockClient(
          (_) async => _jsonResponse(403, {'error': 'admin_profile_not_found'}),
        ),
      );

      final failure = await _captureFailure(
        service.verifyAdministrator(accessToken: 'test-token'),
      );

      expect(failure.code, 'forbidden');
      expect(failure.isTransient, isFalse);
      expect(failure.diagnosticCode, isNull);
      expect(failure.message, contains('no administrator profile'));
    },
  );

  test(
    '403 generic forbidden remains forbidden without a diagnostic code',
    () async {
      final service = _TestSupabaseAuthService(
        MockClient((_) async => _jsonResponse(403, {'error': 'forbidden'})),
      );

      final failure = await _captureFailure(
        service.verifyAdministrator(accessToken: 'test-token'),
      );

      expect(failure.code, 'forbidden');
      expect(failure.isTransient, isFalse);
      expect(failure.diagnosticCode, isNull);
      expect(failure.message, contains('not authorized'));
    },
  );

  test(
    '200 success still returns the admin verification result unchanged',
    () async {
      final service = _TestSupabaseAuthService(
        MockClient(
          (_) async => _jsonResponse(200, {
            'ok': true,
            'user_id': 'u1',
            'email': 'admin@example.com',
            'admin_profile_id': 'p1',
          }),
        ),
      );

      final result = await service.verifyAdministrator(
        accessToken: 'test-token',
      );

      expect(result.userId, 'u1');
      expect(result.email, 'admin@example.com');
      expect(result.adminProfileId, 'p1');
    },
  );
}
