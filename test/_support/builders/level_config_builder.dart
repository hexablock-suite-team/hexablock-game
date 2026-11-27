import 'package:hexa/domain/engine/factory/game_config.dart';
import 'package:hexa/domain/topology/board_shape.dart';
import 'package:hexa/domain/topology/hexagon_shape.dart';
import 'package:hexa/domain/topology/piece.dart';

/// Fluent builder for constructing [LevelConfig] instances in tests.
class LevelConfigBuilder<TCell> {
  String _levelId = 'level_1';
  IBoardShape _shape = HexagonShape(2);
  final List<Piece<TCell>> _pieces = [];
  ILevelGoals? _goals;

  LevelConfigBuilder<TCell> withId(String id) {
    _levelId = id;
    return this;
  }

  LevelConfigBuilder<TCell> withShape(IBoardShape shape) {
    _shape = shape;
    return this;
  }

  LevelConfigBuilder<TCell> withPiece(Piece<TCell> piece) {
    _pieces.add(piece);
    return this;
  }

  LevelConfigBuilder<TCell> withGoals(ILevelGoals goals) {
    _goals = goals;
    return this;
  }

  LevelConfig<TCell> build() => LevelConfig<TCell>(
    levelId: _levelId,
    shape: _shape,
    pieces: _pieces,
    goals: _goals,
  );
}
