import '../../engine/core/game_state.dart';
import '../../topology/hex_board.dart';
import '../../topology/piece.dart';
import 'hex_color.dart';

/// Immutable Hexa Lines play state holding the hexagonal [board], fixed-slot
/// [tray] of available pieces, and consecutive-clear [streak].
final class LinesState implements IGameState<HexColor> {
  @override
  final HexBoard<HexColor> board;

  final List<Piece<HexColor>?> tray;

  final int streak;

  LinesState({
    required this.board,
    required Iterable<Piece<HexColor>?> tray,
    this.streak = 0,
  }) : tray = List<Piece<HexColor>?>.unmodifiable(tray) {
    if (streak < 0) {
      throw ArgumentError.value(streak, 'streak', 'Streak must be non-negative.');
    }
  }

  bool get isTrayEmpty => tray.every((piece) => piece == null);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! LinesState ||
        other.board != board ||
        other.streak != streak ||
        other.tray.length != tray.length) {
      return false;
    }
    for (var i = 0; i < tray.length; i++) {
      if (other.tray[i] != tray[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(board, streak, Object.hashAll(tray));

  @override
  String toString() =>
      'LinesState(occupied: ${board.occupiedCount}, tray: $tray, streak: $streak)';
}
