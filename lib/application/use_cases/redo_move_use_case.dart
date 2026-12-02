import 'package:hexa/domain/domain.dart';

import 'persist_session_use_case.dart';
import 'running_game.dart';
import 'use_case.dart';

/// Input parameters for [RedoMoveUseCase] (`UC-006`, `ADR-0008`).
final class RedoMoveInput<
  TCell,
  TMove extends IMove,
  TState extends IGameState<TCell>
> {
  final RunningGame<TCell, TMove, TState> runningGame;

  const RedoMoveInput({required this.runningGame});
}

/// Result returned by [RedoMoveUseCase] reporting whether a redo occurred,
/// the current [GameSession], and whether mid-session checkpoint re-sync
/// failed non-blockingly (`UC-006`).
final class RedoMoveOutput<TCell, TState extends IGameState<TCell>> {
  final bool redone;
  final GameSession<TState> session;
  final bool sessionSaveFailed;

  const RedoMoveOutput({
    required this.redone,
    required this.session,
    this.sessionSaveFailed = false,
  });
}

/// Generic use case replaying the most recently undone move on any
/// [RunningGame] that exposes [IUndoable]; the mirror of [UndoMoveUseCase]
/// (`UC-006`, `ADR-0008`). Whether redo is available at all is the variant's
/// history policy (`ADR-0006`), never a check here.
final class RedoMoveUseCase<
  TCell,
  TMove extends IMove,
  TState extends IGameState<TCell>
>
    implements
        IUseCase<
          RedoMoveInput<TCell, TMove, TState>,
          RedoMoveOutput<TCell, TState>
        > {
  final IUseCase<PersistSessionInput, void>? _persistSessionUseCase;

  const RedoMoveUseCase({this._persistSessionUseCase});

  @override
  Future<RedoMoveOutput<TCell, TState>> call(
    RedoMoveInput<TCell, TMove, TState> input,
  ) async {
    final undoable = input.runningGame.undoable;
    if (undoable == null || !undoable.redo()) {
      return RedoMoveOutput<TCell, TState>(
        redone: false,
        session: input.runningGame.session,
      );
    }

    final restoredSession = input.runningGame.session;
    var sessionSaveFailed = false;
    final persistUseCase = _persistSessionUseCase;
    if (persistUseCase != null) {
      try {
        await persistUseCase(PersistSessionInput.checkpoint(input.runningGame));
      } catch (_) {
        sessionSaveFailed = true;
      }
    }

    return RedoMoveOutput<TCell, TState>(
      redone: true,
      session: restoredSession,
      sessionSaveFailed: sessionSaveFailed,
    );
  }
}
