import 'coord.dart';

/// Six clockwise directions for a pointy-top hexagonal grid with screen-down `+r`
/// (ADR-0005).
enum HexDirection {
  e(Coord(1, 0)),
  se(Coord(0, 1)),
  sw(Coord(-1, 1)),
  w(Coord(-1, 0)),
  nw(Coord(0, -1)),
  ne(Coord(1, -1));

  final Coord delta;

  const HexDirection(this.delta);
}
