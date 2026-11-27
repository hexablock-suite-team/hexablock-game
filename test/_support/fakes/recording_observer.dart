import 'package:hexa/domain/engine/core/domain_event.dart';
import 'package:hexa/domain/engine/events/game_observer.dart';

/// Hand-written observer fake that records all received domain events in order.
class RecordingObserver implements IGameObserver {
  final List<IDomainEvent> events = [];
  final void Function(IDomainEvent event)? onReceived;

  RecordingObserver({this.onReceived});

  @override
  void onEvent(IDomainEvent event) {
    events.add(event);
    onReceived?.call(event);
  }

  void clear() => events.clear();
}
