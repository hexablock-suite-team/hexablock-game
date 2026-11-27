/// Pure-Dart monotonic clock port injected into [TimedEngine] (ADR-0006).
abstract interface class IClock {
  /// Returns the current monotonic elapsed reading.
  Duration now();
}
