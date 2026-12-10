import 'dart:async';

import 'package:hexa/application/application.dart';

/// Deterministic pure-Dart in-memory [IConnectivityMonitor] fake for
/// application and widget tests (`ADR-0004`, `ADR-0012`).
final class FakeConnectivityMonitor implements IConnectivityMonitor {
  final StreamController<bool> _controller = StreamController<bool>.broadcast();
  bool disposed = false;

  @override
  Stream<bool> get onConnectivityChanged => _controller.stream;

  /// Whether at least one listener is currently subscribed.
  bool get hasListener => _controller.hasListener;

  /// Emits an online (`true`) connectivity event.
  void emitOnline() => emit(true);

  /// Emits an offline (`false`) connectivity event.
  void emitOffline() => emit(false);

  /// Emits [isOnline] if this fake has not been disposed.
  void emit(bool isOnline) {
    if (disposed || _controller.isClosed) {
      return;
    }
    _controller.add(isOnline);
  }

  @override
  Future<void> dispose() async {
    if (disposed) {
      return;
    }
    disposed = true;
    await _controller.close();
  }
}
