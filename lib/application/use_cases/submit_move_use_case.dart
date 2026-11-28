import 'package:hexa/domain/domain.dart';

import 'running_game.dart';
import 'use_case.dart';

/// Input parameters for [SubmitMoveUseCase] (`UC-004`, `ADR-0008`).
final class SubmitMoveInput<
  TCell,
  TMove extends IMove,
  TState extends IGameState<TCell>
> {
  final RunningGame<TCell, TMove, TState> runningGame;
  final TMove move;

  const SubmitMoveInput({required this.runningGame, required this.move});
}

/// Result returned by [SubmitMoveUseCase] wrapping the domain [TurnResult].
final class SubmitMoveOutput<TCell, TState extends IGameState<TCell>> {
  final TurnResult<TState> turnResult;

  const SubmitMoveOutput({required this.turnResult});
}

/// Generic use case executing a single [TMove] against any active
/// [RunningGame] (`UC-004`, `ADR-0008`).
///
/// Variant-agnostic: delegates validation, resolution, scoring, and outcome
/// evaluation strictly to [IGameEngine.submit]. Unexpected exceptions propagate
/// after the engine rolls back atomically so callers can handle `UC-004 E1`.
final class SubmitMoveUseCase<
  TCell,
  TMove extends IMove,
  TState extends IGameState<TCell>
>
    implements
        IUseCase<
          SubmitMoveInput<TCell, TMove, TState>,
          SubmitMoveOutput<TCell, TState>
        > {
  const SubmitMoveUseCase();

  @override
  Future<SubmitMoveOutput<TCell, TState>> call(
    SubmitMoveInput<TCell, TMove, TState> input,
  ) async {
    final turnResult = input.runningGame.engine.submit(input.move);
    return SubmitMoveOutput<TCell, TState>(turnResult: turnResult);
  }
}
