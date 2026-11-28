import '../core/domain_event.dart';
import 'game_observer.dart';

/// Publisher port managing [IGameObserver] subscriptions and event dispatch.
abstract interface class IEventPublisher {
  void publish(List<IDomainEvent> events);

  void subscribe(IGameObserver observer);

  void unsubscribe(IGameObserver observer);
}

/// Default pure-Dart [IEventPublisher] iterating over a snapshot copy of
/// subscribers so observers can safely subscribe or unsubscribe during dispatch.
class EventPublisher implements IEventPublisher {
  final List<IGameObserver> _observers = [];

  @override
  void subscribe(IGameObserver observer) {
    if (!_observers.contains(observer)) {
      _observers.add(observer);
    }
  }

  @override
  void unsubscribe(IGameObserver observer) {
    _observers.remove(observer);
  }

  @override
  void publish(List<IDomainEvent> events) {
    if (events.isEmpty || _observers.isEmpty) {
      return;
    }
    for (final event in events) {
      final snapshot = List<IGameObserver>.of(_observers);
      for (final observer in snapshot) {
        if (_observers.contains(observer)) {
          observer.onEvent(event);
        }
      }
    }
  }
}
