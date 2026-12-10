import '../../topology/coord.dart';
import '../../topology/piece.dart';
import 'hex_color.dart';

Piece<HexColor> _piece(HexColor color, Iterable<Coord> coords) =>
    Piece<HexColor>({for (final coord in coords) coord: color});

/// Curated 13-piece canonical catalog of 1-to-5-cell `Coord(0, 0)`-anchored,
/// connected, rotation-and-translation-distinct polyhex shapes (ADR-0005) with
/// fixed semantic [HexColor] per shape family.
///
/// Players can rotate tray pieces in 60-degree increments via `RotatePiece`, so
/// the catalog contains only one canonical orientation per base shape.
final List<Piece<HexColor>> defaultHexaLinesCatalog =
    List<Piece<HexColor>>.unmodifiable([
      // 1-cell monomino
      _piece(HexColor.yellow, const [Coord(0, 0)]),

      // 2-cell straight bar
      _piece(HexColor.cyan, const [Coord(0, 0), Coord(1, 0)]),

      // 3-cell straight bar
      _piece(HexColor.green, const [Coord(-1, 0), Coord(0, 0), Coord(1, 0)]),

      // 3-cell compact triangle
      _piece(HexColor.green, const [Coord(0, 0), Coord(1, 0), Coord(0, 1)]),

      // 3-cell V-bend (120-degree angle)
      _piece(HexColor.cyan, const [Coord(-1, 0), Coord(0, 0), Coord(1, -1)]),

      // 4-cell straight bar
      _piece(HexColor.blue, const [
        Coord(-1, 0),
        Coord(0, 0),
        Coord(1, 0),
        Coord(2, 0),
      ]),

      // 4-cell diamond / rhombus
      _piece(HexColor.blue, const [
        Coord(0, 0),
        Coord(1, 0),
        Coord(0, 1),
        Coord(1, 1),
      ]),

      // 4-cell C-arc / bend
      _piece(HexColor.orange, const [
        Coord(1, -1),
        Coord(0, 0),
        Coord(-1, 0),
        Coord(-1, -1),
      ]),

      // 4-cell Y-tripod
      _piece(HexColor.purple, const [
        Coord(0, 0),
        Coord(1, 0),
        Coord(-1, 1),
        Coord(0, -1),
      ]),

      // 4-cell L-hook (3 straight + 1 angled 60 degrees CCW)
      _piece(HexColor.orange, const [
        Coord(-1, 0),
        Coord(0, 0),
        Coord(1, 0),
        Coord(2, -1),
      ]),

      // 4-cell inverted L-hook (chiral mirror: 3 straight + 1 angled 60 degrees CW)
      _piece(HexColor.orange, const [
        Coord(-1, 0),
        Coord(0, 0),
        Coord(1, 0),
        Coord(1, 1),
      ]),

      // 5-cell straight bar
      _piece(HexColor.red, const [
        Coord(-2, 0),
        Coord(-1, 0),
        Coord(0, 0),
        Coord(1, 0),
        Coord(2, 0),
      ]),

      // 5-cell C-arc
      _piece(HexColor.red, const [
        Coord(-1, -1),
        Coord(-1, 0),
        Coord(0, 0),
        Coord(1, -1),
        Coord(1, -2),
      ]),
    ]);
