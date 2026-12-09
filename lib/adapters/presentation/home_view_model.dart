import 'package:hexa/application/application.dart';

import 'home_view_state.dart';

/// Listener callback invoked whenever [HomeViewModel.state] changes.
typedef HomeStateListener = void Function(HomeViewState state);

/// Flutter-free ViewModel driving the Home screen (`ADR-0003`, `ADR-0008`).
final class HomeViewModel {
  final LoadHomeUseCase _loadHomeUseCase;
  final List<HomeStateListener> _listeners = <HomeStateListener>[];
  HomeViewState _state = HomeViewState.initial();
  int _loadEpoch = 0;

  HomeViewModel({required this._loadHomeUseCase});

  HomeViewState get state => _state;

  void addListener(HomeStateListener listener) {
    _listeners.add(listener);
  }

  void removeListener(HomeStateListener listener) {
    _listeners.remove(listener);
  }

  void dispose() {
    _listeners.clear();
  }

  /// Loads registered variants and local progress summaries into [state].
  ///
  /// Guards against stale responses when concurrent loads overlap (e.g. during
  /// startup **AuthSession** restoration or **Profile** switches).
  Future<HomeViewState> load() async {
    final epoch = ++_loadEpoch;
    _setState(_state.copyWith(isLoading: true));
    final summary = await _loadHomeUseCase(const NoParams());
    if (epoch != _loadEpoch) {
      return _state;
    }
    final nextState = HomeViewState(
      variants: summary.variants.map(
        (item) => VariantSummaryView(
          gameId: item.gameId,
          mode: item.mode,
          bestScore: item.bestScore,
          hasRecord: item.hasRecord,
          hasSavedSession: item.hasSavedSession,
          levelProgress: item.levelProgress,
        ),
      ),
      isLoading: false,
      progressLoadFailed: summary.progressLoadFailed,
    );
    _setState(nextState);
    return _state;
  }

  /// Resolves a currently loaded variant for selection without mutating stored
  /// progress (`BR-001-2`). Returns `null` if [gameId] is not loaded.
  VariantSummaryView? selectVariant(String gameId) {
    for (final variant in _state.variants) {
      if (variant.gameId == gameId) {
        return variant;
      }
    }
    return null;
  }

  void _setState(HomeViewState next) {
    if (_state == next) return;
    _state = next;
    for (final listener in List<HomeStateListener>.of(_listeners)) {
      listener(_state);
    }
  }
}
