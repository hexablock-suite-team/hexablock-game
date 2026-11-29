import '../../engine/core/move.dart';
import '../../topology/hex_direction.dart';

/// Slides every tile on the Hexa Merge board simultaneously along [direction].
final class Slide implements IMove {
  final HexDirection direction;

  const Slide(this.direction);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Slide && other.direction == direction;

  @override
  int get hashCode => direction.hashCode;

  @override
  String toString() => 'Slide(${direction.name})';
}
