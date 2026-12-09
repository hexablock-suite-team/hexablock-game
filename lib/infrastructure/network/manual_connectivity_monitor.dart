import 'dart:async';

import 'package:hexa/application/application.dart';

/// Pure-Dart manual/no-op [IConnectivityMonitor] adapter (`ADR-0001`,
/// `ADR-0012`).
///
/// Requires zero native platform plugins: in production builds without an OS
/// connectivity plugin it acts as a safe idle broadcast stream, while allowing
/// callers or tests to emit connectivity transitions explicitly until a
/// platform adapter is wired behind [IConnectivityMonitor].
final class ManualConnectivityMonitor implements IConnectivityMonitor {
  final StreamController<bool> _controller = StreamController<bool>.broadcast();
  bool _disposed = false;

  @override
  Stream<bool> get onConnectivityChanged => _controller.stream;

  /// Emits an explicit connectivity transition (`true` = online, `false` =
  /// offline). No-ops once [dispose] has been called.
  void emitConnectivity(bool isOnline) {
    if (_disposed || _controller.isClosed) {
      return;
    }
    _controller.add(isOnline);
  }

  /// Convenience helper emitting a connectivity-regained (`true`) transition.
  void emitOnline() => emitConnectivity(true);

  /// Convenience helper emitting a connectivity-lost (`false`) transition.
  void emitOffline() => emitConnectivity(false);

  @override
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    await _controller.close();
  }
}
