import 'dart:convert';

import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';

import '../persistence/progress_dto.dart';
import '../persistence/progress_mapper.dart';
import 'auth_api_error_mapper.dart';
import 'progress_list_response_dto.dart';

/// Pure-Dart JSON codec/mapper for `GET /progress` and `PUT /progress`
/// payloads, reusing [ProgressDto] and [ProgressMapper] (`UC-016`, `ADR-0012`).
final class ProgressSyncMapper {
  final ProgressMapper _progressMapper;

  const ProgressSyncMapper({
    this._progressMapper = const ProgressMapper(),
  });

  /// Encodes [progress] into the `PUT /progress` request JSON shape
  /// (`{ gameId, bestScore, levelRecords }`).
  Map<String, Object?> encodeUpsertRequest(Progress progress) =>
      _progressMapper.toJson(progress);

  /// Decodes a `GET /progress` response body into a map keyed by canonical
  /// `gameId`, monotonically merging any duplicate `gameId` entries (`BR-G3`).
  ///
  /// Throws [FormatException] when the response body is malformed.
  Map<String, Progress> decodeFetchResponse(String body) {
    final map = _decodeJsonObject(body);
    final listDto = ProgressListResponseDto.fromJson(map);
    final result = <String, Progress>{};
    for (final itemDto in listDto.items) {
      final progress = _progressMapper.toDomain(itemDto);
      final existing = result[progress.gameId];
      result[progress.gameId] = existing == null
          ? progress
          : existing.merge(progress);
    }
    return Map<String, Progress>.unmodifiable(result);
  }

  /// Decodes a `PUT /progress` response body (`ProgressDto`) into domain
  /// [Progress].
  ///
  /// Throws [FormatException] when the response body is malformed.
  Progress decodeUpsertResponse(String body) {
    final map = _decodeJsonObject(body);
    return _progressMapper.toDomain(parseValidatedProgressDto(map));
  }

  /// Validates mandatory `gameId` / `bestScore` fields and parses [json] into
  /// [ProgressDto], throwing [FormatException] when malformed.
  static ProgressDto parseValidatedProgressDto(Map<String, Object?> json) {
    final rawGameId = json['gameId'];
    if (rawGameId is! String || rawGameId.trim().isEmpty) {
      throw const FormatException('Missing or empty gameId in ProgressDto');
    }
    if (json['bestScore'] is! num) {
      throw const FormatException('Missing or invalid bestScore in ProgressDto');
    }
    try {
      return ProgressDto.fromJson(json);
    } on TypeError catch (error) {
      throw FormatException('Malformed ProgressDto: $error');
    }
  }

  static Map<String, Object?> _decodeJsonObject(String body) {
    final decoded = jsonDecode(body);
    if (decoded is! Map<Object?, Object?>) {
      throw const FormatException('Expected JSON object');
    }
    return <String, Object?>{
      for (final entry in decoded.entries)
        if (entry.key is String) entry.key as String: entry.value,
    };
  }
}

/// Maps HTTP error status codes and bodies on authenticated progress endpoints
/// into typed [AuthSyncException]s (`UC-016`, `AC-016-2`, `UC-016 E2`,
/// `ADR-0012`).
abstract final class ProgressSyncErrorMapper {
  static AuthSyncException mapError({
    required int statusCode,
    required String body,
  }) {
    final envelope = ApiErrorEnvelope.parse(statusCode: statusCode, body: body);

    return switch (statusCode) {
      401 => SessionExpiredException(
        envelope.message.isEmpty ? 'Session expired' : envelope.message,
      ),
      400 || 422 => ApiValidationException(
        message: envelope.message.isEmpty
            ? 'Validation failed'
            : envelope.message,
        fieldErrors: envelope.fieldErrors,
      ),
      _ => NetworkUnavailableException(
        'Backend progress sync request failed (HTTP $statusCode)',
      ),
    };
  }
}
