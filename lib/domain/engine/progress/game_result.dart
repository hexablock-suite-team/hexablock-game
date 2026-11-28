import '../core/game_status.dart';
import '../core/score.dart';

/// Immutable summary of a finished [GameSession] used to update [Progress].
final class GameResult {
  final Score score;
  final GameStatus status;
  final int moveCount;
  final Duration elapsed;
  final String? levelId;

  const GameResult({
    required this.score,
    required this.status,
    required this.moveCount,
    required this.elapsed,
    this.levelId,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GameResult &&
          other.score == score &&
          other.status == status &&
          other.moveCount == moveCount &&
          other.elapsed == elapsed &&
          other.levelId == levelId;

  @override
  int get hashCode => Object.hash(score, status, moveCount, elapsed, levelId);
}
