import 'board_shape.dart';
import 'coord.dart';
import 'line.dart';

/// Geometric contract of a grid (directions, neighbors, rotations, and lines)
/// decoupled from board boundaries and contents.
abstract interface class IBoardTopology {
  int get directionCount;

  int get rotationSteps;

  Coord neighbor(Coord coord, int dir);

  Iterable<Coord> neighbors(Coord coord);

  Coord rotate(Coord coord, int steps);

  Iterable<Line> lines(IBoardShape shape);
}
