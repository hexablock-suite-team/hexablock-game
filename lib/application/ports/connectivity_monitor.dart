/// Pure-Dart application port reporting device network connectivity
/// transitions (`UC-016 E1`, `AC-016-3`, `ADR-0001`, `ADR-0012`).
///
/// Kept free of native platform plugins today so a future OS listener
/// (such as `connectivity_plus`) can be plugged in behind this port without
/// modifying application use cases or background sync coordination.
abstract interface class IConnectivityMonitor {
  /// Broadcast stream emitting `true` when connectivity becomes available and
  /// `false` when connectivity is lost.
  Stream<bool> get onConnectivityChanged;

  /// Releases any underlying subscriptions or stream controllers.
  Future<void> dispose();
}
