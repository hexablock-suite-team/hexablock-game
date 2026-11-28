import '../core/domain_event.dart';

/// Observer notified synchronously of domain events published by the engine.
abstract interface class IGameObserver {
  void onEvent(IDomainEvent event);
}
