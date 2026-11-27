import '../core/game_state.dart';
import '../core/move.dart';
import '../core/validation_result.dart';

/// Segregated rule contract validating whether a [Move] is legal in a state.
abstract interface class IMoveValidator<
  TCell,
  TMove extends IMove,
  TState extends IGameState<TCell>
> {
  ValidationResult validate(TState state, TMove move);
}
