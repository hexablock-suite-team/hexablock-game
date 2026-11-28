import '../internal/value_equality.dart';
import 'board_shape.dart';
import 'board_topology.dart';
import 'coord.dart';
import 'line.dart';
import 'piece.dart';
import 'prototype.dart';

/// Immutable grid pairing a [topology], a [shape], and occupied cell values.
class Board<TCell> implements IPrototype<Board<TCell>> {
  final IBoardTopology topology;
  final IBoardShape shape;
  final Map<Coord, TCell> cells;

  Board({
    required this.topology,
    required this.shape,
    Map<Coord, TCell> cells = const {},
  }) : cells = Map<Coord, TCell>.unmodifiable(cells) {
    for (final coord in this.cells.keys) {
      _requireInBounds(coord, name: 'cells');
    }
  }

  int get occupiedCount => cells.length;

  bool get isFull => cells.length == shape.cells().length;

  TCell? get(Coord coord) => cells[coord];

  bool isEmpty(Coord coord) => shape.contains(coord) && !cells.containsKey(coord);

  Board<TCell> withCell(Coord coord, TCell value) {
    _requireInBounds(coord);
    final updated = Map<Coord, TCell>.of(cells)..[coord] = value;
    return Board<TCell>(topology: topology, shape: shape, cells: updated);
  }

  Board<TCell> without(Coord coord) {
    _requireInBounds(coord);
    final updated = Map<Coord, TCell>.of(cells)..remove(coord);
    return Board<TCell>(topology: topology, shape: shape, cells: updated);
  }

  bool canPlace(Piece<TCell> piece, Coord origin) {
    for (final (coord, _) in piece.translate(origin)) {
      if (!isEmpty(coord)) {
        return false;
      }
    }
    return true;
  }

  Board<TCell> place(Piece<TCell> piece, Coord origin) {
    if (!canPlace(piece, origin)) {
      throw StateError(
        'Cannot place piece at $origin: out of bounds or overlapping an occupied cell.',
      );
    }
    final updated = Map<Coord, TCell>.of(cells);
    for (final (coord, value) in piece.translate(origin)) {
      updated[coord] = value;
    }
    return Board<TCell>(topology: topology, shape: shape, cells: updated);
  }

  Iterable<Coord> neighbors(Coord coord) =>
      topology.neighbors(coord).where(shape.contains);

  Iterable<Line> lines() => topology.lines(shape);

  @override
  Board<TCell> copy() =>
      Board<TCell>(topology: topology, shape: shape, cells: cells);

  void _requireInBounds(Coord coord, {String name = 'coord'}) {
    if (!shape.contains(coord)) {
      throw ArgumentError.value(
        coord,
        name,
        'Coordinate $coord is outside the board shape.',
      );
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Board<TCell> &&
          other.topology == topology &&
          other.shape == shape &&
          mapContentEquals(cells, other.cells);

  @override
  int get hashCode => Object.hash(topology, shape, mapContentHash(cells));
}
