import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_fit/hexa_fit.dart';

import '../builders/level_config_builder.dart';
import '../builders/piece_builder.dart';
import '../fakes/fake_fit_level_catalog.dart';

/// Pure-Dart Object Mother for canonical `hexa_fit` levels, pieces, solutions,
/// and Par goal fixtures (`ADR-0004`).
final class HexaFitMother {
  const HexaFitMother._();

  static const String defaultLevelId = 'fit_1';

  /// Placeholder payload proving [HexaFitFactory] re-stamps ids by level order.
  static const PieceId placeholderId = PieceId(99);

  static Piece<PieceId> domino({
    PieceId id = const PieceId(0),
    Coord second = const Coord(1, 0),
  }) => PieceBuilder<PieceId>()
      .cell(0, 0, id)
      .cell(second.q, second.r, id)
      .build();

  static Piece<PieceId> monomino({PieceId id = const PieceId(1)}) =>
      PieceBuilder<PieceId>().cell(0, 0, id).build();

  /// Minimal 3-cell solvable level:
  /// Shape `(0, 0), (1, 0), (0, 1)`; pool `#0` domino `(0, 0)-(1, 0)`,
  /// `#1` monomino `(0, 0)`.
  /// Solution: [minimalThreeCellSolution].
  static LevelConfig<PieceId> minimalThreeCellLevel({
    String id = defaultLevelId,
    ILevelGoals? goals,
  }) {
    final builder = LevelConfigBuilder<PieceId>()
        .withId(id)
        .withShape(
          CustomShape(const <Coord>[Coord(0, 0), Coord(1, 0), Coord(0, 1)]),
        )
        .withPiece(domino(id: const PieceId(0)))
        .withPiece(monomino(id: const PieceId(1)));
    if (goals != null) {
      builder.withGoals(goals);
    }
    return builder.build();
  }

  /// Canonical solution moves for [minimalThreeCellLevel] and fixture catalog
  /// levels produced by `numberedFitLevelDocument`.
  static const List<FitMove> minimalThreeCellSolution = <FitMove>[
    FitPlacePiece(pieceId: PieceId(0), origin: Coord(0, 0)),
    FitPlacePiece(pieceId: PieceId(1), origin: Coord(0, 1)),
  ];

  /// 4-cell solvable level:
  /// Shape `(0, 0), (1, 0), (2, 0), (0, 1)`; pool `#0` domino, `#1` monomino,
  /// `#2` monomino (stamped with [placeholderPieceId] so tests can verify
  /// factory re-stamping by level order).
  /// Solution: [fourCellSolution].
  static LevelConfig<PieceId> fourCellLevel({
    String id = defaultLevelId,
    PieceId placeholderPieceId = placeholderId,
    ILevelGoals? goals,
  }) {
    final builder = LevelConfigBuilder<PieceId>()
        .withId(id)
        .withShape(
          CustomShape(const <Coord>[
            Coord(0, 0),
            Coord(1, 0),
            Coord(2, 0),
            Coord(0, 1),
          ]),
        )
        .withPiece(domino(id: placeholderPieceId))
        .withPiece(monomino(id: placeholderPieceId))
        .withPiece(monomino(id: placeholderPieceId));
    if (goals != null) {
      builder.withGoals(goals);
    }
    return builder.build();
  }

  /// Canonical solution moves for [fourCellLevel].
  static const List<FitMove> fourCellSolution = <FitMove>[
    FitPlacePiece(pieceId: PieceId(0), origin: Coord(0, 0)),
    FitPlacePiece(pieceId: PieceId(1), origin: Coord(2, 0)),
    FitPlacePiece(pieceId: PieceId(2), origin: Coord(0, 1)),
  ];

  static FitLevelGoals parGoals({
    int parMoves = 2,
    Duration parTime = const Duration(seconds: 30),
  }) => FitLevelGoals(parMoves: parMoves, parTime: parTime);

  static FakeFitLevelCatalog goalsCatalog({
    String levelId = defaultLevelId,
    int parMoves = 2,
    Duration parTime = const Duration(seconds: 30),
  }) => FakeFitLevelCatalog(<String, FitLevelGoals>{
    levelId: parGoals(parMoves: parMoves, parTime: parTime),
  });
}
