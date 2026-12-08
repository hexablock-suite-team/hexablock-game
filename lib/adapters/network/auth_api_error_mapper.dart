import 'dart:convert';

import 'package:hexa/application/application.dart';

/// Parsed backend JSON error envelope used by HTTP adapters (`ADR-0012`).
final class ApiErrorEnvelope {
  final int statusCode;
  final String message;
  final String? field;
  final Map<String, String> fieldErrors;

  const ApiErrorEnvelope({
    required this.statusCode,
    required this.message,
    this.field,
    this.fieldErrors = const <String, String>{},
  });

  /// Defensively parses a JSON error payload; tolerates plain-text or empty
  /// bodies without throwing.
  factory ApiErrorEnvelope.parse({
    required int statusCode,
    required String body,
  }) {
    if (body.trim().isEmpty) {
      return ApiErrorEnvelope(statusCode: statusCode, message: '');
    }

    Object? decoded;
    try {
      decoded = jsonDecode(body);
    } on FormatException {
      return ApiErrorEnvelope(statusCode: statusCode, message: '');
    }

    if (decoded is! Map<Object?, Object?>) {
      return ApiErrorEnvelope(statusCode: statusCode, message: '');
    }

    final rawMessage = decoded['message'];
    final message = switch (rawMessage) {
      final String text => text.trim(),
      final List<Object?> items => items
          .whereType<String>()
          .map((item) => item.trim())
          .where((item) => item.isNotEmpty)
          .join('; '),
      _ => '',
    };

    final rawField = decoded['field'];
    final field = rawField is String && rawField.trim().isNotEmpty
        ? rawField.trim()
        : null;

    final fieldErrors = _parseFieldErrors(
      decoded['fieldErrors'] ?? decoded['errors'],
    );

    return ApiErrorEnvelope(
      statusCode: statusCode,
      message: message,
      field: field,
      fieldErrors: fieldErrors,
    );
  }

  static Map<String, String> _parseFieldErrors(Object? raw) {
    if (raw is! Map<Object?, Object?>) {
      return const <String, String>{};
    }
    final parsed = <String, String>{};
    for (final entry in raw.entries) {
      final key = entry.key;
      final value = entry.value;
      if (key is! String || key.trim().isEmpty) {
        continue;
      }
      if (value is String && value.trim().isNotEmpty) {
        parsed[key] = value.trim();
      } else if (value is List<Object?>) {
        final joined = value
            .whereType<String>()
            .map((item) => item.trim())
            .where((item) => item.isNotEmpty)
            .join('; ');
        if (joined.isNotEmpty) {
          parsed[key] = joined;
        }
      }
    }
    return Map<String, String>.unmodifiable(parsed);
  }
}

/// Maps HTTP error status codes and bodies on authentication endpoints into
/// typed [AuthSyncException]s (`UC-012`, `UC-013`, `BR-013-3`, `ADR-0012`).
abstract final class AuthApiErrorMapper {
  static AuthSyncException mapAuthError({
    required int statusCode,
    required String body,
  }) {
    final envelope = ApiErrorEnvelope.parse(statusCode: statusCode, body: body);

    return switch (statusCode) {
      // Never surface server hints that distinguish unknown identifier vs wrong
      // password (`BR-013-3`, `AC-013-2`).
      401 => const InvalidCredentialsException(),
      400 || 422 => ApiValidationException(
        message: envelope.message.isEmpty
            ? 'Validation failed'
            : envelope.message,
        fieldErrors: envelope.fieldErrors,
      ),
      409 => DuplicateAccountException(
        field: envelope.field,
        message: envelope.message.isEmpty
            ? 'Account already exists'
            : envelope.message,
      ),
      _ => NetworkUnavailableException(
        'Backend authentication request failed (HTTP $statusCode)',
      ),
    };
  }
}
