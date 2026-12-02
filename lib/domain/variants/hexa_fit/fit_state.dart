import '../../engine/core/game_state.dart';
import '../../internal/value_equality.dart';
import '../../topology/coord.dart';
import '../../topology/hex_board.dart';
import '../../topology/piece.dart';
import 'piece_id.dart';

/// A **Piece** currently on the board, anchored at [origin] in its current
/// orientation.
final class PlacedPiece {
  final Piece<PieceId> piece;
  final Coord origin;

  const PlacedPiece({required this.piece, required this.origin});

  Iterable<Coord> get coords => [
    for (final (coord, _) in piece.translate(origin)) coord,
  ];

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlacedPiece && other.piece == piece && other.origin == origin;

  @override
  int get hashCode => Object.hash(piece, origin);

  @override
  String toString() => 'PlacedPiece($piece at $origin)';
}

/// Immutable Hexa Fit play state: the [board] over the level **Shape**, the
/// **Piece Pool** ([pool], unplaced pieces in their current orientation) and
/// the [placed] pieces.
final class FitState implements IGameState<PieceId> {
  @override
  final HexBoard<PieceId> board;

  final Map<PieceId, Piece<PieceId>> pool;

  final Map<PieceId, PlacedPiece> placed;

  FitState({
    required this.board,
    required Map<PieceId, Piece<PieceId>> pool,
    Map<PieceId, PlacedPiece> placed = const {},
  }) : pool = Map<PieceId, Piece<PieceId>>.unmodifiable(pool),
       placed = Map<PieceId, PlacedPiece>.unmodifiable(placed);

  /// Whether [id] belongs to this level (in the pool or on the board).
  bool contains(PieceId id) => pool.containsKey(id) || placed.containsKey(id);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FitState &&
          other.board == board &&
          mapContentEquals(pool, other.pool) &&
          mapContentEquals(placed, other.placed);

  @override
  int get hashCode =>
      Object.hash(board, mapContentHash(pool), mapContentHash(placed));

  @override
  String toString() =>
      'FitState(occupied: ${board.occupiedCount}, pool: ${pool.keys}, placed: ${placed.keys})';
}
