import 'package:hexa/application/ports/saved_session_repository.dart';
import 'package:hexa/domain/domain.dart';

/// Deterministic in-memory [ISavedSessionRepository] fake with optional
/// read/write/delete fault injection and operation counts for unit and widget
/// tests (`ADR-0004`).
final class FakeSavedSessionRepository implements ISavedSessionRepository {
  final Map<String, SavedSession<Object?>> _store;
  Object? readError;
  Object? writeError;
  Object? deleteError;
  int saveCount = 0;
  int deleteCount = 0;

  FakeSavedSessionRepository({
    Map<String, SavedSession<Object?>>? initial,
    this.readError,
    this.writeError,
    this.deleteError,
  }) : _store = Map<String, SavedSession<Object?>>.of(
         initial ?? const <String, SavedSession<Object?>>{},
       );

  Map<String, SavedSession<Object?>> get snapshot =>
      Map<String, SavedSession<Object?>>.unmodifiable(_store);

  /// Seeds an initial [savedSession] without incrementing [saveCount].
  void seed(SavedSession<Object?> savedSession) {
    _store[savedSession.gameId] = savedSession;
  }

  @override
  Future<SavedSession<TState>?> load<TState>(String gameId) async {
    if (readError != null) {
      throw readError!;
    }
    final stored = _store[gameId];
    if (stored == null) return null;
    if (stored is SavedSession<TState>) {
      return stored;
    }
    final state = stored.snapshot.session.state;
    if (state is TState) {
      return SavedSession<TState>(
        gameId: stored.gameId,
        seed: stored.seed,
        snapshot: GameSnapshot<TState>(
          session: GameSession<TState>(
            state: state,
            score: stored.snapshot.session.score,
            status: stored.snapshot.session.status,
            moveCount: stored.snapshot.session.moveCount,
          ),
          rng: stored.snapshot.rng,
        ),
      );
    }
    return null;
  }

  @override
  Future<bool> hasSavedSession(String gameId) async {
    if (readError != null) {
      throw readError!;
    }
    return _store.containsKey(gameId);
  }

  @override
  Future<void> save<TState>(SavedSession<TState> savedSession) async {
    if (writeError != null) {
      throw writeError!;
    }
    saveCount += 1;
    _store[savedSession.gameId] = savedSession;
  }

  @override
  Future<void> delete(String gameId) async {
    if (deleteError != null) {
      throw deleteError!;
    }
    deleteCount += 1;
    _store.remove(gameId);
  }
}
