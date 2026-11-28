import 'package:hexa/domain/domain.dart';

/// Active runtime handle for a started [GameSession], pairing the assembled
/// engine, optional capabilities, and variant [IProgressModel] with its
/// `gameId`, initial `seed`, and [SeededRandom] source (for future
/// `RandomSnapshot` capture/restore).
final class RunningGame<
  TCell,
  TMove extends IMove,
  TState extends IGameState<TCell>
> {
  final String gameId;
  final int seed;
  final AssembledGame<TCell, TMove, TState> assembled;
  final SeededRandom rng;
  final IProgressModel progressModel;
  final String? levelId;

  const RunningGame({
    required this.gameId,
    required this.seed,
    required this.assembled,
    required this.rng,
    this.progressModel = const HighScoreProgress(),
    this.levelId,
  });

  IGameEngine<TCell, TMove, TState> get engine => assembled.engine;

  IUndoable? get undoable => assembled.undoable;

  ITimed? get timed => assembled.timed;

  IRandomSeeded? get seeded => assembled.seeded;

  GameSession<TState> get session => assembled.engine.session;
}
