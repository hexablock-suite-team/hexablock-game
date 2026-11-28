import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_lines/hexa_lines.dart';

import 'variant_presenter.dart';

/// Immutable presentation snapshot of the Hexa Lines board, fixed-slot [tray],
/// and active [streak] (`ADR-0008`).
///
/// Delegates placement preview checks to the domain [Board.canPlace] contract
/// so Flutter widgets never duplicate game rules.
final class HexaLinesBoardView {
  final int boardRadius;
  final List<Coord> boardCoords;
  final Map<Coord, HexColor> occupiedCells;
  final List<Piece<HexColor>?> tray;
  final int streak;
  final Board<HexColor> _board;

  HexaLinesBoardView({
    required this.boardRadius,
    required Map<Coord, HexColor> occupiedCells,
    required Iterable<Piece<HexColor>?> tray,
    required this.streak,
    Board<HexColor>? board,
  }) : occupiedCells = Map<Coord, HexColor>.unmodifiable(occupiedCells),
       tray = List<Piece<HexColor>?>.unmodifiable(tray),
       _board =
           board ??
           HexBoard<HexColor>.hexagon(radius: boardRadius, cells: occupiedCells),
       boardCoords = List<Coord>.unmodifiable(
         (board ??
                 HexBoard<HexColor>.hexagon(
                   radius: boardRadius,
                   cells: occupiedCells,
                 ))
             .shape
             .cells(),
       );

  /// Returns `true` if the [Piece] in [slotIndex] can legally be placed at
  /// [origin] on the current board according to domain [Board.canPlace] rules.
  bool canPlace(int slotIndex, Coord origin) {
    if (slotIndex < 0 || slotIndex >= tray.length) {
      return false;
    }
    final piece = tray[slotIndex];
    if (piece == null) {
      return false;
    }
    return _board.canPlace(piece, origin);
  }

  /// Returns the translated board [Coord]s for the piece in [slotIndex] anchored
  /// at [origin], or an empty list if [slotIndex] is invalid or empty.
  List<Coord> previewCoords(int slotIndex, Coord origin) {
    if (slotIndex < 0 || slotIndex >= tray.length) {
      return const <Coord>[];
    }
    final piece = tray[slotIndex];
    if (piece == null) {
      return const <Coord>[];
    }
    return <Coord>[
      for (final (coord, _) in piece.translate(origin)) coord,
    ];
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! HexaLinesBoardView) return false;
    if (other.boardRadius != boardRadius || other.streak != streak) {
      return false;
    }
    if (other.occupiedCells.length != occupiedCells.length) {
      return false;
    }
    for (final entry in occupiedCells.entries) {
      if (other.occupiedCells[entry.key] != entry.value) {
        return false;
      }
    }
    if (other.tray.length != tray.length) {
      return false;
    }
    for (var i = 0; i < tray.length; i++) {
      if (other.tray[i] != tray[i]) {
        return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    boardRadius,
    streak,
    Object.hashAllUnordered(
      occupiedCells.entries.map((e) => Object.hash(e.key, e.value)),
    ),
    Object.hashAll(tray),
  );

  @override
  String toString() =>
      'HexaLinesBoardView(boardRadius: $boardRadius, '
      'occupied: ${occupiedCells.length}, tray: ${tray.length}, streak: $streak)';
}

/// Pure-Dart [IVariantPresenter] projecting [LinesState] into an immutable
/// [HexaLinesBoardView] (`ADR-0008`).
final class HexaLinesPresenter
    extends IVariantPresenter<LinesState, HexaLinesBoardView> {
  const HexaLinesPresenter();

  @override
  HexaLinesBoardView present(LinesState state) {
    final shape = state.board.shape;
    final radius = shape is HexagonShape
        ? shape.radius
        : HexaLinesFactory.defaultBoardRadius;
    return HexaLinesBoardView(
      boardRadius: radius,
      occupiedCells: state.board.cells,
      tray: state.tray,
      streak: state.streak,
      board: state.board,
    );
  }

  @override
  bool hasResolutionFeedback(List<IDomainEvent> events) =>
      events.any((event) => event is LineCleared);

  /// Pure-Dart placement preview validation delegating directly to domain
  /// [Board.canPlace] so Flutter widgets never duplicate game rules.
  bool canPlace(LinesState state, int slotIndex, Coord origin) {
    if (slotIndex < 0 || slotIndex >= state.tray.length) {
      return false;
    }
    final piece = state.tray[slotIndex];
    if (piece == null) {
      return false;
    }
    return state.board.canPlace(piece, origin);
  }
}
