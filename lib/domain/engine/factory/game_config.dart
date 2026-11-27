import '../../topology/board_shape.dart';
import '../../topology/piece.dart';

/// Marker contract for configuration passed when initializing a game session.
abstract interface class IGameConfig {}

/// Marker contract for variant-specific level goals attached to [LevelConfig].
abstract interface class ILevelGoals {}

/// Configuration for endless game variants requiring an explicit RNG [seed].
final class EndlessConfig implements IGameConfig {
  final int seed;

  const EndlessConfig({required this.seed});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EndlessConfig && other.seed == seed;

  @override
  int get hashCode => seed.hashCode;
}

/// Configuration for level-based game variants carrying the level identifier,
/// playable [shape], ordered [pieces], and optional variant [goals].
final class LevelConfig<TCell> implements IGameConfig {
  final String levelId;
  final IBoardShape shape;
  final List<Piece<TCell>> pieces;
  final ILevelGoals? goals;

  LevelConfig({
    required this.levelId,
    required this.shape,
    required Iterable<Piece<TCell>> pieces,
    this.goals,
  }) : pieces = List<Piece<TCell>>.unmodifiable(pieces);
}
