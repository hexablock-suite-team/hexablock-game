import '../../topology/coord.dart';
import '../../topology/hex_topology.dart';
import '../../topology/piece.dart';
import 'hex_color.dart';

const _hexTopology = HexTopology();

Piece<HexColor> _piece(HexColor color, Iterable<Coord> coords) => Piece<HexColor>({
  for (final coord in coords) coord: color,
});

Iterable<Piece<HexColor>> _rotations(
  Piece<HexColor> base,
  Iterable<int> steps,
) => [for (final step in steps) base.rotate(step, _hexTopology)];

/// Curated 29-piece catalog of 1-to-5-cell `Coord(0, 0)`-anchored polyhex
/// shapes with pre-expanded 60-degree orientations (ADR-0005) and fixed
/// semantic [HexColor] per shape family.
final List<Piece<HexColor>> defaultHexaLinesCatalog =
    List<Piece<HexColor>>.unmodifiable([
      // 1-cell monomino (1)
      _piece(HexColor.yellow, const [Coord(0, 0)]),

      // 2-cell straight bar (3 orientations)
      ..._rotations(
        _piece(HexColor.cyan, const [Coord(0, 0), Coord(1, 0)]),
        const [0, 1, 2],
      ),

      // 3-cell straight bar (3 orientations)
      ..._rotations(
        _piece(HexColor.green, const [Coord(-1, 0), Coord(0, 0), Coord(1, 0)]),
        const [0, 1, 2],
      ),

      // 3-cell compact triangle (2 orientations)
      ..._rotations(
        _piece(HexColor.green, const [Coord(0, 0), Coord(1, 0), Coord(0, 1)]),
        const [0, 1],
      ),

      // 4-cell straight bar (3 orientations)
      ..._rotations(
        _piece(HexColor.blue, const [
          Coord(-1, 0),
          Coord(0, 0),
          Coord(1, 0),
          Coord(2, 0),
        ]),
        const [0, 1, 2],
      ),

      // 4-cell diamond / rhombus (3 orientations)
      ..._rotations(
        _piece(HexColor.blue, const [
          Coord(0, 0),
          Coord(1, 0),
          Coord(0, 1),
          Coord(1, 1),
        ]),
        const [0, 1, 2],
      ),

      // 4-cell C-arc / bend (6 orientations)
      ..._rotations(
        _piece(HexColor.orange, const [
          Coord(1, -1),
          Coord(0, 0),
          Coord(-1, 0),
          Coord(-1, -1),
        ]),
        const [0, 1, 2, 3, 4, 5],
      ),

      // 4-cell Y-tripod (2 orientations)
      ..._rotations(
        _piece(HexColor.purple, const [
          Coord(0, 0),
          Coord(1, 0),
          Coord(-1, 1),
          Coord(0, -1),
        ]),
        const [0, 1],
      ),

      // 5-cell straight bar (3 orientations)
      ..._rotations(
        _piece(HexColor.red, const [
          Coord(-2, 0),
          Coord(-1, 0),
          Coord(0, 0),
          Coord(1, 0),
          Coord(2, 0),
        ]),
        const [0, 1, 2],
      ),

      // 5-cell C-arc (3 orientations)
      ..._rotations(
        _piece(HexColor.red, const [
          Coord(-1, -1),
          Coord(-1, 0),
          Coord(0, 0),
          Coord(1, -1),
          Coord(1, -2),
        ]),
        const [0, 2, 4],
      ),
    ]);
