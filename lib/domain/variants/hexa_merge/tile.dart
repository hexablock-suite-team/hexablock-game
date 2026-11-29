import '../../engine/core/mergeable.dart';

/// Immutable numeric Hexa Merge cell whose [value] is always a power of two
/// greater than or equal to `2`.
final class Tile implements IMergeable<Tile>, Comparable<Tile> {
  final int value;

  Tile(this.value) {
    if (value < 2 || (value & (value - 1)) != 0) {
      throw ArgumentError.value(
        value,
        'value',
        'Tile value must be a power of two greater than or equal to 2.',
      );
    }
  }

  @override
  bool canMerge(Tile other) => value == other.value;

  @override
  Tile merge(Tile other) {
    if (!canMerge(other)) {
      throw ArgumentError(
        'Cannot merge tiles with different values ($value and ${other.value}).',
      );
    }
    return Tile(value * 2);
  }

  @override
  int compareTo(Tile other) => value.compareTo(other.value);

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is Tile && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'Tile($value)';
}
