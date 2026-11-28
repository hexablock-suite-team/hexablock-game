import 'dart:math' as math;

/// Best recorded outcome for a single level (stars, score, moves, elapsed).
final class LevelRecord {
  final int stars;
  final int bestScore;
  final int bestMoves;
  final Duration bestElapsed;

  const LevelRecord({
    required this.stars,
    required this.bestScore,
    required this.bestMoves,
    required this.bestElapsed,
  });

  /// Monotonically merges [other], keeping highest stars/score and fewest
  /// moves / shortest elapsed duration.
  LevelRecord merge(LevelRecord other) => LevelRecord(
    stars: math.max(stars, other.stars),
    bestScore: math.max(bestScore, other.bestScore),
    bestMoves: math.min(bestMoves, other.bestMoves),
    bestElapsed:
        bestElapsed <= other.bestElapsed ? bestElapsed : other.bestElapsed,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LevelRecord &&
          other.stars == stars &&
          other.bestScore == bestScore &&
          other.bestMoves == bestMoves &&
          other.bestElapsed == bestElapsed;

  @override
  int get hashCode => Object.hash(stars, bestScore, bestMoves, bestElapsed);

  @override
  String toString() =>
      'LevelRecord(stars: $stars, bestScore: $bestScore, bestMoves: $bestMoves, bestElapsed: $bestElapsed)';
}
