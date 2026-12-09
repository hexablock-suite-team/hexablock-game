import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/infrastructure/network/manual_connectivity_monitor.dart';

void main() {
  group('ManualConnectivityMonitor', () {
    test(
      'should_emit_online_and_offline_transitions_to_broadcast_listeners_when_reported',
      () async {
        // Given
        final monitor = ManualConnectivityMonitor();
        final IConnectivityMonitor port = monitor;
        final eventsA = <bool>[];
        final eventsB = <bool>[];
        final subA = port.onConnectivityChanged.listen(eventsA.add);
        final subB = port.onConnectivityChanged.listen(eventsB.add);

        // When
        monitor.emitOffline();
        monitor.emitOnline();
        monitor.emitConnectivity(false);
        await Future<void>.delayed(Duration.zero);

        // Then
        expect(eventsA, equals(const <bool>[false, true, false]));
        expect(eventsB, equals(const <bool>[false, true, false]));

        await subA.cancel();
        await subB.cancel();
        await port.dispose();
      },
    );

    test(
      'should_ignore_emissions_and_close_cleanly_when_disposed',
      () async {
        // Given
        final monitor = ManualConnectivityMonitor();
        final received = <bool>[];
        var streamClosed = false;
        final sub = monitor.onConnectivityChanged.listen(
          received.add,
          onDone: () => streamClosed = true,
        );

        // When
        await monitor.dispose();
        monitor.emitOnline();
        monitor.emitOffline();
        await monitor.dispose();
        await Future<void>.delayed(Duration.zero);

        // Then
        expect(received, isEmpty);
        expect(streamClosed, isTrue);

        await sub.cancel();
      },
    );
  });
}
