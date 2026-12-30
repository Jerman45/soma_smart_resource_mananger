import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:soma_smart_resource_mananger/data/services/upload_transport_service.dart';

http.Response _jsonResponse(int status, Map<String, dynamic> body) {
  return http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});
}

void main() {
  late File tempFile;
  setUp(() {
    tempFile = File('${Directory.systemTemp.path}/upload_test_file.pdf');
    tempFile.writeAsBytesSync([1, 2, 3, 4]);
  });
  tearDown(() {
    if (tempFile.existsSync()) tempFile.deleteSync();
  });

  final token = 'SECRET_ACCESS_TOKEN_XYZ';

  group('UploadTransportService', () {
    test('1. Success 201 documents', () async {
      final service = UploadTransportService(
        httpClient: MockClient((_) async => _jsonResponse(201, {
              'ok': true,
              'bucket': 'documents',
              'path': 'u1/d1.pdf',
            })),
      );
      final result = await service.uploadFile(
        bucket: 'documents',
        filePath: tempFile.path,
        accessToken: token,
      );
      expect(result.isSuccess, isTrue);
      expect(result.isFailure, isFalse);
      expect(result.successValue!.bucket, 'documents');
      expect(result.successValue!.path, 'u1/d1.pdf');
    });

    test('2. Success 201 covers', () async {
      final service = UploadTransportService(
        httpClient: MockClient((_) async => _jsonResponse(201, {
              'ok': true,
              'bucket': 'covers',
              'path': 'u1/c1.jpg',
            })),
      );
      final result = await service.uploadFile(
        bucket: 'covers',
        filePath: tempFile.path,
        accessToken: token,
      );
      expect(result.isSuccess, isTrue);
      expect(result.successValue!.bucket, 'covers');
    });

    test('3. 400 invalid_request', () async {
      final service = UploadTransportService(
        httpClient: MockClient((_) async => _jsonResponse(400, {'error': 'invalid_request'})),
      );
      final result = await service.uploadFile(
        bucket: 'documents',
        filePath: tempFile.path,
        accessToken: token,
      );
      expect(result.isFailure, isTrue);
      expect(result.failureValue!.code, 'invalid_request');
      expect(result.failureValue!.isTransient, isFalse);
    });

    test('4. 400 file_required', () async {
      final service = UploadTransportService(
        httpClient: MockClient((_) async => _jsonResponse(400, {'error': 'file_required'})),
      );
      final result = await service.uploadFile(
        bucket: 'documents',
        filePath: tempFile.path,
        accessToken: token,
      );
      expect(result.isFailure, isTrue);
      expect(result.failureValue!.code, 'file_required');
      expect(result.failureValue!.isTransient, isFalse);
    });

    test('5. 413 file_too_large', () async {
      final service = UploadTransportService(
        httpClient: MockClient((_) async => _jsonResponse(413, {'error': 'file_too_large'})),
      );
      final result = await service.uploadFile(
        bucket: 'documents',
        filePath: tempFile.path,
        accessToken: token,
      );
      expect(result.isFailure, isTrue);
      expect(result.failureValue!.code, 'file_too_large');
      expect(result.failureValue!.isTransient, isFalse);
    });

    test('6. 415 unsupported_type', () async {
      final service = UploadTransportService(
        httpClient: MockClient((_) async => _jsonResponse(415, {'error': 'unsupported_type'})),
      );
      final result = await service.uploadFile(
        bucket: 'documents',
        filePath: tempFile.path,
        accessToken: token,
      );
      expect(result.isFailure, isTrue);
      expect(result.failureValue!.code, 'unsupported_type');
      expect(result.failureValue!.isTransient, isFalse);
    });

    test('7. 500 upload_failed transient', () async {
      final service = UploadTransportService(
        httpClient: MockClient((_) async => _jsonResponse(500, {'error': 'upload_failed'})),
      );
      final result = await service.uploadFile(
        bucket: 'documents',
        filePath: tempFile.path,
        accessToken: token,
      );
      expect(result.isFailure, isTrue);
      expect(result.failureValue!.isTransient, isTrue);
      expect(result.failureValue!.code, 'server_unavailable');
      expect(result.failureValue!.diagnosticCode, 'upload_failed');
    });

    test('8. 500 malformed HTML body', () async {
      final service = UploadTransportService(
        httpClient: MockClient((_) async => http.Response('<html><body>boom</body></html>', 500)),
      );
      final result = await service.uploadFile(
        bucket: 'documents',
        filePath: tempFile.path,
        accessToken: token,
      );
      expect(result.isFailure, isTrue);
      expect(result.failureValue!.diagnosticCode, 'http_500');
      expect(result.failureValue!.message, isNot(contains('boom')));
      expect(result.failureValue!.message, isNot(contains('<html>')));
    });

    test('9. 500 empty body', () async {
      final service = UploadTransportService(
        httpClient: MockClient((_) async => http.Response('', 500)),
      );
      final result = await service.uploadFile(
        bucket: 'documents',
        filePath: tempFile.path,
        accessToken: token,
      );
      expect(result.isFailure, isTrue);
      expect(result.failureValue!.diagnosticCode, 'http_500');
    });

    test('10. 500 unsafe diagnostic code fallback', () async {
      final service = UploadTransportService(
        httpClient: MockClient((_) async => _jsonResponse(500, {'error': 'bad code!'})),
      );
      final result = await service.uploadFile(
        bucket: 'documents',
        filePath: tempFile.path,
        accessToken: token,
      );
      expect(result.isFailure, isTrue);
      expect(result.failureValue!.diagnosticCode, 'http_500');
    });

    test('11. SocketException', () async {
      final service = UploadTransportService(
        httpClient: MockClient((_) async => throw SocketException('no network')),
      );
      final result = await service.uploadFile(
        bucket: 'documents',
        filePath: tempFile.path,
        accessToken: token,
      );
      expect(result.isFailure, isTrue);
      expect(result.failureValue!.code, 'network_error');
      expect(result.failureValue!.isTransient, isTrue);
    });

    test('12. TimeoutException', () async {
      final service = UploadTransportService(
        httpClient: MockClient((_) async => throw TimeoutException('timed out')),
      );
      final result = await service.uploadFile(
        bucket: 'documents',
        filePath: tempFile.path,
        accessToken: token,
      );
      expect(result.isFailure, isTrue);
      expect(result.failureValue!.code, 'network_error');
      expect(result.failureValue!.isTransient, isTrue);
    });

    test('13. Missing local file', () async {
      final service = UploadTransportService(
        httpClient: MockClient((_) async => _jsonResponse(201, {'ok': true, 'bucket': 'documents', 'path': 'x'})),
      );
      final result = await service.uploadFile(
        bucket: 'documents',
        filePath: '${Directory.systemTemp.path}/does_not_exist_xyz.pdf',
        accessToken: token,
      );
      expect(result.isFailure, isTrue);
      expect(result.failureValue!.code, 'file_required');
      expect(result.failureValue!.isTransient, isFalse);
    });

    test('14. No token leakage', () async {
      final service = UploadTransportService(
        httpClient: MockClient((_) async => _jsonResponse(500, {'error': 'upload_failed'})),
      );
      final result = await service.uploadFile(
        bucket: 'documents',
        filePath: tempFile.path,
        accessToken: token,
      );
      final msg = result.failureValue!.message;
      final diag = result.failureValue!.diagnosticCode ?? '';
      expect(msg, isNot(contains(token)));
      expect(diag, isNot(contains(token)));
      expect(result.failureValue.toString(), isNot(contains(token)));
    });

    test('15. No body leakage', () async {
      const rawBody = 'RAW_SECRET_BODY_CONTENT_12345';
      final service = UploadTransportService(
        httpClient: MockClient((_) async => http.Response(rawBody, 500)),
      );
      final result = await service.uploadFile(
        bucket: 'documents',
        filePath: tempFile.path,
        accessToken: token,
      );
      final msg = result.failureValue!.message;
      expect(msg, isNot(contains(rawBody)));
      expect(result.failureValue.toString(), isNot(contains(rawBody)));
    });

    test('16. Multipart request fields', () async {
      http.BaseRequest? captured;
      final service = UploadTransportService(
        httpClient: MockClient((request) async {
          captured = request;
          return _jsonResponse(201, {'ok': true, 'bucket': 'documents', 'path': 'p'});
        }),
      );
      await service.uploadFile(
        bucket: 'documents',
        filePath: tempFile.path,
        accessToken: token,
      );
      expect(captured, isNotNull);
      final mr = captured as http.MultipartRequest;
      expect(mr.fields['bucket'], 'documents');
      expect(mr.files.any((f) => f.field == 'file'), isTrue);
      expect(mr.headers['Authorization'], 'Bearer $token');
    });
  });
}
