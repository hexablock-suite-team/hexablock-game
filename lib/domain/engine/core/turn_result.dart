import 'domain_event.dart';
import 'game_session.dart';
import 'rejection.dart';

/// Outcome returned by [IGameEngine.submit] for a single player move.
final class TurnResult<TState> {
  final GameSession<TState> session;
  final List<IDomainEvent> events;
  final Rejection? rejection;

  TurnResult.accepted(this.session, Iterable<IDomainEvent> events)
    : events = List<IDomainEvent>.unmodifiable(events),
      rejection = null;

  TurnResult.rejected(this.session, Rejection this.rejection)
    : events = const [];

  bool get accepted => rejection == null;
}
