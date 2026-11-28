import '../../engine/core/game_status.dart';
import '../../engine/core/rejection.dart';
import '../../engine/core/transition.dart';
import '../../engine/core/validation_result.dart';
import '../../engine/random/piece_source.dart';
import '../../engine/rules/game_rules.dart';
import '../../topology/coord.dart';
import '../../topology/hex_board.dart';
import '../../topology/line.dart';
import '../../topology/piece.dart';
import 'hex_color.dart';
import 'hexa_lines_events.dart';
import 'lines_state.dart';
import 'place_piece.dart';

/// Rule strategy implementing Hexa Lines placement, simultaneous multi-axis
/// line clearing, tray replenishment, and defeat evaluation.
final class HexaLinesRules
    implements IGameRules<HexColor, PlacePiece, LinesState> {
  final IPieceSource<Piece<HexColor>> pieceSource;
  final int traySize;

  HexaLinesRules({required this.pieceSource, this.traySize = 3}) {
    if (traySize < 1) {
      throw ArgumentError.value(
        traySize,
        'traySize',
        'Tray size must be at least 1.',
      );
    }
  }

  @override
  ValidationResult validate(LinesState state, PlacePiece move) {
    if (move.slotIndex < 0 || move.slotIndex >= state.tray.length) {
      return const ValidationResult.rejected(Rejection.invalidMove);
    }
    final piece = state.tray[move.slotIndex];
    if (piece == null) {
      return const ValidationResult.rejected(Rejection.invalidMove);
    }
    if (!state.board.canPlace(piece, move.origin)) {
      return const ValidationResult.rejected(Rejection.invalidMove);
    }
    return const ValidationResult.valid();
  }

  @override
  Transition<LinesState> apply(LinesState state, PlacePiece move) {
    final piece = state.tray[move.slotIndex]!;
    final nextBoard = state.board.place(piece, move.origin);
    final nextTray = List<Piece<HexColor>?>.of(state.tray)
      ..[move.slotIndex] = null;
    final nextStreak = _hasCompletedLine(nextBoard) ? state.streak : 0;

    return Transition<LinesState>(
      state: LinesState(
        board: nextBoard,
        tray: nextTray,
        streak: nextStreak,
      ),
      events: [
        PiecePlaced(
          slotIndex: move.slotIndex,
          origin: move.origin,
          cellCount: piece.cellCount,
        ),
      ],
    );
  }

  @override
  Transition<LinesState>? resolveStep(LinesState state) {
    final completedLines = _completedLines(state.board);
    if (completedLines.isNotEmpty) {
      final clearedCoords = <Coord>{
        for (final line in completedLines) ...line.coords,
      };
      final remainingCells = <Coord, HexColor>{
        for (final entry in state.board.cells.entries)
          if (!clearedCoords.contains(entry.key)) entry.key: entry.value,
      };
      final nextBoard = HexBoard<HexColor>(
        shape: state.board.shape,
        cells: remainingCells,
      );
      return Transition<LinesState>(
        state: LinesState(
          board: nextBoard,
          tray: state.tray,
          streak: state.streak + 1,
        ),
        events: [for (final line in completedLines) LineCleared(line)],
      );
    }

    if (state.isTrayEmpty) {
      final refilled = List<Piece<HexColor>>.generate(
        traySize,
        (_) => pieceSource.next(),
      );
      return Transition<LinesState>(
        state: LinesState(
          board: state.board,
          tray: refilled,
          streak: state.streak,
        ),
        events: [TrayRefilled(refilled)],
      );
    }

    return null;
  }

  @override
  GameStatus evaluate(LinesState state) {
    final emptyCoords = [
      for (final coord in state.board.shape.cells())
        if (state.board.isEmpty(coord)) coord,
    ];
    for (final piece in state.tray) {
      if (piece == null) continue;
      final referenceOffset = piece.cells.keys.first;
      for (final emptyCoord in emptyCoords) {
        if (state.board.canPlace(piece, emptyCoord - referenceOffset)) {
          return GameStatus.playing;
        }
      }
    }
    return GameStatus.lost;
  }

  List<Line> _completedLines(HexBoard<HexColor> board) => [
    for (final line in board.lines())
      if (_isLineCompleted(board, line)) line,
  ];

  bool _hasCompletedLine(HexBoard<HexColor> board) =>
      board.lines().any((line) => _isLineCompleted(board, line));

  bool _isLineCompleted(HexBoard<HexColor> board, Line line) =>
      line.coords.isNotEmpty &&
      line.coords.every((coord) => !board.isEmpty(coord));
}
