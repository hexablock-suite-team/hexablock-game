import 'package:hexa/domain/domain.dart';

/// Immutable checkpoint of an in-progress [GameSession] paired with its
/// `gameId`, initial deterministic `seed`, and [GameSnapshot] (including
/// [RandomSnapshot]) (`UC-003 A1`).
final class SavedSession<TState> {
  final String gameId;
  final int seed;
  final GameSnapshot<TState> snapshot;

  const SavedSession({
    required this.gameId,
    required this.seed,
    required this.snapshot,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SavedSession<TState> &&
          other.gameId == gameId &&
          other.seed == seed &&
          other.snapshot == snapshot;

  @override
  int get hashCode => Object.hash(gameId, seed, snapshot);

  @override
  String toString() =>
      'SavedSession(gameId: $gameId, seed: $seed, '
      'moveCount: ${snapshot.session.moveCount})';
}

/// Application port for persisting and loading mid-session [SavedSession]s
/// keyed by `gameId` (`UC-003 A1`, `ADR-0008`).
abstract interface class ISavedSessionRepository {
  Future<SavedSession<TState>?> load<TState>(String gameId);

  Future<bool> hasSavedSession(String gameId);

  Future<void> save<TState>(SavedSession<TState> savedSession);

  Future<void> delete(String gameId);
}
