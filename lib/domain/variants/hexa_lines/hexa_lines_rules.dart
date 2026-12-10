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
import 'lines_move.dart';
import 'lines_state.dart';

/// Rule strategy implementing Hexa Lines placement, 60-degree tray piece
/// rotation, simultaneous multi-axis line clearing, tray replenishment, and
/// rotation-aware defeat evaluation.
final class HexaLinesRules
    implements IGameRules<HexColor, LinesMove, LinesState> {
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
  ValidationResult validate(LinesState state, LinesMove move) {
    if (move.slotIndex < 0 || move.slotIndex >= state.tray.length) {
      return const ValidationResult.rejected(Rejection.invalidMove);
    }
    final piece = state.tray[move.slotIndex];
    if (piece == null) {
      return const ValidationResult.rejected(Rejection.invalidMove);
    }
    return switch (move) {
      PlacePiece() =>
        state.board.canPlace(piece, move.origin)
            ? const ValidationResult.valid()
            : const ValidationResult.rejected(Rejection.invalidMove),
      RotatePiece() =>
        _normalisedSteps(state, move) == 0
            ? const ValidationResult.rejected(Rejection.invalidMove)
            : const ValidationResult.valid(),
    };
  }

  @override
  Transition<LinesState> apply(LinesState state, LinesMove move) =>
      switch (move) {
        PlacePiece() => _place(state, move),
        RotatePiece() => _rotate(state, move),
      };

  Transition<LinesState> _place(LinesState state, PlacePiece move) {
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

  Transition<LinesState> _rotate(LinesState state, RotatePiece move) {
    final steps = _normalisedSteps(state, move);
    final rotated = state.tray[move.slotIndex]!.rotate(
      steps,
      state.board.topology,
    );
    final nextTray = List<Piece<HexColor>?>.of(state.tray)
      ..[move.slotIndex] = rotated;

    return Transition<LinesState>(
      state: LinesState(
        board: state.board,
        tray: nextTray,
        streak: state.streak,
      ),
      events: [
        PieceRotated(
          slotIndex: move.slotIndex,
          steps: _shortestSignedSteps(state, steps),
        ),
      ],
    );
  }

  /// Maps normalised [steps] (`1..n-1`) to the equivalent signed turn of
  /// smallest magnitude, e.g. `5 → -1`, `4 → -2`; a half turn stays positive.
  static int _shortestSignedSteps(LinesState state, int steps) {
    final full = state.board.topology.rotationSteps;
    return steps * 2 > full ? steps - full : steps;
  }

  static int _normalisedSteps(LinesState state, RotatePiece move) =>
      move.steps % state.board.topology.rotationSteps;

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
      if (_canPlaceAnyRotation(state.board, piece, emptyCoords)) {
        return GameStatus.playing;
      }
    }
    return GameStatus.lost;
  }

  bool _canPlaceAnyRotation(
    HexBoard<HexColor> board,
    Piece<HexColor> piece,
    List<Coord> emptyCoords,
  ) {
    final rotationSteps = board.topology.rotationSteps;
    for (var steps = 0; steps < rotationSteps; steps++) {
      final candidate = steps == 0
          ? piece
          : piece.rotate(steps, board.topology);
      final referenceOffset = candidate.cells.keys.first;
      for (final emptyCoord in emptyCoords) {
        if (board.canPlace(candidate, emptyCoord - referenceOffset)) {
          return true;
        }
      }
    }
    return false;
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
