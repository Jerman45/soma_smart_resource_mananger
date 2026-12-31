import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:soma_smart_resource_mananger/data/services/resource_transport_service.dart';

http.Response _jsonResponse(int status, Map<String, dynamic> body) {
  return http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );
}

void main() {
  final token = 'SECRET_ACCESS_TOKEN_XYZ';

  late File tempFile;
  setUp(() {
    tempFile = File('${Directory.systemTemp.path}/resource_test_file.pdf');
    tempFile.writeAsBytesSync([1, 2, 3, 4]);
  });
  tearDown(() {
    if (tempFile.existsSync()) tempFile.deleteSync();
  });

  // A plausible create payload matching what the app would send.
  Map<String, dynamic> createPayload() => {
        'title': 'Algebra Intro',
        'description': 'desc',
        'academic_level': 'Ordinary Level (O-Level)',
        'file_format': 'pdf',
        'file_path': 'u1/v1.pdf',
        'file_size': 1234,
        'category_id': 'cat1',
        'subject_id': 'sub1',
      };

  // ------------------------------------------------------------------
  // create
  // ------------------------------------------------------------------

  test('create success 201 adopts resource id', () async {
    final service = ResourceTransportService(
      httpClient: MockClient((_) async => _jsonResponse(201, {
            'ok': true,
            'id': 'res-123',
          })),
    );
    final result = await service.createResource(
      body: createPayload(),
      accessToken: token,
    );
    expect(result.isSuccess, isTrue);
    expect(result.successValue!.id, 'res-123');
  });

  test('create 400 create_failed is non-transient', () async {
    final service = ResourceTransportService(
      httpClient: MockClient((_) async => _jsonResponse(400, {
            'error': 'create_failed',
          })),
    );
    final result = await service.createResource(
      body: createPayload(),
      accessToken: token,
    );
    expect(result.isFailure, isTrue);
    expect(result.failureValue!.code, 'create_failed');
    expect(result.failureValue!.isTransient, isFalse);
  });

  test('create 500 server_error is transient with safe diagnostic', () async {
    final service = ResourceTransportService(
      httpClient: MockClient((_) async => _jsonResponse(500, {
            'error': 'server_error',
          })),
    );
    final result = await service.createResource(
      body: createPayload(),
      accessToken: token,
    );
    expect(result.isFailure, isTrue);
    expect(result.failureValue!.code, 'server_unavailable');
    expect(result.failureValue!.isTransient, isTrue);
    expect(result.failureValue!.diagnosticCode, 'server_error');
  });

  test('create 500 malformed body falls back to http_500', () async {
    final service = ResourceTransportService(
      httpClient: MockClient((_) async => http.Response('<html>oops</html>', 500)),
    );
    final result = await service.createResource(
      body: createPayload(),
      accessToken: token,
    );
    expect(result.isFailure, isTrue);
    expect(result.failureValue!.diagnosticCode, 'http_500');
    expect(result.failureValue!.message, isNot(contains('oops')));
  });

  test('create 500 unsafe diagnostic code falls back', () async {
    final service = ResourceTransportService(
      httpClient: MockClient((_) async => _jsonResponse(500, {
            'error': 'bad code!',
          })),
    );
    final result = await service.createResource(
      body: createPayload(),
      accessToken: token,
    );
    expect(result.isFailure, isTrue);
    expect(result.failureValue!.diagnosticCode, 'http_500');
  });

  test('create SocketException is transient network_error', () async {
    final service = ResourceTransportService(
      httpClient: MockClient((_) async => throw SocketException('no network')),
    );
    final result = await service.createResource(
      body: createPayload(),
      accessToken: token,
    );
    expect(result.isFailure, isTrue);
    expect(result.failureValue!.code, 'network_error');
    expect(result.failureValue!.isTransient, isTrue);
  });

  test('create TimeoutException is transient network_error', () async {
    final service = ResourceTransportService(
      httpClient: MockClient((_) async => throw TimeoutException('timed out')),
    );
    final result = await service.createResource(
      body: createPayload(),
      accessToken: token,
    );
    expect(result.isFailure, isTrue);
    expect(result.failureValue!.code, 'network_error');
    expect(result.failureValue!.isTransient, isTrue);
  });

  test('create does not leak token or body', () async {
    const raw = 'RAW_SECRET_BODY_99999';
    final service = ResourceTransportService(
      httpClient: MockClient((_) async => http.Response(raw, 500)),
    );
    final result = await service.createResource(
      body: createPayload(),
      accessToken: token,
    );
    expect(result.failureValue!.message, isNot(contains(token)));
    expect(result.failureValue!.message, isNot(contains(raw)));
    expect(result.failureValue!.toString(), isNot(contains(token)));
    expect(result.failureValue!.toString(), isNot(contains(raw)));
  });

  test('create sends JSON body with action=create and bearer token', () async {
    http.BaseRequest? captured;
    final service = ResourceTransportService(
      httpClient: MockClient((request) async {
        captured = request;
        return _jsonResponse(201, {'ok': true, 'id': 'r1'});
      }),
    );
    await service.createResource(
      body: createPayload(),
      accessToken: token,
    );
    expect(captured, isNotNull);
    expect(captured!.method, 'POST');
    expect((captured as http.Request).headers['Authorization'], 'Bearer $token');
    final body = jsonDecode((captured as http.Request).body);
    expect(body['action'], 'create');
    expect(body['title'], 'Algebra Intro');
  });

  // ------------------------------------------------------------------
  // update / set_published / delete
  // ------------------------------------------------------------------

  test('update success 200 adopts id', () async {
    final service = ResourceTransportService(
      httpClient: MockClient((_) async => _jsonResponse(200, {
            'ok': true,
            'id': 'res-1',
          })),
    );
    final result = await service.updateResource(
      id: 'res-1',
      patch: {'title': 'New title'},
      accessToken: token,
    );
    expect(result.isSuccess, isTrue);
    expect(result.successValue!.id, 'res-1');
  });

  test('set_published success 200 adopts id', () async {
    final service = ResourceTransportService(
      httpClient: MockClient((_) async => _jsonResponse(200, {
            'ok': true,
            'id': 'res-2',
          })),
    );
    final result = await service.setPublished(
      id: 'res-2',
      published: true,
      accessToken: token,
    );
    expect(result.isSuccess, isTrue);
  });

  test('delete 404 not_found is non-transient', () async {
    final service = ResourceTransportService(
      httpClient: MockClient((_) async => _jsonResponse(404, {
            'error': 'not_found',
          })),
    );
    final result = await service.deleteResource(
      id: 'res-x',
      accessToken: token,
    );
    expect(result.isFailure, isTrue);
    expect(result.failureValue!.code, 'not_found');
    expect(result.failureValue!.isTransient, isFalse);
  });

  test('update 500 server_error is transient', () async {
    final service = ResourceTransportService(
      httpClient: MockClient((_) async => _jsonResponse(500, {
            'error': 'server_error',
          })),
    );
    final result = await service.updateResource(
      id: 'res-1',
      patch: {'title': 'x'},
      accessToken: token,
    );
    expect(result.isFailure, isTrue);
    expect(result.failureValue!.isTransient, isTrue);
  });

  // ------------------------------------------------------------------
  // list / reconciliation
  // ------------------------------------------------------------------

  test('list success parses items', () async {
    final service = ResourceTransportService(
      httpClient: MockClient((_) async => _jsonResponse(200, {
            'ok': true,
            'items': [
              {
                'id': 'r1',
                'title': 'A',
                'file_path': 'u1/a.pdf',
                'subject_id': 'sub1',
                'category_id': 'cat1',
                'file_size': 10,
              },
            ],
            'page': 0,
            'pageSize': 100,
            'total': 1,
          })),
    );
    final result = await service.listResources(
      body: {'page': 0, 'pageSize': 100},
      accessToken: token,
    );
    expect(result.isSuccess, isTrue);
    expect(result.successValue!.items.length, 1);
    expect(result.successValue!.items.first.id, 'r1');
    expect(result.successValue!.items.first.filePath, 'u1/a.pdf');
    expect(result.successValue!.total, 1);
  });

  test('list 500 is transient', () async {
    final service = ResourceTransportService(
      httpClient: MockClient((_) async => _jsonResponse(500, {
            'error': 'server_error',
          })),
    );
    final result = await service.listResources(
      body: const {},
      accessToken: token,
    );
    expect(result.isFailure, isTrue);
    expect(result.failureValue!.isTransient, isTrue);
  });

  test('reconcileCreate adopts when exactly one match found', () async {
    final service = ResourceTransportService(
      httpClient: MockClient((_) async => _jsonResponse(200, {
            'ok': true,
            'items': [
              {
                'id': 'r1',
                'title': 'Algebra Intro',
                'file_path': 'u1/v1.pdf',
                'subject_id': 'sub1',
                'category_id': 'cat1',
                'file_size': 1234,
              },
            ],
            'page': 0,
            'pageSize': 100,
            'total': 1,
          })),
    );
    final outcome = await service.reconcileCreate(
      accessToken: token,
      filePath: 'u1/v1.pdf',
      title: 'Algebra Intro',
      subject: 'sub1',
      category: 'cat1',
      fileSizeBytes: 1234,
    );
    expect(outcome, ReconcileOutcome.adopted);
  });

  test('reconcileCreate returns notFound when no match', () async {
    final service = ResourceTransportService(
      httpClient: MockClient((_) async => _jsonResponse(200, {
            'ok': true,
            'items': [
              {
                'id': 'r1',
                'title': 'Different',
                'file_path': 'other.pdf',
                'subject_id': 'sub1',
                'category_id': 'cat1',
                'file_size': 1234,
              },
            ],
            'page': 0,
            'pageSize': 100,
            'total': 1,
          })),
    );
    final outcome = await service.reconcileCreate(
      accessToken: token,
      filePath: 'u1/v1.pdf',
      title: 'Algebra Intro',
      subject: 'sub1',
      category: 'cat1',
      fileSizeBytes: 1234,
    );
    expect(outcome, ReconcileOutcome.notFound);
  });

  test('reconcileCreate returns ambiguous when multiple matches', () async {
    final service = ResourceTransportService(
      httpClient: MockClient((_) async => _jsonResponse(200, {
            'ok': true,
            'items': [
              {
                'id': 'r1',
                'title': 'Algebra Intro',
                'file_path': 'u1/v1.pdf',
                'subject_id': 'sub1',
                'category_id': 'cat1',
                'file_size': 1234,
              },
              {
                'id': 'r2',
                'title': 'Algebra Intro',
                'file_path': 'u1/v1.pdf',
                'subject_id': 'sub1',
                'category_id': 'cat1',
                'file_size': 1234,
              },
            ],
            'page': 0,
            'pageSize': 100,
            'total': 2,
          })),
    );
    final outcome = await service.reconcileCreate(
      accessToken: token,
      filePath: 'u1/v1.pdf',
      title: 'Algebra Intro',
      subject: 'sub1',
      category: 'cat1',
      fileSizeBytes: 1234,
    );
    expect(outcome, ReconcileOutcome.ambiguous);
  });

  test('reconcileCreate returns error when list call fails', () async {
    final service = ResourceTransportService(
      httpClient: MockClient((_) async => _jsonResponse(500, {
            'error': 'server_error',
          })),
    );
    final outcome = await service.reconcileCreate(
      accessToken: token,
      filePath: 'u1/v1.pdf',
      title: 'Algebra Intro',
      subject: 'sub1',
      category: 'cat1',
      fileSizeBytes: 1234,
    );
    expect(outcome, ReconcileOutcome.error);
  });
}
