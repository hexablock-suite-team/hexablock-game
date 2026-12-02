import '../../engine/core/move.dart';
import '../../topology/coord.dart';
import 'piece_id.dart';

/// A Hexa Fit **Move** acting on a single piece identified by [pieceId].
sealed class FitMove implements IMove {
  PieceId get pieceId;
}

/// Places the pool piece [pieceId] with its `(0,0)` offset anchored at [origin].
final class FitPlacePiece implements FitMove {
  @override
  final PieceId pieceId;
  final Coord origin;

  const FitPlacePiece({required this.pieceId, required this.origin});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FitPlacePiece &&
          other.pieceId == pieceId &&
          other.origin == origin;

  @override
  int get hashCode => Object.hash(FitPlacePiece, pieceId, origin);

  @override
  String toString() => 'FitPlacePiece($pieceId, origin: $origin)';
}

/// Returns the placed piece [pieceId] to the **Piece Pool**, keeping its
/// orientation.
final class FitRemovePiece implements FitMove {
  @override
  final PieceId pieceId;

  const FitRemovePiece({required this.pieceId});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FitRemovePiece && other.pieceId == pieceId;

  @override
  int get hashCode => Object.hash(FitRemovePiece, pieceId);

  @override
  String toString() => 'FitRemovePiece($pieceId)';
}

/// Rotates the pool piece [pieceId] by [steps] × 60° around its `(0,0)` offset
/// (positive = clockwise, negative = counter-clockwise, normalised mod 6).
final class FitRotatePiece implements FitMove {
  @override
  final PieceId pieceId;
  final int steps;

  const FitRotatePiece({required this.pieceId, required this.steps});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FitRotatePiece &&
          other.pieceId == pieceId &&
          other.steps == steps;

  @override
  int get hashCode => Object.hash(FitRotatePiece, pieceId, steps);

  @override
  String toString() => 'FitRotatePiece($pieceId, steps: $steps)';
}
