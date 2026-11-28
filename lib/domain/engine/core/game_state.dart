import '../../topology/board.dart';

/// Variant-specific immutable play state that always owns a [Board].
abstract interface class IGameState<TCell> {
  Board<TCell> get board;
}
