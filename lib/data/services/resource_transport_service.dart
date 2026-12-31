import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../core/config/supabase_config.dart';

/// Successful resource create/update response payload.
class ResourceSuccess {
  final String id;
  ResourceSuccess(this.id);
}

/// Failure information from a failed resource API call.
class ResourceFailure implements Exception {
  final String message;
  final String? code;
  final bool isTransient;
  final String? diagnosticCode;

  ResourceFailure({
    required this.message,
    this.code,
    this.isTransient = false,
    this.diagnosticCode,
  });

  @override
  String toString() => message;
}

/// Overall result of a resource API call, either success or failure.
class ResourceResult {
  final bool? success;
  final bool? failure;
  final ResourceSuccess? successValue;
  final ResourceFailure? failureValue;

  bool get isSuccess => success == true;
  bool get isFailure => failure == true;

  ResourceResult._({
    this.success,
    this.failure,
    this.successValue,
    this.failureValue,
  });

  factory ResourceResult.success(ResourceSuccess success) => ResourceResult._(
        success: true,
        failure: false,
        successValue: success,
      );

  factory ResourceResult.failure(ResourceFailure failure) => ResourceResult._(
        success: false,
        failure: true,
        failureValue: failure,
      );

  factory ResourceResult.pending() => ResourceResult._(
        success: null,
        failure: null,
      );
}

/// A single resource item returned by the admin-resource-list endpoint.
class ResourceListItem {
  final Map<String, dynamic> data;
  ResourceListItem(this.data);

  String? get id => data['id'] as String?;
  String? get title => data['title'] as String?;
  String? get filePath => data['file_path'] as String?;
  String? get coverImagePath => data['cover_image_path'] as String?;
  String? get status => data['status'] as String?;
  int? get fileSize => (data['file_size'] as num?)?.toInt();
  String? get subject => data['subject_id'] as String?;
  String? get category => data['category_id'] as String?;
}

/// Successful list response payload.
class ResourceListSuccess {
  final List<ResourceListItem> items;
  final int page;
  final int pageSize;
  final int total;

  ResourceListSuccess({
    required this.items,
    required this.page,
    required this.pageSize,
    required this.total,
  });
}

/// Failure information from a failed list API call.
class ResourceListFailure implements Exception {
  final String message;
  final String? code;
  final bool isTransient;
  final String? diagnosticCode;

  ResourceListFailure({
    required this.message,
    this.code,
    this.isTransient = false,
    this.diagnosticCode,
  });

  @override
  String toString() => message;
}

/// Overall result of a resource list call, either success or failure.
class ResourceListResult {
  final bool? success;
  final bool? failure;
  final ResourceListSuccess? successValue;
  final ResourceListFailure? failureValue;

  bool get isSuccess => success == true;
  bool get isFailure => failure == true;

  ResourceListResult._({
    this.success,
    this.failure,
    this.successValue,
    this.failureValue,
  });

  factory ResourceListResult.success(ResourceListSuccess success) =>
      ResourceListResult._(
        success: true,
        failure: false,
        successValue: success,
      );

  factory ResourceListResult.failure(ResourceListFailure failure) =>
      ResourceListResult._(
        success: false,
        failure: true,
        failureValue: failure,
      );
}

/// Result of an ambiguous-create reconciliation.
enum ReconcileOutcome {
  adopted, // exactly one matching resource found and adopted
  notFound, // no match found; safe to create again
  ambiguous, // multiple matches — needs manual review
  error, // reconciliation itself failed
}

/// Transport service for the admin-resource and admin-resource-list Edge
/// Functions. All methods are injectible via [http.Client] so they can be
/// unit-tested with MockClient — no live calls are made in this phase.
///
/// Contracts (source-verified):
///   admin-resource  POST {action:"create|update|set_published|delete,...}
///                    201/200 {ok,id} | 400 {error} | 500 server_error
///   admin-resource-list POST {action:"list",...}
///                    200 {ok,items,page,pageSize,total} | 400/500 {error}
///
/// admin-resource is NOT idempotent: create generates its own resource id and
/// file_path is unique, so blindly retrying an ambiguous response can create
/// duplicates. This service performs a single attempt per logical operation and
/// offers a reconciliation helper that queries admin-resource-list when a
/// response is lost/ambiguous. Reconciliation is not atomic — it is a
/// best-effort recovery path.
class ResourceTransportService {
  final http.Client httpClient;

  ResourceTransportService({http.Client? httpClient})
      : httpClient = httpClient ?? http.Client();

  static const _timeout = Duration(seconds: 15);

