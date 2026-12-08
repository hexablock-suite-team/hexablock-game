import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';

/// Volatile multi-**Profile** in-memory [ISavedSessionRepository] storing typed
/// [SavedSession] snapshots keyed by `(profileId, gameId)` (`UC-003 A1`,
/// `ADR-0001`, `ADR-0012`).
final class InMemorySavedSessionRepository implements ISavedSessionRepository {
  final Map<String, Map<String, SavedSession<Object?>>> _byProfile =
      <String, Map<String, SavedSession<Object?>>>{};
  final String Function() _activeProfileId;

  InMemorySavedSessionRepository({
    Map<String, SavedSession<Object?>>? initial,
    Map<String, Map<String, SavedSession<Object?>>>? initialByProfile,
    String Function()? activeProfileId,
  }) : _activeProfileId = activeProfileId ?? _defaultProfileId {
    if (initial != null && initial.isNotEmpty) {
      _byProfile[ProfileIds.guest] = Map<String, SavedSession<Object?>>.of(
        initial,
      );
    }
    if (initialByProfile != null) {
      for (final entry in initialByProfile.entries) {
        _byProfile[entry.key] = Map<String, SavedSession<Object?>>.of(
          entry.value,
        );
      }
    }
  }

  static String _defaultProfileId() => ProfileIds.guest;

  @override
  Future<SavedSession<TState>?> load<TState>(String gameId) async {
    final stored = _byProfile[_activeProfileId()]?[gameId];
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
      _byProfile[_activeProfileId()]?.containsKey(gameId) ?? false;

  @override
  Future<void> save<TState>(SavedSession<TState> savedSession) async {
    _byProfile
        .putIfAbsent(
          _activeProfileId(),
          () => <String, SavedSession<Object?>>{},
        )[savedSession.gameId] = savedSession;
  }

  @override
  Future<void> delete(String gameId) async {
    _byProfile[_activeProfileId()]?.remove(gameId);
  }
}
