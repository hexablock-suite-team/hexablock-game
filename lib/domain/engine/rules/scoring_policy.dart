import '../core/domain_event.dart';
import '../core/score.dart';

/// Strategy computing the per-turn [Score] delta from the post-turn state
/// and emitted domain events.
abstract interface class IScoringPolicy<TState> {
  Score score(TState after, List<IDomainEvent> events);
}
