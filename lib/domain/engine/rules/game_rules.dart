import '../core/game_state.dart';
import '../core/move.dart';
import 'move_applier.dart';
import 'move_validator.dart';
import 'outcome_evaluator.dart';
import 'resolver.dart';

/// Composed rule strategy combining validation, application, resolution, and
/// outcome evaluation for a game variant.
abstract interface class IGameRules<
  TCell,
  TMove extends IMove,
  TState extends IGameState<TCell>
>
    implements
        IMoveValidator<TCell, TMove, TState>,
        IMoveApplier<TCell, TMove, TState>,
        IResolver<TCell, TState>,
        IOutcomeEvaluator<TCell, TState> {}
