import 'coord.dart';

/// Finite set of playable [Coord] positions defining a board's boundaries.
abstract interface class IBoardShape {
  bool contains(Coord coord);

  Iterable<Coord> cells();
}
