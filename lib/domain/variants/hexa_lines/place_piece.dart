import '../../engine/core/move.dart';
import '../../topology/coord.dart';

/// Places the piece offered at [slotIndex] in the tray with its anchor at
/// [origin].
final class PlacePiece implements IMove {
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
  int get hashCode => Object.hash(slotIndex, origin);

  @override
  String toString() => 'PlacePiece(slotIndex: $slotIndex, origin: $origin)';
}
