import '../../engine/core/move.dart';
import '../../topology/coord.dart';

/// A Hexa Lines **Move** acting on a single **Tray** slot identified by
/// [slotIndex].
sealed class LinesMove implements IMove {
  int get slotIndex;
}

/// Places the piece offered at [slotIndex] in the tray with its anchor at
/// [origin].
final class PlacePiece implements LinesMove {
  @override
  final int slotIndex;
  final Coord origin;

  const PlacePiece({required this.slotIndex, required this.origin});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlacePiece &&
          other.slotIndex == slotIndex &&
          other.origin == origin;

  @override
  int get hashCode => Object.hash(PlacePiece, slotIndex, origin);

  @override
  String toString() => 'PlacePiece(slotIndex: $slotIndex, origin: $origin)';
}

/// Rotates the tray piece at [slotIndex] by [steps] × 60° around its `(0,0)`
/// anchor (positive = clockwise, negative = counter-clockwise, normalised
/// mod 6).
final class RotatePiece implements LinesMove {
  @override
  final int slotIndex;
  final int steps;

  const RotatePiece({required this.slotIndex, required this.steps});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RotatePiece &&
          other.slotIndex == slotIndex &&
          other.steps == steps;

  @override
  int get hashCode => Object.hash(RotatePiece, slotIndex, steps);

  @override
  String toString() => 'RotatePiece(slotIndex: $slotIndex, steps: $steps)';
}
