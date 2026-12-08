import '../persistence/progress_dto.dart';

/// Response DTO for `GET /progress` (`{ items: [ ProgressDto, ... ] }`)
/// (`UC-016`, `RF-011`, `ADR-0012`).
final class ProgressListResponseDto {
  final List<ProgressDto> items;

  ProgressListResponseDto({required List<ProgressDto> items})
    : items = List<ProgressDto>.unmodifiable(items);

  /// Parses `{ "items": [ ... ] }`, throwing [FormatException] when the
  /// structure or any item is malformed.
  factory ProgressListResponseDto.fromJson(Map<String, Object?> json) {
    final rawItems = json['items'];
    if (rawItems is! List<Object?>) {
      throw const FormatException('Missing or invalid items list');
    }

    final parsed = <ProgressDto>[];
    for (final rawItem in rawItems) {
      if (rawItem is! Map<Object?, Object?>) {
        throw const FormatException('Expected JSON object in progress items');
      }
      final itemMap = <String, Object?>{
        for (final entry in rawItem.entries)
          if (entry.key is String) entry.key as String: entry.value,
      };
      parsed.add(_parseValidatedProgressDto(itemMap));
    }
    return ProgressListResponseDto(items: parsed);
  }

  static ProgressDto _parseValidatedProgressDto(Map<String, Object?> json) {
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
}
