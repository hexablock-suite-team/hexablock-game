import '../internal/value_equality.dart';
import 'board_topology.dart';
import 'coord.dart';
import 'prototype.dart';

/// Immutable composite of cell values at relative [Coord] offsets.
final class Piece<TCell> implements IPrototype<Piece<TCell>> {
  final Map<Coord, TCell> cells;

  Piece(Map<Coord, TCell> cells) : cells = Map<Coord, TCell>.unmodifiable(cells) {
    if (this.cells.isEmpty) {
      throw ArgumentError.value(cells, 'cells', 'A Piece must contain at least one cell.');
    }
  }

  int get cellCount => cells.length;

  Piece<TCell> rotate(int steps, IBoardTopology topology) {
    final rotated = <Coord, TCell>{
      for (final entry in cells.entries)
        topology.rotate(entry.key, steps): entry.value,
    };
    return Piece<TCell>(rotated);
  }

  Iterable<(Coord, TCell)> translate(Coord origin) => [
    for (final entry in cells.entries) (origin + entry.key, entry.value),
  ];

  @override
  Piece<TCell> copy() => Piece<TCell>(cells);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Piece<TCell> && mapContentEquals(cells, other.cells);

  @override
  int get hashCode => mapContentHash(cells);

  @override
  String toString() => 'Piece($cells)';
}
