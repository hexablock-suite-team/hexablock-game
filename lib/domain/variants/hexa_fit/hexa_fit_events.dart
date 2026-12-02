import '../../engine/core/domain_event.dart';
import '../../topology/coord.dart';
import 'piece_id.dart';

bool _sameCoords(List<Coord> a, List<Coord> b) {
  if (a.length != b.length) return false;
  final setB = b.toSet();
  return a.every(setB.contains);
}

/// Emitted when piece [pieceId] is placed on the board covering [coords].
final class FitPiecePlaced implements IDomainEvent {
  final PieceId pieceId;
  final List<Coord> coords;

  FitPiecePlaced({required this.pieceId, required Iterable<Coord> coords})
    : coords = List<Coord>.unmodifiable(coords);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FitPiecePlaced &&
          other.pieceId == pieceId &&
          _sameCoords(coords, other.coords);

  @override
  int get hashCode => Object.hash(pieceId, Object.hashAllUnordered(coords));

  @override
  String toString() => 'FitPiecePlaced($pieceId, coords: $coords)';
}

/// Emitted when piece [pieceId] is removed from the board, freeing [coords].
final class FitPieceRemoved implements IDomainEvent {
  final PieceId pieceId;
  final List<Coord> coords;

  FitPieceRemoved({required this.pieceId, required Iterable<Coord> coords})
    : coords = List<Coord>.unmodifiable(coords);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FitPieceRemoved &&
          other.pieceId == pieceId &&
          _sameCoords(coords, other.coords);

  @override
  int get hashCode => Object.hash(pieceId, Object.hashAllUnordered(coords));

  @override
  String toString() => 'FitPieceRemoved($pieceId, coords: $coords)';
}

/// Emitted when pool piece [pieceId] is rotated by [steps] × 60°, expressed as
/// the shortest signed turn (`-2..3`; positive = clockwise, negative =
/// counter-clockwise) so animations rotate the short way.
final class FitPieceRotated implements IDomainEvent {
  final PieceId pieceId;
  final int steps;

  const FitPieceRotated({required this.pieceId, required this.steps});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FitPieceRotated &&
          other.pieceId == pieceId &&
          other.steps == steps;

  @override
  int get hashCode => Object.hash(pieceId, steps);

  @override
  String toString() => 'FitPieceRotated($pieceId, steps: $steps)';
}
