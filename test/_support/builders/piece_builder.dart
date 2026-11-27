import 'package:hexa/domain/topology/coord.dart';
import 'package:hexa/domain/topology/piece.dart';

/// Fluent builder for creating immutable [Piece] instances in tests.
class PieceBuilder<TCell> {
  final Map<Coord, TCell> _cells = {};

  PieceBuilder<TCell> cell(int q, int r, TCell value) {
    _cells[Coord(q, r)] = value;
    return this;
  }

  Piece<TCell> build() => Piece<TCell>(_cells);
}
