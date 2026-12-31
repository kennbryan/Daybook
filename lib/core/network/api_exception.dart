import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'api_config.dart';

/// Normalized API error with optional server-side per-field validation messages.
class ApiException implements Exception {
  const ApiException(
    this.message, {
    this.fieldErrors = const {},
    this.statusCode,
  });

  final String message;

  /// Validation errors keyed by field name, e.g. `{'email': 'Already taken'}`.
  final Map<String, String> fieldErrors;

  /// HTTP status code, or null when the request failed before getting a response.
  final int? statusCode;

  bool get isUnauthorized => statusCode == 401;

  /// Converts a [DioException] into a user-friendly [ApiException].
  factory ApiException.fromDio(DioException error, {String baseUrl = apiUrl}) {
    final res = error.response;
    if (res == null) {
      return switch (error.type) {
        DioExceptionType.connectionTimeout ||
        DioExceptionType.sendTimeout ||
        DioExceptionType.receiveTimeout =>
          const ApiException('Request timed out. Check your connection and try again.'),
        DioExceptionType.cancel => const ApiException('Request was cancelled.'),
        _ => isServerAllowed(baseUrl)
            ? ApiException(
                // The address helps while developing and means nothing to users.
                "Couldn't reach the server${kReleaseMode ? '' : ' ($baseUrl)'}. Check your connection.",
              )
            : const ApiException("Accounts aren't available in this version of the app."),
      };
    }

    final status = res.statusCode;
    final data = res.data;
    String? serverMessage;
    final fields = <String, String>{};

    if (data is Map) {
      final rawMsg = data['error'] ?? data['message'];
      if (rawMsg is String && rawMsg.trim().isNotEmpty) {
        serverMessage = rawMsg.trim();
      }
      final rawFields = data['detail'] ?? data['errors'];
      if (rawFields is Map) {
        for (final entry in rawFields.entries) {
          final key = '${entry.key}';
          final value = entry.value;
          if (value is String && value.trim().isNotEmpty) {
            fields[key] = value.trim();
          } else if (value is List && value.isNotEmpty) {
            fields[key] = '${value.first}'.trim();
          }
        }
      }
    }

    final fallback = switch (status) {
      400 || 422 => 'Please check your input and try again.',
      401 => 'Your session has expired. Please sign in again.',
      403 => 'You do not have permission to do that.',
      404 => 'The requested data was not found.',
      final code? when code >= 500 => 'Server error ($code). Please try again later.',
      _ => 'Request failed (status ${status ?? 'unknown'}).',
    };

    return ApiException(
      serverMessage ?? fallback,
      fieldErrors: fields,
      statusCode: status,
    );
  }

  @override
  String toString() => message;
}
