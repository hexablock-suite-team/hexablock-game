import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_fit/hexa_fit.dart';

import 'variant_presenter.dart';

bool _sameList<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// A **Piece Pool** piece in its current orientation; [offsets] are relative
/// to the piece's `(0,0)` anchor.
final class FitPoolPieceView {
  final int pieceId;
  final List<Coord> offsets;
  final int colorIndex;

  FitPoolPieceView({
    required this.pieceId,
    required Iterable<Coord> offsets,
    required this.colorIndex,
  }) : offsets = List<Coord>.unmodifiable(offsets);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FitPoolPieceView &&
          other.pieceId == pieceId &&
          other.colorIndex == colorIndex &&
          _sameList(other.offsets, offsets);

  @override
  int get hashCode => Object.hash(pieceId, colorIndex, Object.hashAll(offsets));
}

/// A **Piece** placed on the board covering absolute [coords].
final class FitPlacedPieceView {
  final int pieceId;
  final List<Coord> coords;
  final int colorIndex;

  FitPlacedPieceView({
    required this.pieceId,
    required Iterable<Coord> coords,
    required this.colorIndex,
  }) : coords = List<Coord>.unmodifiable(coords);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FitPlacedPieceView &&
          other.pieceId == pieceId &&
          other.colorIndex == colorIndex &&
          _sameList(other.coords, coords);

  @override
  int get hashCode => Object.hash(pieceId, colorIndex, Object.hashAll(coords));
}

/// Drag preview of a pool piece anchored at an origin: the absolute [coords]
/// it would cover and whether the placement would be accepted.
final class FitPlacementPreview {
  final List<Coord> coords;
  final bool isValid;

  FitPlacementPreview({required Iterable<Coord> coords, required this.isValid})
    : coords = List<Coord>.unmodifiable(coords);

  const FitPlacementPreview.empty() : coords = const <Coord>[], isValid = false;

  bool get isEmpty => coords.isEmpty;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FitPlacementPreview &&
          other.isValid == isValid &&
          _sameList(other.coords, coords);

  @override
  int get hashCode => Object.hash(isValid, Object.hashAll(coords));
}

/// Immutable presentation snapshot of a Hexa Fit **Level** in play: the
/// **Shape**, the placed pieces and the **Piece Pool**, both in stable
/// `PieceId` order (`ADR-0008`).
final class FitBoardView {
  /// Number of entries in the fixed per-piece color palette; a piece's
  /// `colorIndex` is its `PieceId` modulo this size.
  static const int paletteSize = 10;

  /// Smallest hexagon radius around `(0,0)` enclosing every **Shape** cell,
  /// so the UI can lay the Shape out on a regular hex canvas.
  final int boardRadius;
  final List<Coord> shapeCoords;
  final List<FitPlacedPieceView> placedPieces;
  final List<FitPoolPieceView> poolPieces;

  FitBoardView({
    required this.boardRadius,
    required Iterable<Coord> shapeCoords,
    required Iterable<FitPlacedPieceView> placedPieces,
    required Iterable<FitPoolPieceView> poolPieces,
  }) : shapeCoords = List<Coord>.unmodifiable(shapeCoords),
       placedPieces = List<FitPlacedPieceView>.unmodifiable(placedPieces),
       poolPieces = List<FitPoolPieceView>.unmodifiable(poolPieces);

  static int colorIndexOf(int pieceId) => pieceId % paletteSize;

  /// Previews placing pool piece [pieceId] with its `(0,0)` anchor at
  /// [origin]: valid when every cell lies on an empty **Shape** cell. Empty
  /// when [pieceId] is not in the **Piece Pool**.
  FitPlacementPreview previewPlacement(int pieceId, Coord origin) {
    FitPoolPieceView? piece;
    for (final candidate in poolPieces) {
      if (candidate.pieceId == pieceId) piece = candidate;
    }
    if (piece == null) return const FitPlacementPreview.empty();
    final coords = [for (final offset in piece.offsets) offset + origin];
    final shape = shapeCoords.toSet();
    final isValid = coords.every(
      (coord) => shape.contains(coord) && pieceAt(coord) == null,
    );
    return FitPlacementPreview(coords: coords, isValid: isValid);
  }

  /// Id of the placed piece covering [coord], or `null` when it is empty.
  int? pieceAt(Coord coord) {
    for (final piece in placedPieces) {
      if (piece.coords.contains(coord)) return piece.pieceId;
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FitBoardView &&
          other.boardRadius == boardRadius &&
          _sameList(other.shapeCoords, shapeCoords) &&
          _sameList(other.placedPieces, placedPieces) &&
          _sameList(other.poolPieces, poolPieces);

  @override
  int get hashCode => Object.hash(
    boardRadius,
    Object.hashAll(shapeCoords),
    Object.hashAll(placedPieces),
    Object.hashAll(poolPieces),
  );

  @override
  String toString() =>
      'FitBoardView(shape: ${shapeCoords.length}, '
      'placed: ${placedPieces.map((p) => p.pieceId)}, '
      'pool: ${poolPieces.map((p) => p.pieceId)})';
}

/// Pure-Dart [IVariantPresenter] projecting [FitState] into an immutable
/// [FitBoardView] (`ADR-0008`).
final class HexaFitPresenter extends IVariantPresenter<FitState, FitBoardView> {
  const HexaFitPresenter();

  @override
  FitBoardView present(
    FitState state, {
    List<IDomainEvent> lastEvents = const <IDomainEvent>[],
  }) {
    final shapeCoords = state.board.shape.cells().toList(growable: false);
    const center = Coord(0, 0);
    var radius = 0;
    for (final coord in shapeCoords) {
      final distance = coord.distanceTo(center);
      if (distance > radius) radius = distance;
    }

    final poolIds = state.pool.keys.toList()..sort();
    final placedIds = state.placed.keys.toList()..sort();

    return FitBoardView(
      boardRadius: radius,
      shapeCoords: shapeCoords,
      placedPieces: [
        for (final id in placedIds)
          FitPlacedPieceView(
            pieceId: id.value,
            coords: state.placed[id]!.coords,
            colorIndex: FitBoardView.colorIndexOf(id.value),
          ),
      ],
      poolPieces: [
        for (final id in poolIds)
          FitPoolPieceView(
            pieceId: id.value,
            offsets: state.pool[id]!.cells.keys,
            colorIndex: FitBoardView.colorIndexOf(id.value),
          ),
      ],
    );
  }
}
