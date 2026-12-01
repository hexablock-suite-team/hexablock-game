import 'dart:async';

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
  final IUseCase<
    UndoMoveInput<TCell, TMove, TState>,
    UndoMoveOutput<TCell, TState>
  >
  _undoMoveUseCase;
  final IVariantPresenter<TState, TBoardView> _presenter;
  final IAudioService? _audioService;
  final List<GameStateListener<TBoardView>> _listeners =
      <GameStateListener<TBoardView>>[];

  GameViewState<TBoardView> _state;
  RunningGame<TCell, TMove, TState>? _runningGame;
  bool _isUndoing = false;
  bool _isStarting = false;
  bool _pauseRequested = false;
  int _startEpoch = 0;
  bool _disposed = false;

  GameViewModel({
    required String gameId,
    required this._factory,
    required this._startGameUseCase,
    IUseCase<
      SubmitMoveInput<TCell, TMove, TState>,
      SubmitMoveOutput<TCell, TState>
    >?
    submitMoveUseCase,
    IUseCase<
      UndoMoveInput<TCell, TMove, TState>,
      UndoMoveOutput<TCell, TState>
    >?
    undoMoveUseCase,
    required this._presenter,
    this._audioService,
  }) : _submitMoveUseCase =
           submitMoveUseCase ?? SubmitMoveUseCase<TCell, TMove, TState>(),
       _undoMoveUseCase =
           undoMoveUseCase ?? UndoMoveUseCase<TCell, TMove, TState>(),
       _state = GameViewState<TBoardView>.initial(gameId);

  GameViewState<TBoardView> get state => _state;

  void addListener(GameStateListener<TBoardView> listener) {
    _listeners.add(listener);
  }

  void removeListener(GameStateListener<TBoardView> listener) {
    _listeners.remove(listener);
  }

  void dispose() {
    _disposed = true;
    _runningGame?.dispose();
    _runningGame = null;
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
    final epoch = ++_startEpoch;
    _isStarting = true;
    _pauseRequested = false;
    _runningGame?.dispose();
    _runningGame = null;
    _setState(
      _state.copyWith(
        isLoading: true,
        isResolving: false,
        isPaused: false,
        isNewBest: false,
        lastRejection: null,
        errorCode: null,
        persistenceWarningCode: null,
      ),
    );

    final StartGameOutput<TCell, TMove, TState> output;
    try {
      output = await _startGameUseCase(
        StartGameInput<TCell, TMove, TState>(
          factory: _factory,
          config: config,
          seedOverride: seedOverride,
          clock: clock,
          resume: resume,
        ),
      );
    } finally {
      if (epoch == _startEpoch) {
        _isStarting = false;
      }
    }

    if (_disposed || epoch != _startEpoch) {
      output.runningGame.dispose();
      return _state;
    }

    _runningGame?.dispose();
    _runningGame = output.runningGame;
    final session = output.runningGame.session;
    final shouldPause = _pauseRequested && session.status == GameStatus.playing;
    _pauseRequested = false;
    if (shouldPause) {
      output.runningGame.engine.pause();
    }
    final boardView = _presenter.present(
      session.state,
      lastEvents: const <IDomainEvent>[],
    );

    final nextState = GameViewState<TBoardView>(
      gameId: output.runningGame.gameId,
      score: session.score.value,
      bestScore: output.progress.bestScore,
      isNewBest: false,
      moveCount: session.moveCount,
      status: session.status,
      isLoading: false,
      isResolving: false,
      isPaused: shouldPause,
      boardView: boardView,
      lastRejection: null,
      lastEvents: const <IDomainEvent>[],
      errorCode: null,
      persistenceWarningCode: output.progressLoadFailed
          ? GameWarningCodes.progressLoadFailed
          : null,
      supportsUndo: output.runningGame.undoable != null,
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
    if (running == null ||
        _isUndoing ||
        _state.isLoading ||
        _state.isResolving ||
        _state.isPaused) {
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
        final boardView = _presenter.present(
          session.state,
          lastEvents: result.events,
        );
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
        final boardView = _presenter.present(
          result.session.state,
          lastEvents: const <IDomainEvent>[],
        );
        _setState(
          previousState.copyWith(
            isResolving: false,
            boardView: boardView,
            lastRejection: result.rejection,
            lastEvents: const <IDomainEvent>[],
            errorCode: null,
          ),
        );
        final audioService = _audioService;
        if (audioService != null) {
          unawaited(_safePlay(audioService, SoundCue.invalidMove));
        }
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

  /// Reverts the most recent accepted move through the generic
  /// [UndoMoveUseCase] when the active variant exposes [IUndoable] (`UC-005`).
  ///
  /// Ignores calls when no session is running, while loading or resolving,
  /// when `!state.canUndo`, or after reaching a terminal status
  /// ([GameStatus.won] or [GameStatus.lost]) (`UC-005 E1`).
  Future<GameViewState<TBoardView>> undo() async {
    final running = _runningGame;
    if (running == null ||
        _isUndoing ||
        _state.isLoading ||
        _state.isResolving ||
        _state.isPaused ||
        !_state.canUndo ||
        _state.status == GameStatus.won ||
        _state.status == GameStatus.lost) {
      return _state;
    }

    final previousState = _state;
    _isUndoing = true;
    try {
      final output = await _undoMoveUseCase(
        UndoMoveInput<TCell, TMove, TState>(runningGame: running),
      );

      if (!identical(_runningGame, running)) {
        return _state;
      }

      if (!output.undone) {
        _setState(
          previousState.copyWith(
            canUndo: running.undoable?.canUndo ?? false,
            canRedo: running.undoable?.canRedo ?? false,
          ),
        );
        return _state;
      }

      final session = output.session;
      final boardView = _presenter.present(
        session.state,
        lastEvents: const <IDomainEvent>[],
      );
      final persistenceWarningCode = output.sessionSaveFailed
          ? GameWarningCodes.sessionSaveFailed
          : previousState.persistenceWarningCode ==
                GameWarningCodes.sessionSaveFailed
          ? null
          : previousState.persistenceWarningCode;

      _setState(
        previousState.copyWith(
          score: session.score.value,
          moveCount: session.moveCount,
          status: session.status,
          isResolving: false,
          boardView: boardView,
          lastRejection: null,
          lastEvents: const <IDomainEvent>[],
          errorCode: null,
          persistenceWarningCode: persistenceWarningCode,
          canUndo: running.undoable?.canUndo ?? false,
          canRedo: running.undoable?.canRedo ?? false,
          elapsed: running.timed?.elapsed(),
        ),
      );
    } finally {
      _isUndoing = false;
    }

    return _state;
  }

  /// Pauses an actively playing [GameSession], freezing any active timer.
  ///
  /// If a session start is currently loading, queues the pause so the session
  /// finishes loading in the paused state. Ignores calls before [start] is
  /// invoked or when the session has already reached a terminal status
  /// ([GameStatus.won] or [GameStatus.lost]).
  void pause() => _setPaused(true);

  /// Resumes a paused [GameSession], restarting any active timer.
  ///
  /// Clears any pending pause queued during loading and ignores calls before
  /// [start] is invoked or when the session has already reached a terminal
  /// status ([GameStatus.won] or [GameStatus.lost]).
  void resume() => _setPaused(false);

  void _setPaused(bool paused) {
    if (!_state.canPause) {
      return;
    }
    final running = _runningGame;
    if (running == null || _state.isLoading) {
      if (!_isStarting) {
        return;
      }
      _pauseRequested = paused;
      _setState(_state.copyWith(isPaused: paused));
      return;
    }
    _pauseRequested = false;
    if (paused) {
      running.engine.pause();
    } else {
      running.engine.resume();
    }
    _setState(
      _state.copyWith(
        isPaused: paused,
        canUndo: running.undoable?.canUndo ?? false,
        canRedo: running.undoable?.canRedo ?? false,
        elapsed: running.timed?.elapsed(),
      ),
    );
  }

  /// Releases the transient resolution lock (`isResolving`) after the UI
  /// completes its post-turn feedback window (`UC-004 A2`).
  void completeResolution() {
    if (!_state.isResolving) {
      return;
    }
    _setState(_state.copyWith(isResolving: false));
  }

  Future<void> _safePlay(IAudioService audioService, SoundCue cue) async {
    try {
      await audioService.play(cue);
    } catch (_) {
      // Audio playback failures must not disrupt gameplay state.
    }
  }

  void _setState(GameViewState<TBoardView> next) {
    if (_state == next) return;
    _state = next;
    for (final listener in List<GameStateListener<TBoardView>>.of(_listeners)) {
      listener(_state);
    }
  }
}
