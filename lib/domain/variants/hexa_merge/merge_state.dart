import '../../engine/core/game_state.dart';
import '../../engine/core/mergeable.dart';
import '../../topology/hex_board.dart';

/// Immutable Hexa Merge play state holding the hexagonal [board] and victory
/// [target] cell value.
final class MergeState<TCell extends IMergeable<TCell>>
    implements IGameState<TCell> {
  @override
  final HexBoard<TCell> board;

  final TCell target;

  const MergeState({required this.board, required this.target});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MergeState<TCell> &&
          other.board == board &&
          other.target == target;

  @override
  int get hashCode => Object.hash(board, target);

  @override
  String toString() =>
      'MergeState(occupied: ${board.occupiedCount}, target: $target)';
}
