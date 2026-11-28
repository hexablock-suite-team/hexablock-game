import '../core/game_state.dart';
import '../core/transition.dart';

/// Segregated rule contract executing one post-move resolution step.
///
/// Returning `null` signals that the state has stabilized.
abstract interface class IResolver<TCell, TState extends IGameState<TCell>> {
  Transition<TState>? resolveStep(TState state);
}
