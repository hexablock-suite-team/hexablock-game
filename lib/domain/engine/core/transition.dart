import 'domain_event.dart';

/// Atomic state change together with the domain events it produced.
final class Transition<TState> {
  final TState state;
  final List<IDomainEvent> events;

  Transition({
    required this.state,
    Iterable<IDomainEvent> events = const [],
  }) : events = List<IDomainEvent>.unmodifiable(events);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! Transition<TState> ||
        other.state != state ||
        other.events.length != events.length) {
      return false;
    }
    for (var i = 0; i < events.length; i++) {
      if (other.events[i] != events[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(state, Object.hashAll(events));
}
