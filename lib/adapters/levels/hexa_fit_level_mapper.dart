import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_fit/hexa_fit.dart';

import 'level_mapper.dart';

/// Maps a `hexa_fit` catalog entry (ADR-0011) into a [LevelConfig] carrying
/// [FitLevelGoals] as its **Par**:
///
/// `{ levelId, order, shape: [[q,r],…], pieces: [[[q,r],…],…],
///    par: { moves, seconds }, solution: […] }`
///
/// Cells are axial `[q, r]` pairs (ADR-0005). The `solution` is read only by
/// tests and ignored here. Entries that are malformed, have duplicate cells,
/// or whose piece area differs from the **Shape** area are rejected with a
/// [FormatException].
final class HexaFitLevelMapper implements ILevelMapper {
  const HexaFitLevelMapper();

  @override
  String get gameId => HexaFitFactory.defaultGameId;

  @override
  LevelConfig<PieceId> map(Map<String, Object?> json) {
    final levelId = json['levelId'];
    if (levelId is! String || levelId.isEmpty) {
      throw const FormatException('Level must have a non-empty "levelId".');
    }
    final shapeCells = _cells(json['shape'], 'shape');
    final rawPieces = json['pieces'];
    if (rawPieces is! List || rawPieces.isEmpty) {
      throw FormatException('Level "$levelId" must define at least one piece.');
    }
    final pieces = <Piece<PieceId>>[
      for (var i = 0; i < rawPieces.length; i++)
        Piece<PieceId>({
          for (final cell in _cells(rawPieces[i], 'pieces[$i]'))
            cell: PieceId(i),
        }),
    ];
    final pieceArea = pieces.fold<int>(0, (sum, p) => sum + p.cellCount);
    if (pieceArea != shapeCells.length) {
      throw FormatException(
        'Level "$levelId" piece area ($pieceArea) must equal shape area '
        '(${shapeCells.length}).',
      );
    }
    return LevelConfig<PieceId>(
      levelId: levelId,
      shape: CustomShape(shapeCells),
      pieces: pieces,
      goals: _par(json['par'], levelId),
    );
  }

  static FitLevelGoals _par(Object? raw, String levelId) {
    if (raw is! Map) {
      throw FormatException('Level "$levelId" must define "par".');
    }
    final moves = raw['moves'];
    final seconds = raw['seconds'];
    if (moves is! int || moves < 1 || seconds is! int || seconds < 1) {
      throw FormatException(
        'Level "$levelId" par must have positive integer "moves" and "seconds".',
      );
    }
    return FitLevelGoals(
      parMoves: moves,
      parTime: Duration(seconds: seconds),
    );
  }

  static List<Coord> _cells(Object? raw, String field) {
    if (raw is! List || raw.isEmpty) {
      throw FormatException('"$field" must be a non-empty list of cells.');
    }
    final cells = <Coord>[];
    final seen = <Coord>{};
    for (final cell in raw) {
      if (cell is! List ||
          cell.length != 2 ||
          cell[0] is! int ||
          cell[1] is! int) {
        throw FormatException('"$field" cells must be [q, r] integer pairs.');
      }
      final coord = Coord(cell[0] as int, cell[1] as int);
      if (!seen.add(coord)) {
        throw FormatException('"$field" repeats cell $coord.');
      }
      cells.add(coord);
    }
    return cells;
  }
}
