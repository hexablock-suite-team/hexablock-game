import '../core/game_snapshot.dart';
import '../core/move.dart';

/// Command + Memento entry pairing a played [move] with its [before] and
/// [after] [GameSnapshot] states for undo and redo.
final class MoveCommand<TState> {
  final IMove move;
  final GameSnapshot<TState> before;
  final GameSnapshot<TState> after;

  const MoveCommand({
    required this.move,
    required this.before,
    required this.after,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MoveCommand<TState> &&
          other.move == move &&
          other.before == before &&
          other.after == after;

  @override
  int get hashCode => Object.hash(move, before, after);
}
