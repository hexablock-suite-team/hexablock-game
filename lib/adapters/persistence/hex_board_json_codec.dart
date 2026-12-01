import 'package:hexa/domain/domain.dart';

import 'saved_session_format_exception.dart';

/// Shared pure-Dart JSON helpers for codecs serializing regular hexagonal
/// [HexBoard] cell maps (`ADR-0009`).
abstract final class HexBoardJsonCodec {
  static const String keyBoardRadius = 'boardRadius';
  static const String keyCells = 'cells';
  static const String keyQ = 'q';
  static const String keyR = 'r';

  /// Extracts the radius of a [HexagonShape] from [board], throwing
  /// [SavedSessionFormatException] for unsupported board shapes.
  static int requireHexagonRadius<TCell>(
    HexBoard<TCell> board, {
    required String codecName,
  }) {
    final shape = board.shape;
    if (shape is! HexagonShape) {
      throw SavedSessionFormatException(
        '$codecName requires HexagonShape, got ${shape.runtimeType}.',
      );
    }
    return shape.radius;
  }

  /// Encodes a coordinate-keyed map deterministically sorted by `(q, r)`.
  static List<Map<String, Object?>> encodeCells<TCell>(
    Map<Coord, TCell> cells, {
    required String valueKey,
    required Object? Function(TCell value) encodeValue,
  }) {
    final entries = cells.entries.toList()
      ..sort((a, b) {
        final byQ = a.key.q.compareTo(b.key.q);
        return byQ != 0 ? byQ : a.key.r.compareTo(b.key.r);
      });
    return <Map<String, Object?>>[
      for (final entry in entries)
        <String, Object?>{
          keyQ: entry.key.q,
          keyR: entry.key.r,
          valueKey: encodeValue(entry.value),
        },
    ];
  }

  /// Reads and validates a non-negative integer field from [json].
  static int readNonNegativeInt(
    Map<String, Object?> json,
    String key, {
    required String stateName,
  }) {
    final value = json[key];
    if (value is! int || value < 0) {
      throw SavedSessionFormatException(
        '$stateName field "$key" must be a non-negative integer.',
      );
    }
    return value;
  }

  /// Decodes a JSON list of `{q, r, <valueKey>}` cell entries with duplicate
  /// detection and optional [shape] bounds enforcement.
  static Map<Coord, TCell> decodeCells<TCell>(
    Object? rawCells, {
    required String valueKey,
    required String context,
    required TCell Function(Object? rawValue, Coord coord, int index)
    decodeValue,
    HexagonShape? shape,
  }) {
    if (rawCells is! List<Object?>) {
      throw SavedSessionFormatException('$context must be a JSON list.');
    }
    final decoded = <Coord, TCell>{};
    for (var i = 0; i < rawCells.length; i++) {
      final item = rawCells[i];
      if (item is! Map<Object?, Object?>) {
        throw SavedSessionFormatException(
          '$context[$i] must be a JSON object.',
        );
      }
      final q = item[keyQ];
      final r = item[keyR];
      if (q is! int || r is! int) {
        throw SavedSessionFormatException(
          '$context[$i] must contain integer "$keyQ" and "$keyR".',
        );
      }
      final coord = Coord(q, r);
      if (shape != null && !shape.contains(coord)) {
        throw SavedSessionFormatException(
          'Board coordinate $coord is outside HexagonShape(radius: ${shape.radius}).',
        );
      }
      if (decoded.containsKey(coord)) {
        throw SavedSessionFormatException(
          'Duplicate coordinate $coord in $context.',
        );
      }
      decoded[coord] = decodeValue(item[valueKey], coord, i);
    }
    return decoded;
  }
}
