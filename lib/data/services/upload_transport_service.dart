import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../core/config/supabase_config.dart';

/// Successful upload result from the admin upload function.
class UploadSuccess {
  final String bucket;
  final String path;

  UploadSuccess(this.bucket, this.path);
}

/// Failure information from a failed upload attempt.
class UploadFailure implements Exception {
  final String message;
  final String? code;
  final bool isTransient;
  final String? diagnosticCode;

  UploadFailure({
    required this.message,
    this.code,
    this.isTransient = false,
    this.diagnosticCode,
  });

  @override
  String toString() => message;
}

/// Overall result of an upload attempt, either success or failure.
class UploadResult {
  final bool? success;
  final bool? failure;
  final UploadSuccess? successValue;
  final UploadFailure? failureValue;
  bool get isSuccess => success == true;
  bool get isFailure => failure == true;

  UploadResult._({
    this.success,
    this.failure,
    this.successValue,
    this.failureValue,
  });

  factory UploadResult.success(UploadSuccess success) => UploadResult._(
        success: true,
        failure: false,
        successValue: success,
      );

  factory UploadResult.failure(UploadFailure failure) => UploadResult._(
        success: false,
        failure: true,
        failureValue: failure,
      );

  factory UploadResult.pending() => UploadResult._(
        success: null,
        failure: null,
      );
}

/// Transport service for uploading files to the Supabase admin upload function.
///
/// Uses an injectible [http.Client] for making HTTP requests.
/// The upload function expects a multipart/form-data POST with fields:
/// - "bucket": "documents" | "covers"
/// - "file": the file data
///
/// Success: 201 with ok, bucket and path where path is "<uuid>/<uuid>.<ext>"
/// Errors: 400 invalid_request/file_required, 413 file_too_large, 415
/// unsupported_type, 500 upload_failed
class UploadTransportService {
  final http.Client httpClient;

  UploadTransportService({http.Client? httpClient}) : httpClient = httpClient ?? http.Client();

  static const _timeout = Duration(minutes: 2);

