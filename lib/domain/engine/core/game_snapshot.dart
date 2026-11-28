import '../random/random_snapshot.dart';
import 'game_session.dart';

/// Immutable Memento capturing a [GameSession] and optional randomness state
/// for exact undo and redo restoration.
final class GameSnapshot<TState> {
  final GameSession<TState> session;
  final RandomSnapshot? rng;

  const GameSnapshot({required this.session, this.rng});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GameSnapshot<TState> &&
          other.session == session &&
          other.rng == rng;

  @override
  int get hashCode => Object.hash(session, rng);
}
