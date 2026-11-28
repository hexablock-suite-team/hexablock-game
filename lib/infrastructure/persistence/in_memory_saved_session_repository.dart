import 'package:hexa/application/ports/saved_session_repository.dart';
import 'package:hexa/domain/domain.dart';

/// In-memory [ISavedSessionRepository] storing typed [SavedSession] snapshots
/// keyed by `gameId` until persistent session storage is wired (`UC-003 A1`).
final class InMemorySavedSessionRepository implements ISavedSessionRepository {
  final Map<String, SavedSession<Object?>> _store;

  InMemorySavedSessionRepository({
    Map<String, SavedSession<Object?>>? initial,
  }) : _store = Map<String, SavedSession<Object?>>.of(
         initial ?? const <String, SavedSession<Object?>>{},
       );

  @override
  Future<SavedSession<TState>?> load<TState>(String gameId) async {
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
  Future<bool> hasSavedSession(String gameId) async =>
      _store.containsKey(gameId);

  @override
  Future<void> save<TState>(SavedSession<TState> savedSession) async {
    _store[savedSession.gameId] = savedSession;
  }

  @override
  Future<void> delete(String gameId) async {
    _store.remove(gameId);
  }
}
