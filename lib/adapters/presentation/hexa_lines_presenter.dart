import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_lines/hexa_lines.dart';

import 'variant_presenter.dart';

/// Pure-Dart placement preview snapshot computed exclusively from domain
/// [Board.canPlace] and [Piece.translate] rules (`ADR-0003`).
final class HexaLinesPlacementPreview {
  final Map<Coord, HexColor> cells;
  final bool isValid;

  HexaLinesPlacementPreview({
    required Map<Coord, HexColor> cells,
    required this.isValid,
  }) : cells = Map<Coord, HexColor>.unmodifiable(cells);

  const HexaLinesPlacementPreview.empty()
    : cells = const <Coord, HexColor>{},
      isValid = false;

  List<Coord> get coords => List<Coord>.unmodifiable(cells.keys);

  bool get isEmpty => cells.isEmpty;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! HexaLinesPlacementPreview) return false;
    if (other.isValid != isValid || other.cells.length != cells.length) {
      return false;
    }
    for (final entry in cells.entries) {
      if (other.cells[entry.key] != entry.value) {
        return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    isValid,
    Object.hashAllUnordered(
      cells.entries.map((entry) => Object.hash(entry.key, entry.value)),
    ),
  );

  @override
  String toString() =>
      'HexaLinesPlacementPreview(cells: ${cells.length}, isValid: $isValid)';
}

/// Immutable presentation snapshot of the Hexa Lines board, fixed-slot [tray],
/// active [streak], and [lastClearedCoords] from the latest turn (`ADR-0008`).
///
/// Delegates placement preview checks to the domain [Board.canPlace] contract
/// so Flutter widgets never duplicate game rules.
final class HexaLinesBoardView {
  final int boardRadius;
  final List<Coord> boardCoords;
  final Map<Coord, HexColor> occupiedCells;
  final List<Piece<HexColor>?> tray;
  final int streak;
  final Set<Coord> lastClearedCoords;
  final Board<HexColor> _board;

  HexaLinesBoardView._({
    required this.boardRadius,
    required this.occupiedCells,
    required this.tray,
    required this.streak,
    required this.lastClearedCoords,
    required Board<HexColor> board,
  }) : _board = board,
       boardCoords = List<Coord>.unmodifiable(board.shape.cells());

  factory HexaLinesBoardView({
    required int boardRadius,
    required Map<Coord, HexColor> occupiedCells,
    required Iterable<Piece<HexColor>?> tray,
    required int streak,
    Iterable<Coord> lastClearedCoords = const <Coord>{},
    Board<HexColor>? board,
  }) {
    final effectiveBoard =
        board ??
        HexBoard<HexColor>.hexagon(radius: boardRadius, cells: occupiedCells);
    return HexaLinesBoardView._(
      boardRadius: boardRadius,
      occupiedCells: Map<Coord, HexColor>.unmodifiable(occupiedCells),
      tray: List<Piece<HexColor>?>.unmodifiable(tray),
      streak: streak,
      lastClearedCoords: Set<Coord>.unmodifiable(lastClearedCoords),
      board: effectiveBoard,
    );
  }

  /// Returns `true` if the [Piece] in [slotIndex] can legally be placed at
  /// [origin] on the current board according to domain [Board.canPlace] rules.
  bool canPlace(int slotIndex, Coord origin) =>
      previewPlacement(slotIndex, origin).isValid;

  /// Returns the translated board [Coord]s for the piece in [slotIndex] anchored
  /// at [origin], or an empty list if [slotIndex] is invalid or empty.
  List<Coord> previewCoords(int slotIndex, Coord origin) =>
      previewPlacement(slotIndex, origin).coords;

  /// Computes the pure-Dart [HexaLinesPlacementPreview] for placing the piece
  /// in [slotIndex] anchored at [origin].
  HexaLinesPlacementPreview previewPlacement(int slotIndex, Coord origin) {
    if (slotIndex < 0 || slotIndex >= tray.length) {
      return const HexaLinesPlacementPreview.empty();
    }
    final piece = tray[slotIndex];
    if (piece == null) {
      return const HexaLinesPlacementPreview.empty();
    }
    return HexaLinesPlacementPreview(
      cells: <Coord, HexColor>{
        for (final (coord, color) in piece.translate(origin)) coord: color,
      },
      isValid: _board.canPlace(piece, origin),
    );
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
    if (other.lastClearedCoords.length != lastClearedCoords.length) {
      return false;
    }
    if (!lastClearedCoords.every(other.lastClearedCoords.contains)) {
      return false;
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
    Object.hashAllUnordered(lastClearedCoords),
  );

  @override
  String toString() =>
      'HexaLinesBoardView(boardRadius: $boardRadius, '
      'occupied: ${occupiedCells.length}, tray: ${tray.length}, '
      'streak: $streak, lastCleared: ${lastClearedCoords.length})';
}

/// Pure-Dart [IVariantPresenter] projecting [LinesState] into an immutable
/// [HexaLinesBoardView] (`ADR-0008`).
final class HexaLinesPresenter
    extends IVariantPresenter<LinesState, HexaLinesBoardView> {
  const HexaLinesPresenter();

  @override
  HexaLinesBoardView present(
    LinesState state, {
    List<IDomainEvent> lastEvents = const <IDomainEvent>[],
  }) {
    final shape = state.board.shape;
    final radius = shape is HexagonShape
        ? shape.radius
        : HexaLinesFactory.defaultBoardRadius;
    final clearedCoords = <Coord>{
      for (final event in lastEvents)
        if (event is LineCleared) ...event.line.coords,
    };
    return HexaLinesBoardView(
      boardRadius: radius,
      occupiedCells: state.board.cells,
      tray: state.tray,
      streak: state.streak,
      lastClearedCoords: clearedCoords,
      board: state.board,
    );
  }

  @override
  bool hasResolutionFeedback(List<IDomainEvent> events) =>
      events.any((event) => event is LineCleared);

  /// Pure-Dart placement preview validation delegating directly to
  /// [HexaLinesBoardView.canPlace] so rules live in one place.
  bool canPlace(LinesState state, int slotIndex, Coord origin) =>
      present(state).canPlace(slotIndex, origin);

  /// Returns the translated [Coord]s for the piece in [slotIndex] anchored at
  /// [origin], or an empty list when the slot is empty or out of bounds.
  List<Coord> previewCoords(LinesState state, int slotIndex, Coord origin) =>
      present(state).previewCoords(slotIndex, origin);

  /// Computes the pure-Dart [HexaLinesPlacementPreview] for placing the piece
  /// in [slotIndex] anchored at [origin] on [state.board].
  HexaLinesPlacementPreview previewPlacement(
    LinesState state,
    int slotIndex,
    Coord origin,
  ) => present(state).previewPlacement(slotIndex, origin);
}
