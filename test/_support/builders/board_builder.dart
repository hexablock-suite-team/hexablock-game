import 'package:hexa/domain/topology/board.dart';
import 'package:hexa/domain/topology/board_shape.dart';
import 'package:hexa/domain/topology/coord.dart';
import 'package:hexa/domain/topology/custom_shape.dart';
import 'package:hexa/domain/topology/hex_board.dart';
import 'package:hexa/domain/topology/hexagon_shape.dart';

/// Fluent builder for creating immutable [HexBoard] instances in tests.
class BoardBuilder<TCell> {
  final IBoardShape _shape;
  final Map<Coord, TCell> _cells = {};

  BoardBuilder._(this._shape);

  static BoardBuilder<TCell> hex<TCell>({required int radius}) =>
      BoardBuilder._(HexagonShape(radius));

  static BoardBuilder<TCell> custom<TCell>(Iterable<Coord> coords) =>
      BoardBuilder._(CustomShape(coords.toSet()));

  BoardBuilder<TCell> withCell(Coord coord, TCell value) {
    _cells[coord] = value;
    return this;
  }

  BoardBuilder<TCell> withCells(Map<Coord, TCell> entries) {
    _cells.addAll(entries);
    return this;
  }

  BoardBuilder<TCell> filledWith(TCell Function(Coord coord) factory) {
    for (final coord in _shape.cells()) {
      _cells[coord] = factory(coord);
    }
    return this;
  }

  HexBoard<TCell> buildHex() => HexBoard<TCell>(shape: _shape, cells: _cells);

  Board<TCell> build() => buildHex();
}