  /// Uploads a file to the admin upload function.
  ///
  /// [bucket] must be either "documents" or "covers".
  /// [filePath] is the local path to the file to upload.
  /// [accessToken] is the auth token for authorization.
  ///
  /// Returns [UploadResult] which contains either success or failure.
  Future<UploadResult> uploadFile({
    required String bucket,
    required String filePath,
    required String accessToken,
  }) async {
    // Check if file exists
    final file = File(filePath);
    if (!await file.exists()) {
      return UploadResult.failure(UploadFailure(
        message: 'file_required',
        code: 'file_required',
        isTransient: false,
        diagnosticCode: 'upload_failed',
      ));
    }

    final uri = Uri.parse(SupabaseConfig.adminUploadFunctionUrl);

    // Determine content type based on file extension
    final ext = filePath.split('.').last.toLowerCase();
    String contentType;
    switch (ext) {
      case 'pdf':
      case 'doc':
      case 'docx':
      case 'txt':
        contentType = 'application/pdf';
        break;
      case 'jpg':
      case 'jpeg':
        contentType = 'image/jpeg';
        break;
      case 'png':
        contentType = 'image/png';
        break;
      case 'gif':
        contentType = 'image/gif';
        break;
      case 'webp':
        contentType = 'image/webp';
        break;
      default:
        contentType = 'application/octet-stream';
    }
    // Use contentType to avoid unused variable warning
    if (contentType.isEmpty) {
      contentType = 'application/octet-stream';
    }

    try {
      final request = http.MultipartRequest('POST', uri)
        ..fields['bucket'] = bucket
        ..files.add(http.MultipartFile('file', file.readAsBytes().asStream(), await file.length(),
            filename: filePath.split(RegExp(r'[\\/]')).last))
        ..headers['Authorization'] = 'Bearer $accessToken';

      // Use the injected client so requests are testable and timeout-controlled
      final streamedResponse = await httpClient.send(request).timeout(_timeout);

      final response = await http.Response.fromStream(streamedResponse);

      // Map response status codes to results. Bodies are decoded defensively so a
      // malformed or empty body never escapes into the generic catch and leaks
      // an opaque 'http_error'.
      final int status = response.statusCode;
      final Map<String, dynamic> body = _decodeBody(response.body);

      switch (status) {
        case 201:
          if (body['ok'] == true && body['bucket'] != null && body['path'] != null) {
            return UploadResult.success(UploadSuccess(
              body['bucket'].toString(),
              body['path'].toString(),
            ));
          }
          // Non-canonical success body: treat as a server-side failure so the
          // caller still gets a typed failure instead of an opaque generic error.
          return UploadResult.failure(UploadFailure(
            message: 'server_unavailable',
            code: 'server_unavailable',
            isTransient: true,
            diagnosticCode: 'http_201',
          ));
        case 400:
          final String? errorCode = body['error']?.toString();
          return UploadResult.failure(UploadFailure(
            message: errorCode ?? 'invalid_request',
            code: errorCode ?? 'invalid_request',
            isTransient: _isTransientStatus(400),
            diagnosticCode: _diagnosticCodeForError(body, 400),
          ));
        case 413:
          return UploadResult.failure(UploadFailure(
            message: 'file_too_large',
            code: 'file_too_large',
            isTransient: _isTransientStatus(413),
            diagnosticCode: _diagnosticCodeForError(body, 413),
          ));
        case 415:
          return UploadResult.failure(UploadFailure(
            message: 'unsupported_type',
            code: 'unsupported_type',
            isTransient: _isTransientStatus(415),
            diagnosticCode: _diagnosticCodeForError(body, 415),
          ));
        case 500:
          return UploadResult.failure(UploadFailure(
            message: 'upload_failed',
            code: 'server_unavailable',
            isTransient: true,
            diagnosticCode: _diagnosticCodeForError(body, 500),
          ));
        default:
          return UploadResult.failure(UploadFailure(
            message: 'server_unavailable',
            code: 'server_unavailable',
            isTransient: _isTransientStatus(status),
            diagnosticCode: _diagnosticCodeForError(body, status),
          ));
      }
      // Should not reach here
      return UploadResult.failure(UploadFailure(
        message: 'unexpected_error',
        isTransient: true,
        diagnosticCode: 'http_error',
      ));
    } on SocketException {
      return UploadResult.failure(UploadFailure(
        message: 'network_error',
        code: 'network_error',
        isTransient: true,
        diagnosticCode: 'network_error',
      ));
    } on TimeoutException {
      return UploadResult.failure(UploadFailure(
        message: 'network_error',
        code: 'network_error',
        isTransient: true,
        diagnosticCode: 'network_error',
      ));
    } on http.ClientException {
      return UploadResult.failure(UploadFailure(
        message: 'network_error',
        code: 'network_error',
        isTransient: true,
        diagnosticCode: 'network_error',
      ));
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[upload-transport] unexpected error: $e');
      }
      return UploadResult.failure(UploadFailure(
        message: 'http_error',
        isTransient: true,
        diagnosticCode: 'http_error',
      ));
    }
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

  /// Determines if a status code represents a transient error.
  bool _isTransientStatus(int statusCode) {
    // 5xx errors are transient (server unavailable)
    if (statusCode >= 500) return true;
    // 400, 413, 415 are non-transient (client errors)
    return false;
  }

  /// Generates a safe diagnostic code following the allowlist pattern.
  ///
  /// Allowlist: {'upload_failed'}
  /// Pattern: ^[A-Za-z0-9_.-]{1,64}$
  /// Fallback: 'http_<status>'
  String _diagnosticCodeForError(Map<String, dynamic> body, int statusCode) {
    // Check for 'error' key in body
    final code = body['error']?.toString();
    if (code != null && code.isNotEmpty) {
      final allowlist = {'upload_failed'};
      if (allowlist.contains(code)) return code;

      final pattern = RegExp(r'^[A-Za-z0-9_.-]{1,64}$');
      final match = pattern.firstMatch(code);
      if (match != null) return match.group(0)!;
    }

    // Check for 'code' key in body
    final code2 = body['code']?.toString();
    if (code2 != null && code2.isNotEmpty) {
      final allowlist = {'upload_failed'};
      if (allowlist.contains(code2)) return code2;

      final pattern = RegExp(r'^[A-Za-z0-9_.-]{1,64}$');
      final match = pattern.firstMatch(code2);
      if (match != null) return match.group(0)!;
    }

    // Fallback: http_<status>
    return 'http_$statusCode';
  }
}