import '../core/game_state.dart';
import '../core/game_status.dart';

/// Segregated rule contract evaluating win, loss, or ongoing status.
abstract interface class IOutcomeEvaluator<
  TCell,
  TState extends IGameState<TCell>
> {
  GameStatus evaluate(TState state);
}
