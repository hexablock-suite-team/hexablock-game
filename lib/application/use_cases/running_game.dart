import 'package:hexa/domain/domain.dart';

/// Active runtime handle for a started [GameSession], pairing the assembled
/// engine and optional capabilities with its `gameId`, initial `seed`, and
/// [SeededRandom] source (for future `RandomSnapshot` capture/restore).
final class RunningGame<
  TCell,
  TMove extends IMove,
  TState extends IGameState<TCell>
> {
  final String gameId;
  final int seed;
  final AssembledGame<TCell, TMove, TState> assembled;
  final SeededRandom rng;

  const RunningGame({
    required this.gameId,
    required this.seed,
    required this.assembled,
    required this.rng,
  });

  IGameEngine<TCell, TMove, TState> get engine => assembled.engine;

  IUndoable? get undoable => assembled.undoable;

  ITimed? get timed => assembled.timed;

  IRandomSeeded? get seeded => assembled.seeded;

  GameSession<TState> get session => assembled.engine.session;
}
