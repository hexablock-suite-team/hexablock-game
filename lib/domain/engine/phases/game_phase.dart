import '../core/game_engine.dart';
import '../core/game_state.dart';
import '../core/move.dart';
import '../core/rejection.dart';
import '../core/turn_result.dart';

/// State-pattern lifecycle contract governing which operations [GameEngine]
/// currently permits.
abstract interface class IGamePhase {
  TurnResult<TState> submit<
    TCell,
    TMove extends IMove,
    TState extends IGameState<TCell>
  >(GameEngine<TCell, TMove, TState> engine, TMove move);

  void pause<TCell, TMove extends IMove, TState extends IGameState<TCell>>(
    GameEngine<TCell, TMove, TState> engine,
  );

  void resume<TCell, TMove extends IMove, TState extends IGameState<TCell>>(
    GameEngine<TCell, TMove, TState> engine,
  );
}

/// Active play phase accepting moves and pause requests.
final class PlayingPhase implements IGamePhase {
  const PlayingPhase();

  @override
  TurnResult<TState> submit<
    TCell,
    TMove extends IMove,
    TState extends IGameState<TCell>
  >(GameEngine<TCell, TMove, TState> engine, TMove move) =>
      engine.runTurn(move);

  @override
  void pause<TCell, TMove extends IMove, TState extends IGameState<TCell>>(
    GameEngine<TCell, TMove, TState> engine,
  ) => engine.enterPaused();

  @override
  void resume<TCell, TMove extends IMove, TState extends IGameState<TCell>>(
    GameEngine<TCell, TMove, TState> engine,
  ) {}
}

/// Transient phase while a turn is applying and resolving; rejects re-entrant
/// moves and defers pause requests until the turn finishes (UC-007 A1).
final class ResolvingPhase implements IGamePhase {
  const ResolvingPhase();

  @override
  TurnResult<TState> submit<
    TCell,
    TMove extends IMove,
    TState extends IGameState<TCell>
  >(GameEngine<TCell, TMove, TState> engine, TMove move) =>
      TurnResult<TState>.rejected(
        engine.session,
        const Rejection('engine.resolving'),
      );

  @override
  void pause<TCell, TMove extends IMove, TState extends IGameState<TCell>>(
    GameEngine<TCell, TMove, TState> engine,
  ) => engine.deferPause();

  @override
  void resume<TCell, TMove extends IMove, TState extends IGameState<TCell>>(
    GameEngine<TCell, TMove, TState> engine,
  ) => engine.cancelDeferredPause();
}

/// Paused play phase rejecting moves until [resume] is called.
final class PausedPhase implements IGamePhase {
  const PausedPhase();

  @override
  TurnResult<TState> submit<
    TCell,
    TMove extends IMove,
    TState extends IGameState<TCell>
  >(GameEngine<TCell, TMove, TState> engine, TMove move) =>
      TurnResult<TState>.rejected(
        engine.session,
        const Rejection('engine.paused'),
      );

  @override
  void pause<TCell, TMove extends IMove, TState extends IGameState<TCell>>(
    GameEngine<TCell, TMove, TState> engine,
  ) {}

  @override
  void resume<TCell, TMove extends IMove, TState extends IGameState<TCell>>(
    GameEngine<TCell, TMove, TState> engine,
  ) => engine.enterPlaying();
}

/// Terminal victory phase rejecting all moves and ignoring pause/resume.
final class VictoryPhase implements IGamePhase {
  const VictoryPhase();

  @override
  TurnResult<TState> submit<
    TCell,
    TMove extends IMove,
    TState extends IGameState<TCell>
  >(GameEngine<TCell, TMove, TState> engine, TMove move) =>
      TurnResult<TState>.rejected(
        engine.session,
        const Rejection('engine.victory'),
      );

  @override
  void pause<TCell, TMove extends IMove, TState extends IGameState<TCell>>(
    GameEngine<TCell, TMove, TState> engine,
  ) {}

  @override
  void resume<TCell, TMove extends IMove, TState extends IGameState<TCell>>(
    GameEngine<TCell, TMove, TState> engine,
  ) {}
}

/// Terminal defeat phase rejecting all moves and ignoring pause/resume.
final class GameOverPhase implements IGamePhase {
  const GameOverPhase();

  @override
  TurnResult<TState> submit<
    TCell,
    TMove extends IMove,
    TState extends IGameState<TCell>
  >(GameEngine<TCell, TMove, TState> engine, TMove move) =>
      TurnResult<TState>.rejected(
        engine.session,
        const Rejection('engine.game_over'),
      );

  @override
  void pause<TCell, TMove extends IMove, TState extends IGameState<TCell>>(
    GameEngine<TCell, TMove, TState> engine,
  ) {}

  @override
  void resume<TCell, TMove extends IMove, TState extends IGameState<TCell>>(
    GameEngine<TCell, TMove, TState> engine,
  ) {}
}
