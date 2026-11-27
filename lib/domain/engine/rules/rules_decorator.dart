import '../core/game_state.dart';
import '../core/game_status.dart';
import '../core/move.dart';
import '../core/transition.dart';
import '../core/validation_result.dart';
import 'game_rules.dart';

/// Base Decorator delegating all [IGameRules] operations to [inner].
abstract class RulesDecorator<
  TCell,
  TMove extends IMove,
  TState extends IGameState<TCell>
>
    implements IGameRules<TCell, TMove, TState> {
  final IGameRules<TCell, TMove, TState> inner;

  const RulesDecorator(this.inner);

  @override
  ValidationResult validate(TState state, TMove move) =>
      inner.validate(state, move);

  @override
  Transition<TState> apply(TState state, TMove move) =>
      inner.apply(state, move);

  @override
  Transition<TState>? resolveStep(TState state) => inner.resolveStep(state);

  @override
  GameStatus evaluate(TState state) => inner.evaluate(state);
}
