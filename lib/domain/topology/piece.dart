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
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! Piece<TCell> || other.cells.length != cells.length) {
      return false;
    }
    for (final entry in cells.entries) {
      if (!other.cells.containsKey(entry.key) ||
          other.cells[entry.key] != entry.value) {
        return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAllUnordered(
    cells.entries.map((entry) => Object.hash(entry.key, entry.value)),
  );

  @override
  String toString() => 'Piece($cells)';
}
