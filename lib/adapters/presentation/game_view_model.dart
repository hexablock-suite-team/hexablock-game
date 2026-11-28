import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';

import 'game_view_state.dart';
import 'variant_presenter.dart';

/// Listener callback invoked whenever [GameViewModel.state] changes.
typedef GameStateListener<TBoardView> =
    void Function(GameViewState<TBoardView> state);

/// Generic Flutter-free ViewModel driving the shared Game screen for any
/// registered variant (`ADR-0003`, `ADR-0008`).
final class GameViewModel<
  TCell,
  TMove extends IMove,
  TState extends IGameState<TCell>,
  TBoardView
> {
  final IGameVariantFactory<TCell, TMove, TState> _factory;
  final StartGameUseCase<TCell, TMove, TState> _startGameUseCase;
  final IUseCase<
    SubmitMoveInput<TCell, TMove, TState>,
    SubmitMoveOutput<TCell, TState>
  >
  _submitMoveUseCase;
  final IVariantPresenter<TState, TBoardView> _presenter;
  final List<GameStateListener<TBoardView>> _listeners =
      <GameStateListener<TBoardView>>[];

  GameViewState<TBoardView> _state;
  RunningGame<TCell, TMove, TState>? _runningGame;

  GameViewModel({
    required String gameId,
    required this._factory,
    required this._startGameUseCase,
    IUseCase<
      SubmitMoveInput<TCell, TMove, TState>,
      SubmitMoveOutput<TCell, TState>
    >?
    submitMoveUseCase,
    required this._presenter,
  }) : _submitMoveUseCase =
           submitMoveUseCase ?? SubmitMoveUseCase<TCell, TMove, TState>(),
       _state = GameViewState<TBoardView>.initial(gameId);

  GameViewState<TBoardView> get state => _state;

  /// Active assembled game handle, populated after [start] completes.
  RunningGame<TCell, TMove, TState>? get runningGame => _runningGame;

  /// Convenience accessor to the active engine for move submission.
  IGameEngine<TCell, TMove, TState>? get engine => _runningGame?.engine;

  void addListener(GameStateListener<TBoardView> listener) {
    _listeners.add(listener);
  }

  void removeListener(GameStateListener<TBoardView> listener) {
    _listeners.remove(listener);
  }

  void dispose() {
    _listeners.clear();
  }

  /// Starts a fresh deterministically seeded [GameSession] (`UC-003`) or
  /// resumes a [SavedSession] when [resume] is `true` (`UC-003 A1`), projecting
  /// its state into [state].
  Future<GameViewState<TBoardView>> start({
    IGameConfig? config,
    int? seedOverride,
    IClock? clock,
    bool resume = false,
  }) async {
    _setState(
      _state.copyWith(
        isLoading: true,
        isResolving: false,
        isNewBest: false,
        lastRejection: null,
        errorCode: null,
        persistenceWarningCode: null,
      ),
    );

    final output = await _startGameUseCase(
      StartGameInput<TCell, TMove, TState>(
        factory: _factory,
        config: config,
        seedOverride: seedOverride,
        clock: clock,
        resume: resume,
      ),
    );

    _runningGame = output.runningGame;
    final session = output.runningGame.session;
    final boardView = _presenter.present(session.state);

    final nextState = GameViewState<TBoardView>(
      gameId: output.runningGame.gameId,
      score: session.score.value,
      bestScore: output.progress.bestScore,
      isNewBest: false,
      moveCount: session.moveCount,
      status: session.status,
      isLoading: false,
      isResolving: false,
      boardView: boardView,
      lastRejection: null,
      lastEvents: const <IDomainEvent>[],
      errorCode: null,
      persistenceWarningCode: output.progressLoadFailed
          ? GameWarningCodes.progressLoadFailed
          : null,
      canUndo: output.runningGame.undoable?.canUndo ?? false,
      canRedo: output.runningGame.undoable?.canRedo ?? false,
      elapsed: output.runningGame.timed?.elapsed(),
    );

    _setState(nextState);
    return _state;
  }

  /// Starts a fresh clean [GameSession] with refreshed [Progress], score `0`,
  /// cleared transient feedback, discarded saved session, and a newly dealt
  /// initial state (`UC-004`).
  Future<GameViewState<TBoardView>> playAgain({
    IGameConfig? config,
    int? seedOverride,
    IClock? clock,
  }) => start(
    config: config,
    seedOverride: seedOverride,
    clock: clock,
    resume: false,
  );

  /// Submits a single [move] through the generic [SubmitMoveUseCase] (`UC-004`).
  ///
  /// - Ignores concurrent calls while [GameViewState.isResolving] is active or
  ///   when no session is running (`UC-004 A2`).
  /// - Leaves board, score, move count, and status unchanged on domain
  ///   [Rejection] (`UC-004 A1`).
  /// - Preserves the exact prior [GameViewState] and surfaces
  ///   [GameErrorCodes.unexpectedTurnError] on unexpected exceptions (`UC-004 E1`).
  Future<GameViewState<TBoardView>> submitMove(TMove move) async {
    final running = _runningGame;
    if (running == null || _state.isLoading || _state.isResolving) {
      return _state;
    }

    final previousState = _state;
    _setState(
      previousState.copyWith(
        isResolving: true,
        lastRejection: null,
        lastEvents: const <IDomainEvent>[],
        errorCode: null,
      ),
    );

    try {
      final output = await _submitMoveUseCase(
        SubmitMoveInput<TCell, TMove, TState>(
          runningGame: running,
          move: move,
        ),
      );

      if (!identical(_runningGame, running)) {
        return _state;
      }

      final result = output.turnResult;
      if (result.accepted) {
        final session = result.session;
        final boardView = _presenter.present(session.state);
        final needsResolution = _presenter.hasResolutionFeedback(result.events);
        final updatedBestScore =
            output.updatedBestScore ?? previousState.bestScore;
        final persistenceWarningCode = output.progressSaveFailed
            ? GameWarningCodes.progressSaveFailed
            : output.sessionSaveFailed
            ? GameWarningCodes.sessionSaveFailed
            : previousState.persistenceWarningCode ==
                  GameWarningCodes.sessionSaveFailed
            ? null
            : previousState.persistenceWarningCode;

        _setState(
          previousState.copyWith(
            score: session.score.value,
            bestScore: updatedBestScore,
            isNewBest: output.isNewBest ? true : previousState.isNewBest,
            moveCount: session.moveCount,
            status: session.status,
            isResolving: needsResolution,
            boardView: boardView,
            lastRejection: null,
            lastEvents: result.events,
            errorCode: null,
            persistenceWarningCode: persistenceWarningCode,
            canUndo: running.undoable?.canUndo ?? false,
            canRedo: running.undoable?.canRedo ?? false,
            elapsed: running.timed?.elapsed(),
          ),
        );
      } else {
        _setState(
          previousState.copyWith(
            isResolving: false,
            lastRejection: result.rejection,
            lastEvents: const <IDomainEvent>[],
            errorCode: null,
          ),
        );
      }
    } catch (_) {
      if (!identical(_runningGame, running)) {
        return _state;
      }
      _setState(
        previousState.copyWith(
          isResolving: false,
          lastRejection: null,
          errorCode: GameErrorCodes.unexpectedTurnError,
        ),
      );
    }

    return _state;
  }

  /// Releases the transient resolution lock (`isResolving`) after the UI
  /// completes its post-turn feedback window (`UC-004 A2`).
  void completeResolution() {
    if (!_state.isResolving) {
      return;
    }
    _setState(_state.copyWith(isResolving: false));
  }

  void _setState(GameViewState<TBoardView> next) {
    if (_state == next) return;
    _state = next;
    for (final listener in List<GameStateListener<TBoardView>>.of(_listeners)) {
      listener(_state);
    }
  }
}
