import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';

/// Immutable state exposed by [LevelListViewModel] (`ADR-0003`).
final class LevelListViewState {
  final List<LevelListItem> levels;
  final LevelProgressSummary summary;
  final bool isLoading;
  final bool progressLoadFailed;
  final bool catalogLoadFailed;

  LevelListViewState({
    Iterable<LevelListItem> levels = const <LevelListItem>[],
    this.summary = const LevelProgressSummary(
      completedCount: 0,
      levelCount: 0,
      earnedStars: 0,
    ),
    this.isLoading = false,
    this.progressLoadFailed = false,
    this.catalogLoadFailed = false,
  }) : levels = List<LevelListItem>.unmodifiable(levels);

  factory LevelListViewState.initial() => LevelListViewState(isLoading: true);

  int get completedCount => summary.completedCount;
  int get levelCount => summary.levelCount;
  int get earnedStars => summary.earnedStars;
  int get maxStars => summary.maxStars;
}

/// Result of selecting a **Level** in the level list.
sealed class LevelSelection {
  const LevelSelection();
}

/// The level is playable; [config] starts a session for it.
final class PlayableLevel extends LevelSelection {
  final String levelId;
  final IGameConfig config;

  const PlayableLevel({required this.levelId, required this.config});
}

/// The level is locked until the level numbered [requiredOrder] is completed
/// (`AC-002-3`); no game starts.
final class LockedLevel extends LevelSelection {
  final int requiredOrder;

  const LockedLevel({required this.requiredOrder});
}

/// The level is not in the loaded list or its config could not be loaded.
final class UnavailableLevel extends LevelSelection {
  const UnavailableLevel();
}

/// Listener callback invoked whenever [LevelListViewModel.state] changes.
typedef LevelListStateListener = void Function(LevelListViewState state);

/// Flutter-free ViewModel driving the generic level list screen of any
/// `GameMode.levels` variant (`UC-002`, `ADR-0003`, `ADR-0011`).
final class LevelListViewModel {
  final String gameId;
  final LoadLevelListUseCase _loadLevelList;
  final FindLevelUseCase _findLevel;
  final List<LevelListStateListener> _listeners = <LevelListStateListener>[];
  LevelListViewState _state = LevelListViewState.initial();

  LevelListViewModel({
    required this.gameId,
    required this._loadLevelList,
    required this._findLevel,
  });

  LevelListViewState get state => _state;

  void addListener(LevelListStateListener listener) {
    _listeners.add(listener);
  }

  void removeListener(LevelListStateListener listener) {
    _listeners.remove(listener);
  }

  void dispose() {
    _listeners.clear();
  }

  /// Loads the catalog of [gameId] with each level's derived status.
  Future<LevelListViewState> load() async {
    final list = await _loadLevelList(gameId);
    _setState(
      LevelListViewState(
        levels: list.levels,
        summary: list.summary,
        progressLoadFailed: list.progressLoadFailed,
        catalogLoadFailed: list.catalogLoadFailed,
      ),
    );
    return _state;
  }

  /// Resolves a tap on [levelId]: a locked level names the level to complete
  /// first and starts nothing; an available or completed level yields its
  /// config.
  Future<LevelSelection> selectLevel(String levelId) async {
    final levels = _state.levels;
    final index = levels.indexWhere((level) => level.levelId == levelId);
    if (index < 0) return const UnavailableLevel();
    if (levels[index].status == LevelStatus.locked) {
      return LockedLevel(requiredOrder: levels[index - 1].order);
    }
    final config = await _findLevel((gameId: gameId, levelId: levelId));
    return config == null
        ? const UnavailableLevel()
        : PlayableLevel(levelId: levelId, config: config);
  }

  void _setState(LevelListViewState next) {
    _state = next;
    for (final listener in List<LevelListStateListener>.of(_listeners)) {
      listener(_state);
    }
  }
}
