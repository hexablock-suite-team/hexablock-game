import '../events/game_observer.dart';
import '../phases/game_phase.dart';
import 'game_session.dart';
import 'game_state.dart';
import 'move.dart';
import 'turn_result.dart';

/// Primary variant-agnostic engine port implemented by [GameEngine] and
/// wrapped by optional capability decorators (ADR-0006).
abstract interface class IGameEngine<
  TCell,
  TMove extends IMove,
  TState extends IGameState<TCell>
> {
  GameSession<TState> start(TState initial);

  TurnResult<TState> submit(TMove move);

  GameSession<TState> get session;

  IGamePhase get phase;

  void pause();

  void resume();

  void restore(GameSession<TState> session);

  void subscribe(IGameObserver observer);

  void unsubscribe(IGameObserver observer);
}
