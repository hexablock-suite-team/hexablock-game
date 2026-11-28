import 'board.dart';
import 'coord.dart';
import 'hex_topology.dart';
import 'hexagon_shape.dart';
import 'piece.dart';

/// Hexagonal [Board] specialization fixing [HexTopology] and preserving
/// covariant [HexBoard] return types.
final class HexBoard<TCell> extends Board<TCell> {
  HexBoard({required super.shape, super.cells})
    : super(topology: const HexTopology());

  HexBoard.hexagon({required int radius, Map<Coord, TCell> cells = const {}})
    : this(shape: HexagonShape(radius), cells: cells);

  @override
  HexBoard<TCell> withCell(Coord coord, TCell value) {
    final next = super.withCell(coord, value);
    return HexBoard<TCell>(shape: shape, cells: next.cells);
  }

  @override
  HexBoard<TCell> without(Coord coord) {
    final next = super.without(coord);
    return HexBoard<TCell>(shape: shape, cells: next.cells);
  }

  @override
  HexBoard<TCell> place(Piece<TCell> piece, Coord origin) {
    final next = super.place(piece, origin);
    return HexBoard<TCell>(shape: shape, cells: next.cells);
  }

  @override
  HexBoard<TCell> copy() => HexBoard<TCell>(shape: shape, cells: cells);
}