  // Safe diagnostic-code allowlist reused from Stage A (admin-session).
  static final Set<String> _knownServerErrorCodes = {
    'create_failed',
    'update_failed',
    'delete_failed',
    'read_failed',
    'server_error',
    'invalid_action',
  };

  static final RegExp _diagnosticCodePattern = RegExp(
    r'^[A-Za-z0-9_.-]{1,64}$',
  );

  /// POST a JSON body to [url] with the bearer [accessToken].
  Future<http.Response> _postJson({
    required String url,
    required Map<String, dynamic> body,
    required String accessToken,
  }) async {
    final uri = Uri.parse(url);
    return httpClient.post(
      uri,
      headers: {
        'Authorization': 'Bearer $accessToken',
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
      body: jsonEncode(body),
    ).timeout(_timeout);
  }

  /// Safely decodes a JSON response body into a map, returning an empty map on
  /// any parse failure (malformed JSON, empty body, HTML, etc.).
  Map<String, dynamic> _decodeBody(String raw) {
    if (raw.trim().isEmpty) return <String, dynamic>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
      return <String, dynamic>{};
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  /// Extracts a safe diagnostic code from a response body, falling back to
  /// `http_<status>`. Only codes matching the safe pattern and known
  /// allowlist are ever exposed or logged.
  String _diagnosticCodeForError(
    Map<String, dynamic> body,
    int statusCode,
  ) {
    final code = _sanitizeDiagnosticCode(
      body['error'] ?? body['code'],
    );
    if (code != null && _knownServerErrorCodes.contains(code)) return code;
    return 'http_$statusCode';
  }

  String? _sanitizeDiagnosticCode(Object? value) {
    if (value is! String) return null;
    final code = value.trim();
    if (code.isEmpty) return null;
    if (!_diagnosticCodePattern.hasMatch(code)) return null;
    return code;
  }

  bool _isTransientStatus(int statusCode) => statusCode >= 500;

  void _debugLog(String message) {
    if (kDebugMode) {
      debugPrint('[resource-transport] $message');
    }
  }

  // ------------------------------------------------------------------
  // admin-resource create
  // ------------------------------------------------------------------

  /// Creates a resource via admin-resource `create`.
  ///
  /// Returns a [ResourceResult]. On `201` the resource id is adopted. On a
  /// network/timeout/5xx the failure is marked transient (ambiguous — do not
  /// blindly retry; reconcile first via [reconcileCreate]). On `400` the
  /// failure is non-transient (definite validation error).
  Future<ResourceResult> createResource({
    required Map<String, dynamic> body,
    required String accessToken,
  }) async {
    final url = SupabaseConfig.adminResourceFunctionUrl;
    try {
      final response = await _postJson(
        url: url,
        body: {...body, 'action': 'create'},
        accessToken: accessToken,
      );
      final status = response.statusCode;
      final bodyMap = _decodeBody(response.body);

      if (status == 201 && bodyMap['ok'] == true && bodyMap['id'] != null) {
        _debugLog('create success status=$status id=${bodyMap['id']}');
        return ResourceResult.success(ResourceSuccess(bodyMap['id'].toString()));
      }

      if (status == 400) {
        final code = bodyMap['error']?.toString() ?? 'create_failed';
        return ResourceResult.failure(ResourceFailure(
          message: code,
          code: code,
          isTransient: false,
          diagnosticCode: _diagnosticCodeForError(bodyMap, 400),
        ));
      }

      if (status >= 500) {
        final diagnostic = _diagnosticCodeForError(bodyMap, status);
        _debugLog('create server error status=$status code=$diagnostic');
        return ResourceResult.failure(ResourceFailure(
          message: 'server_unavailable',
          code: 'server_unavailable',
          isTransient: true,
          diagnosticCode: diagnostic,
        ));
      }

      return ResourceResult.failure(ResourceFailure(
        message: 'server_unavailable',
        code: 'server_unavailable',
        isTransient: _isTransientStatus(status),
        diagnosticCode: _diagnosticCodeForError(bodyMap, status),
      ));
    } on SocketException {
      return ResourceResult.failure(ResourceFailure(
        message: 'network_error',
        code: 'network_error',
        isTransient: true,
        diagnosticCode: 'network_error',
      ));
    } on TimeoutException {
      return ResourceResult.failure(ResourceFailure(
        message: 'network_error',
        code: 'network_error',
        isTransient: true,
        diagnosticCode: 'network_error',
      ));
    } on http.ClientException {
      return ResourceResult.failure(ResourceFailure(
        message: 'network_error',
        code: 'network_error',
        isTransient: true,
        diagnosticCode: 'network_error',
      ));
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[resource-transport] unexpected error: $e');
      }
      return ResourceResult.failure(ResourceFailure(
        message: 'http_error',
        isTransient: true,
        diagnosticCode: 'http_error',
      ));
    }
  }

  // ------------------------------------------------------------------
  // admin-resource update / set_published / delete
  // ------------------------------------------------------------------

  Future<ResourceResult> _resourceAction({
    required String action,
    required String id,
    required Map<String, dynamic> extra,
    required String accessToken,
  }) async {
    final url = SupabaseConfig.adminResourceFunctionUrl;
    try {
      final response = await _postJson(
        url: url,
        body: {...extra, 'action': action, 'id': id},
        accessToken: accessToken,
      );
      final status = response.statusCode;
      final bodyMap = _decodeBody(response.body);

      if ((status == 200 || status == 201) &&
          bodyMap['ok'] == true &&
          bodyMap['id'] != null) {
        return ResourceResult.success(ResourceSuccess(bodyMap['id'].toString()));
      }

      if (status == 404) {
        return ResourceResult.failure(ResourceFailure(
          message: 'not_found',
          code: 'not_found',
          isTransient: false,
          diagnosticCode: 'not_found',
        ));
      }

      if (status == 400) {
        final code = bodyMap['error']?.toString() ?? '${action}_failed';
        return ResourceResult.failure(ResourceFailure(
          message: code,
          code: code,
          isTransient: false,
          diagnosticCode: _diagnosticCodeForError(bodyMap, 400),
        ));
      }

      if (status >= 500) {
        final diagnostic = _diagnosticCodeForError(bodyMap, status);
        return ResourceResult.failure(ResourceFailure(
          message: 'server_unavailable',
          code: 'server_unavailable',
          isTransient: true,
          diagnosticCode: diagnostic,
        ));
      }

      return ResourceResult.failure(ResourceFailure(
        message: 'server_unavailable',
        code: 'server_unavailable',
        isTransient: _isTransientStatus(status),
        diagnosticCode: _diagnosticCodeForError(bodyMap, status),
      ));
    } on SocketException {
      return ResourceResult.failure(ResourceFailure(
        message: 'network_error',
        code: 'network_error',
        isTransient: true,
        diagnosticCode: 'network_error',
      ));
    } on TimeoutException {
      return ResourceResult.failure(ResourceFailure(
        message: 'network_error',
        code: 'network_error',
        isTransient: true,
        diagnosticCode: 'network_error',
      ));
    } on http.ClientException {
      return ResourceResult.failure(ResourceFailure(
        message: 'network_error',
        code: 'network_error',
        isTransient: true,
        diagnosticCode: 'network_error',
      ));
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[resource-transport] unexpected error: $e');
      }
      return ResourceResult.failure(ResourceFailure(
        message: 'http_error',
        isTransient: true,
        diagnosticCode: 'http_error',
      ));
    }
  }

