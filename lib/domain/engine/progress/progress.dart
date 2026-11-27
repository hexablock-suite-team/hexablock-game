import 'dart:math' as math;

import 'level_record.dart';

/// Unified, immutable, monotonic player progress record keyed by [gameId]
/// (BR-G3).
final class Progress {
  final String gameId;
  final int bestScore;
  final Map<String, LevelRecord> levelRecords;

  Progress({
    required this.gameId,
    required this.bestScore,
    Map<String, LevelRecord> levelRecords = const {},
  }) : levelRecords = Map<String, LevelRecord>.unmodifiable(levelRecords);

  factory Progress.empty(String gameId) =>
      Progress(gameId: gameId, bestScore: 0);

  factory Progress.highScore(String gameId, int score) =>
      Progress(gameId: gameId, bestScore: score);

  /// Monotonically merges two [Progress] records for the same [gameId].
  Progress merge(Progress other) {
    if (other.gameId != gameId) {
      throw ArgumentError(
        'Cannot merge Progress for different gameIds ($gameId vs ${other.gameId}).',
      );
    }
    final mergedLevels = Map<String, LevelRecord>.of(levelRecords);
    for (final entry in other.levelRecords.entries) {
      final existing = mergedLevels[entry.key];
      mergedLevels[entry.key] =
          existing == null ? entry.value : existing.merge(entry.value);
    }
    return Progress(
      gameId: gameId,
      bestScore: math.max(bestScore, other.bestScore),
      levelRecords: mergedLevels,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! Progress ||
        other.gameId != gameId ||
        other.bestScore != bestScore ||
        other.levelRecords.length != levelRecords.length) {
      return false;
    }
    for (final entry in levelRecords.entries) {
      if (other.levelRecords[entry.key] != entry.value) {
        return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    gameId,
    bestScore,
    Object.hashAllUnordered(
      levelRecords.entries.map((e) => Object.hash(e.key, e.value)),
    ),
  );

  @override
  String toString() =>
      'Progress(gameId: $gameId, bestScore: $bestScore, levels: ${levelRecords.length})';
}
