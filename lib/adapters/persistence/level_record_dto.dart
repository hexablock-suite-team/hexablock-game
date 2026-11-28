/// JSON-serializable DTO representing a single level's best outcome.
final class LevelRecordDto {
  final int stars;
  final int bestScore;
  final int bestMoves;
  final int bestElapsedMs;

  const LevelRecordDto({
    required this.stars,
    required this.bestScore,
    required this.bestMoves,
    required this.bestElapsedMs,
  });

  factory LevelRecordDto.fromJson(Map<String, Object?> json) {
    return LevelRecordDto(
      stars: (json['stars'] as num).toInt(),
      bestScore: (json['bestScore'] as num).toInt(),
      bestMoves: (json['bestMoves'] as num).toInt(),
      bestElapsedMs: (json['bestElapsedMs'] as num).toInt(),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'stars': stars,
    'bestScore': bestScore,
    'bestMoves': bestMoves,
    'bestElapsedMs': bestElapsedMs,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LevelRecordDto &&
          other.stars == stars &&
          other.bestScore == bestScore &&
          other.bestMoves == bestMoves &&
          other.bestElapsedMs == bestElapsedMs;

  @override
  int get hashCode => Object.hash(stars, bestScore, bestMoves, bestElapsedMs);

  @override
  String toString() =>
      'LevelRecordDto(stars: $stars, bestScore: $bestScore, bestMoves: $bestMoves, bestElapsedMs: $bestElapsedMs)';
}
