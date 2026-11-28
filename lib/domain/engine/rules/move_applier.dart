import '../core/game_state.dart';
import '../core/move.dart';
import '../core/transition.dart';

/// Segregated rule contract applying a validated [Move] to produce a [Transition].
abstract interface class IMoveApplier<
  TCell,
  TMove extends IMove,
  TState extends IGameState<TCell>
> {
  Transition<TState> apply(TState state, TMove move);
}
