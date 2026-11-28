import '../core/domain_event.dart';
import '../core/score.dart';
import 'scoring_policy.dart';

/// Decorator scaling an inner [IScoringPolicy]'s per-turn delta by either a
/// constant factor or a dynamic function of `(after, events)`.
class BonusMultiplierDecorator<TState> implements IScoringPolicy<TState> {
  final IScoringPolicy<TState> inner;
  final int Function(TState after, List<IDomainEvent> events) multiplierOf;

  BonusMultiplierDecorator({
    required this.inner,
    required int multiplier,
  }) : multiplierOf = ((_, _) => multiplier) {
    if (multiplier < 0) {
      throw ArgumentError.value(
        multiplier,
        'multiplier',
        'Multiplier must be non-negative.',
      );
    }
  }

  BonusMultiplierDecorator.dynamic({
    required this.inner,
    required this.multiplierOf,
  });

  @override
  Score score(TState after, List<IDomainEvent> events) {
    final base = inner.score(after, events);
    final factor = multiplierOf(after, events);
    if (factor < 0) {
      throw StateError('Bonus multiplier must be non-negative (got $factor).');
    }
    return base * factor;
  }
}
