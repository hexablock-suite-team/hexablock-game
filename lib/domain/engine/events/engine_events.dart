import '../core/domain_event.dart';
import '../core/move.dart';

/// Emitted after a validated [Move] is applied and resolved.
final class MovePlayed<TMove extends IMove> implements IDomainEvent {
  final TMove move;

  const MovePlayed(this.move);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MovePlayed<TMove> && other.move == move;

  @override
  int get hashCode => move.hashCode;

  @override
  String toString() => 'MovePlayed($move)';
}

/// Emitted when [UndoableEngine] successfully undoes a move.
final class MoveUndone implements IDomainEvent {
  const MoveUndone();

  @override
  bool operator ==(Object other) => other is MoveUndone;

  @override
  int get hashCode => (MoveUndone).hashCode;

  @override
  String toString() => 'MoveUndone()';
}

/// Emitted when [UndoableEngine] successfully redoes a previously undone move.
final class MoveRedone implements IDomainEvent {
  const MoveRedone();

  @override
  bool operator ==(Object other) => other is MoveRedone;

  @override
  int get hashCode => (MoveRedone).hashCode;

  @override
  String toString() => 'MoveRedone()';
}

/// Emitted when a turn transitions the session to [GameStatus.won].
final class Victory implements IDomainEvent {
  const Victory();

  @override
  bool operator ==(Object other) => other is Victory;

  @override
  int get hashCode => (Victory).hashCode;

  @override
  String toString() => 'Victory()';
}

/// Emitted when a turn transitions the session to [GameStatus.lost].
final class GameOver implements IDomainEvent {
  const GameOver();

  @override
  bool operator ==(Object other) => other is GameOver;

  @override
  int get hashCode => (GameOver).hashCode;

  @override
  String toString() => 'GameOver()';
}
