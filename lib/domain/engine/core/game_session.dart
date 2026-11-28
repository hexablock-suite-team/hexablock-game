import 'game_status.dart';
import 'score.dart';

/// Variant-agnostic runtime envelope pairing a [GameState] with accumulated
/// score, outcome status, and move count.
final class GameSession<TState> {
  final TState state;
  final Score score;
  final GameStatus status;
  final int moveCount;

  const GameSession({
    required this.state,
    required this.score,
    required this.status,
    required this.moveCount,
  });

  GameSession<TState> copyWith({
    TState? state,
    Score? score,
    GameStatus? status,
    int? moveCount,
  }) => GameSession<TState>(
    state: state ?? this.state,
    score: score ?? this.score,
    status: status ?? this.status,
    moveCount: moveCount ?? this.moveCount,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GameSession<TState> &&
          other.state == state &&
          other.score == score &&
          other.status == status &&
          other.moveCount == moveCount;

  @override
  int get hashCode => Object.hash(state, score, status, moveCount);

  @override
  String toString() =>
      'GameSession(score: $score, status: $status, moveCount: $moveCount)';
}
