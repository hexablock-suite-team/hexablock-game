import '../persistence/progress_dto.dart';
import 'progress_sync_mapper.dart';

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
      parsed.add(ProgressSyncMapper.parseValidatedProgressDto(itemMap));
    }
    return ProgressListResponseDto(items: parsed);
  }
}
