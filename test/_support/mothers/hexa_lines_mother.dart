import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_lines/hexa_lines.dart';

import '../builders/board_builder.dart';
import '../builders/piece_builder.dart';

/// Pure-domain Object Mother for canonical `hexa_lines` pieces, boards, and
/// [LinesState] fixtures (`ADR-0004`).
final class HexaLinesMother {
  const HexaLinesMother._();

  static Piece<HexColor> monomino([HexColor color = HexColor.yellow]) =>
      PieceBuilder<HexColor>().cell(0, 0, color).build();

  static Piece<HexColor> horizontalBar2([HexColor color = HexColor.cyan]) =>
      PieceBuilder<HexColor>().cell(0, 0, color).cell(1, 0, color).build();

  /// 4-cell Y-shaped piece that fits once at `(0, 0)` on a radius-1 board
  /// (7 cells), completes zero lines, and leaves only 3 empty cells so no
  /// remaining 4-cell tray piece can fit (triggering immediate `GameStatus.lost`).
  static Piece<HexColor> radiusOneDefeatPiece([
    HexColor color = HexColor.red,
  ]) => PieceBuilder<HexColor>()
      .cell(0, 0, color)
      .cell(1, -1, color)
      .cell(0, 1, color)
      .cell(-1, 0, color)
      .build();

  static HexBoard<HexColor> emptyBoard({int radius = 2}) =>
      BoardBuilder.hex<HexColor>(radius: radius).buildHex();

  static HexBoard<HexColor> boardWithCells(
    Map<Coord, HexColor> cells, {
    int radius = 2,
  }) => BoardBuilder.hex<HexColor>(radius: radius).withCells(cells).buildHex();

  /// Radius-1 board with `(-1, 0)` and `(1, 0)` occupied, one cell short of
  /// completing the `r = 0` line at `(0, 0)`.
  static HexBoard<HexColor> radiusOneLineMissingCenter({
    HexColor leftColor = HexColor.cyan,
    HexColor rightColor = HexColor.cyan,
  }) => boardWithCells(<Coord, HexColor>{
    const Coord(-1, 0): leftColor,
    const Coord(1, 0): rightColor,
  }, radius: 1);

  /// Radius-2 board leaving only `(0, 0)` plus 5 pairwise non-adjacent cells
  /// empty (one per `q`, `r`, and `s` line). Placing a monomino at `(0, 0)`
  /// clears zero lines and leaves no two adjacent empty cells, so no 2-cell
  /// piece can fit.
  static HexBoard<HexColor> isolatedGapsRadius2Board([
    HexColor fillColor = HexColor.blue,
  ]) {
    final emptyCells = <Coord>{
      const Coord(0, 0),
      const Coord(-2, 0),
      const Coord(-1, 2),
      const Coord(0, -1),
      const Coord(1, 1),
      const Coord(2, -2),
    };
    final builder = BoardBuilder.hex<HexColor>(radius: 2);
    for (final coord in HexagonShape(2).cells()) {
      if (!emptyCells.contains(coord)) {
        builder.withCell(coord, fillColor);
      }
    }
    return builder.buildHex();
  }

  /// Radius-3 board with `q = 0`, `r = 0`, and `s = 0` completely filled except
  /// for `(0, 0)`, plus an optional interior bystander cell (default `(1, 1)`).
  static HexBoard<HexColor> radiusThreeAllAxesMissingCenter({
    Coord? bystander = const Coord(1, 1),
    HexColor bystanderColor = HexColor.yellow,
  }) {
    final cells = <Coord, HexColor>{
      const Coord(0, -3): HexColor.red,
      const Coord(0, -2): HexColor.orange,
      const Coord(0, -1): HexColor.yellow,
      const Coord(0, 1): HexColor.green,
      const Coord(0, 2): HexColor.blue,
      const Coord(0, 3): HexColor.purple,
      const Coord(-3, 0): HexColor.cyan,
      const Coord(-2, 0): HexColor.purple,
      const Coord(-1, 0): HexColor.blue,
      const Coord(1, 0): HexColor.red,
      const Coord(2, 0): HexColor.green,
      const Coord(3, 0): HexColor.orange,
      const Coord(-3, 3): HexColor.blue,
      const Coord(-2, 2): HexColor.orange,
      const Coord(-1, 1): HexColor.cyan,
      const Coord(1, -1): HexColor.purple,
      const Coord(2, -2): HexColor.red,
      const Coord(3, -3): HexColor.green,
    };
    if (bystander != null) {
      cells[bystander] = bystanderColor;
    }
    return boardWithCells(cells, radius: 3);
  }

  static LinesState state({
    HexBoard<HexColor>? board,
    int boardRadius = 2,
    Map<Coord, HexColor>? cells,
    List<Piece<HexColor>?>? tray,
    int streak = 0,
  }) {
    final effectiveBoard =
        board ??
        (cells == null
            ? emptyBoard(radius: boardRadius)
            : boardWithCells(cells, radius: boardRadius));
    return LinesState(
      board: effectiveBoard,
      tray:
          tray ??
          <Piece<HexColor>?>[
            monomino(),
            monomino(),
            monomino(),
          ],
      streak: streak,
    );
  }
}
