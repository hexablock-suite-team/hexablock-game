import 'package:hexa/domain/domain.dart';

/// Machine-readable non-blocking persistence warning codes exposed by
/// [GameViewState] for localization in the UI layer (`BR-G2`).
abstract final class GameWarningCodes {
  static const String progressLoadFailed = 'persistence.progress_load_failed';
  static const String progressSaveFailed = 'persistence.progress_save_failed';
  static const String sessionSaveFailed = 'persistence.session_save_failed';
}

/// Machine-readable error codes exposed by [GameViewState] for localization in
/// the UI layer (`UC-004 E1`, `BR-G2`).
abstract final class GameErrorCodes {
  static const String unexpectedTurnError = 'turn.unexpected_error';
}

const Object _sentinel = Object();

/// Variant-agnostic immutable state exposed by [GameViewModel] (`ADR-0003`,
/// `ADR-0008`).
final class GameViewState<TBoardView> {
  final String gameId;
  final int score;
  final int bestScore;
  final bool isNewBest;
  final int moveCount;
  final GameStatus status;
  final bool isLoading;
  final bool isResolving;
  final bool isPaused;
  final TBoardView? boardView;
  final Rejection? lastRejection;
  final List<IDomainEvent> lastEvents;
  final String? errorCode;
  final String? persistenceWarningCode;
  final bool supportsUndo;
  final bool canUndo;
  final bool canRedo;
  final Duration? elapsed;

  GameViewState({
    required this.gameId,
    this.score = 0,
    this.bestScore = 0,
    this.isNewBest = false,
    this.moveCount = 0,
    this.status = GameStatus.playing,
    this.isLoading = false,
    this.isResolving = false,
    this.isPaused = false,
    this.boardView,
    this.lastRejection,
    Iterable<IDomainEvent> lastEvents = const <IDomainEvent>[],
    this.errorCode,
    this.persistenceWarningCode,
    this.supportsUndo = false,
    this.canUndo = false,
    this.canRedo = false,
    this.elapsed,
  }) : lastEvents = List<IDomainEvent>.unmodifiable(lastEvents);

  factory GameViewState.initial(String gameId) =>
      GameViewState<TBoardView>(gameId: gameId, isLoading: true);

  /// Whether the session is currently in an active playing status and may be
  /// paused (including while initial loading is still in flight), returning
  /// `false` for terminal [GameStatus.won] and [GameStatus.lost] states.
  bool get canPause => status == GameStatus.playing;

  GameViewState<TBoardView> copyWith({
    String? gameId,
    int? score,
    int? bestScore,
    bool? isNewBest,
    int? moveCount,
    GameStatus? status,
    bool? isLoading,
    bool? isResolving,
    bool? isPaused,
    Object? boardView = _sentinel,
    Object? lastRejection = _sentinel,
    Iterable<IDomainEvent>? lastEvents,
    Object? errorCode = _sentinel,
    Object? persistenceWarningCode = _sentinel,
    bool? supportsUndo,
    bool? canUndo,
    bool? canRedo,
    Object? elapsed = _sentinel,
  }) => GameViewState<TBoardView>(
    gameId: gameId ?? this.gameId,
    score: score ?? this.score,
    bestScore: bestScore ?? this.bestScore,
    isNewBest: isNewBest ?? this.isNewBest,
    moveCount: moveCount ?? this.moveCount,
    status: status ?? this.status,
    isLoading: isLoading ?? this.isLoading,
    isResolving: isResolving ?? this.isResolving,
    isPaused: isPaused ?? this.isPaused,
    boardView: identical(boardView, _sentinel)
        ? this.boardView
        : boardView as TBoardView?,
    lastRejection: identical(lastRejection, _sentinel)
        ? this.lastRejection
        : lastRejection as Rejection?,
    lastEvents: lastEvents ?? this.lastEvents,
    errorCode: identical(errorCode, _sentinel)
        ? this.errorCode
        : errorCode as String?,
    persistenceWarningCode: identical(persistenceWarningCode, _sentinel)
        ? this.persistenceWarningCode
        : persistenceWarningCode as String?,
    supportsUndo: supportsUndo ?? this.supportsUndo,
    canUndo: canUndo ?? this.canUndo,
    canRedo: canRedo ?? this.canRedo,
    elapsed: identical(elapsed, _sentinel) ? this.elapsed : elapsed as Duration?,
  );

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! GameViewState<TBoardView>) return false;
    if (other.gameId != gameId ||
        other.score != score ||
        other.bestScore != bestScore ||
        other.isNewBest != isNewBest ||
        other.moveCount != moveCount ||
        other.status != status ||
        other.isLoading != isLoading ||
        other.isResolving != isResolving ||
        other.isPaused != isPaused ||
        other.boardView != boardView ||
        other.lastRejection != lastRejection ||
        other.errorCode != errorCode ||
        other.persistenceWarningCode != persistenceWarningCode ||
        other.supportsUndo != supportsUndo ||
        other.canUndo != canUndo ||
        other.canRedo != canRedo ||
        other.elapsed != elapsed) {
      return false;
    }
    if (other.lastEvents.length != lastEvents.length) return false;
    for (var i = 0; i < lastEvents.length; i++) {
      if (other.lastEvents[i] != lastEvents[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    gameId,
    score,
    bestScore,
    isNewBest,
    moveCount,
    status,
    isLoading,
    isResolving,
    isPaused,
    boardView,
    lastRejection,
    Object.hashAll(lastEvents),
    errorCode,
    persistenceWarningCode,
    supportsUndo,
    canUndo,
    canRedo,
    elapsed,
  );

  @override
  String toString() =>
      'GameViewState(gameId: $gameId, score: $score, bestScore: $bestScore, '
      'moveCount: $moveCount, status: $status, isLoading: $isLoading, '
      'isResolving: $isResolving, isPaused: $isPaused)';
}