  /// Updates a resource via admin-resource `update`.
  Future<ResourceResult> updateResource({
    required String id,
    required Map<String, dynamic> patch,
    required String accessToken,
  }) async {
    return _resourceAction(
      action: 'update',
      id: id,
      extra: patch,
      accessToken: accessToken,
    );
  }

  /// Sets the published state of a resource via admin-resource `set_published`.
  Future<ResourceResult> setPublished({
    required String id,
    required bool published,
    required String accessToken,
  }) async {
    return _resourceAction(
      action: 'set_published',
      id: id,
      extra: {'published': published},
      accessToken: accessToken,
    );
  }

  /// Deletes a resource via admin-resource `delete`.
  Future<ResourceResult> deleteResource({
    required String id,
    required String accessToken,
  }) async {
    return _resourceAction(
      action: 'delete',
      id: id,
      extra: const {},
      accessToken: accessToken,
    );
  }

  // ------------------------------------------------------------------
  // admin-resource-list reconciliation
  // ------------------------------------------------------------------

  /// Lists resources via admin-resource-list `list`.
  ///
  /// [page] is zero-based. Pass `q` for title search and `pageSize` to bound
  /// results. Returns a [ResourceListResult].
  Future<ResourceListResult> listResources({
    required Map<String, dynamic> body,
    required String accessToken,
  }) async {
    final url = SupabaseConfig.adminResourceListFunctionUrl;
    try {
      final response = await _postJson(
        url: url,
        body: {...body, 'action': 'list'},
        accessToken: accessToken,
      );
      final status = response.statusCode;
      final bodyMap = _decodeBody(response.body);

      if (status == 200 && bodyMap['ok'] == true) {
        final rawItems = (bodyMap['items'] as List?) ?? <dynamic>[];
        final items =
            rawItems
                .map((e) => ResourceListItem(e as Map<String, dynamic>))
                .toList();
        return ResourceListResult.success(ResourceListSuccess(
          items: items,
          page: (bodyMap['page'] as num?)?.toInt() ?? 0,
          pageSize: (bodyMap['pageSize'] as num?)?.toInt() ?? 100,
          total: (bodyMap['total'] as num?)?.toInt() ?? 0,
        ));
      }

      if (status == 400) {
        final code = bodyMap['error']?.toString() ?? 'invalid_request';
        return ResourceListResult.failure(ResourceListFailure(
          message: code,
          code: code,
          isTransient: false,
          diagnosticCode: _diagnosticCodeForError(bodyMap, 400),
        ));
      }

      if (status >= 500) {
        final diagnostic = _diagnosticCodeForError(bodyMap, status);
        return ResourceListResult.failure(ResourceListFailure(
          message: 'server_unavailable',
          code: 'server_unavailable',
          isTransient: true,
          diagnosticCode: diagnostic,
        ));
      }

      return ResourceListResult.failure(ResourceListFailure(
        message: 'server_unavailable',
        code: 'server_unavailable',
        isTransient: _isTransientStatus(status),
        diagnosticCode: _diagnosticCodeForError(bodyMap, status),
      ));
    } on SocketException {
      return ResourceListResult.failure(ResourceListFailure(
        message: 'network_error',
        code: 'network_error',
        isTransient: true,
        diagnosticCode: 'network_error',
      ));
    } on TimeoutException {
      return ResourceListResult.failure(ResourceListFailure(
        message: 'network_error',
        code: 'network_error',
        isTransient: true,
        diagnosticCode: 'network_error',
      ));
    } on http.ClientException {
      return ResourceListResult.failure(ResourceListFailure(
        message: 'network_error',
        code: 'network_error',
        isTransient: true,
        diagnosticCode: 'network_error',
      ));
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[resource-transport] unexpected error: $e');
      }
      return ResourceListResult.failure(ResourceListFailure(
        message: 'http_error',
        isTransient: true,
        diagnosticCode: 'http_error',
      ));
    }
  }

  /// Reconciles a lost/ambiguous create response by searching
  /// admin-resource-list for a resource matching [filePath] plus stable
  /// metadata.
  ///
  /// Returns [ReconcileOutcome.adopted] when exactly one match is found (the
  /// caller should adopt its id), [ReconcileOutcome.notFound] when no match
  /// exists (safe to create again), [ReconcileOutcome.ambiguous] when multiple
  /// matches exist (needs manual review), and [ReconcileOutcome.error] when
  /// reconciliation itself failed.
  ///
  /// This is best-effort and not atomic: admin-resource-list has no
  /// file_path/client-id filter and returns at most 100 items per page, so
  /// matches on large or edited datasets can be missed or ambiguous.
  Future<ReconcileOutcome> reconcileCreate({
    required String accessToken,
    required String filePath,
    required String title,
    required String subject,
    required String category,
    required int? fileSizeBytes,
    int maxPages = 10,
  }) async {
    final normTitle = _norm(title);
    final normSubject = _norm(subject);
    final normCategory = _norm(category);

    for (var page = 0; page < maxPages; page++) {
      final listResult = await listResources(
        body: {
          'page': page,
          'pageSize': 100,
          'q': title, // title ILIKE search is the only server-side filter
        },
        accessToken: accessToken,
      );

      if (!listResult.isSuccess) {
        // Transient list failure: stop and report error so the caller can
        // mark needsReview rather than guessing.
        return ReconcileOutcome.error;
      }

      final items = listResult.successValue!.items;
      final matches = <ResourceListItem>[];

      for (final item in items) {
        if (item.filePath == null || item.filePath!.isEmpty) continue;
        if (item.filePath != filePath) continue;
        if (_norm(item.title ?? '') != normTitle) continue;
        if (_norm(item.subject ?? '') != normSubject) continue;
        if (_norm(item.category ?? '') != normCategory) continue;
        if (fileSizeBytes != null &&
            item.fileSize != null &&
            item.fileSize != fileSizeBytes) {
          continue;
        }
        matches.add(item);
      }

      if (matches.length == 1) {
        return ReconcileOutcome.adopted;
      }
      if (matches.length > 1) {
        return ReconcileOutcome.ambiguous;
      }

      // No match on this page; if there are no more items, stop.
      if (items.isEmpty || items.length < 100) break;
    }

    return ReconcileOutcome.notFound;
  }

  String _norm(String value) =>
      value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
}
