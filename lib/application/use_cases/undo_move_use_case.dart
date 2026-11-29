import 'package:hexa/domain/domain.dart';

import 'persist_session_use_case.dart';
import 'running_game.dart';
import 'use_case.dart';

/// Input parameters for [UndoMoveUseCase] (`UC-005`, `ADR-0008`).
final class UndoMoveInput<
  TCell,
  TMove extends IMove,
  TState extends IGameState<TCell>
> {
  final RunningGame<TCell, TMove, TState> runningGame;

  const UndoMoveInput({required this.runningGame});
}

/// Result returned by [UndoMoveUseCase] reporting whether an undo occurred,
/// the current [GameSession], and whether mid-session checkpoint re-sync
/// failed non-blockingly (`UC-005`).
final class UndoMoveOutput<TCell, TState extends IGameState<TCell>> {
  final bool undone;
  final GameSession<TState> session;
  final bool sessionSaveFailed;

  const UndoMoveOutput({
    required this.undone,
    required this.session,
    this.sessionSaveFailed = false,
  });
}

/// Generic use case reverting the most recent accepted move on any
/// [RunningGame] that exposes [IUndoable] (`UC-005`, `ADR-0008`).
final class UndoMoveUseCase<
  TCell,
  TMove extends IMove,
  TState extends IGameState<TCell>
>
    implements
        IUseCase<
          UndoMoveInput<TCell, TMove, TState>,
          UndoMoveOutput<TCell, TState>
        > {
  final IUseCase<PersistSessionInput, void>? _persistSessionUseCase;

  const UndoMoveUseCase({this._persistSessionUseCase});

  @override
  Future<UndoMoveOutput<TCell, TState>> call(
    UndoMoveInput<TCell, TMove, TState> input,
  ) async {
    final undoable = input.runningGame.undoable;
    if (undoable == null || !undoable.undo()) {
      return UndoMoveOutput<TCell, TState>(
        undone: false,
        session: input.runningGame.session,
      );
    }

    final restoredSession = input.runningGame.session;
    var sessionSaveFailed = false;
    final persistUseCase = _persistSessionUseCase;
    if (persistUseCase != null) {
      try {
        if (restoredSession.moveCount > 0) {
          await persistUseCase(
            PersistSessionInput.checkpoint(input.runningGame),
          );
        } else {
          await persistUseCase(
            PersistSessionInput.discard(input.runningGame.gameId),
          );
        }
      } catch (_) {
        sessionSaveFailed = true;
      }
    }

    return UndoMoveOutput<TCell, TState>(
      undone: true,
      session: restoredSession,
      sessionSaveFailed: sessionSaveFailed,
    );
  }
}
