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
  final IVariantPresenter<TState, TBoardView> _presenter;
  final List<GameStateListener<TBoardView>> _listeners =
      <GameStateListener<TBoardView>>[];

  GameViewState<TBoardView> _state;
  RunningGame<TCell, TMove, TState>? _runningGame;

  GameViewModel({
    required String gameId,
    required this._factory,
    required this._startGameUseCase,
    required this._presenter,
  }) : _state = GameViewState<TBoardView>.initial(gameId);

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

  /// Starts a fresh deterministically seeded [GameSession] (`UC-003`) and
  /// projects its initial state into [state].
  Future<GameViewState<TBoardView>> start({
    IGameConfig? config,
    int? seedOverride,
    IClock? clock,
  }) async {
    _setState(
      _state.copyWith(
        isLoading: true,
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

  void _setState(GameViewState<TBoardView> next) {
    if (_state == next) return;
    _state = next;
    for (final listener in List<GameStateListener<TBoardView>>.of(_listeners)) {
      listener(_state);
    }
  }
}
