import 'random_snapshot.dart';

/// Deterministic randomness port supporting state snapshot and restore.
abstract interface class IRandomSource {
  /// Returns a pseudo-random integer in `[0, bound)`.
  int nextInt(int bound);

  /// Captures an immutable snapshot of the current generator state.
  RandomSnapshot snapshot();

  /// Restores the generator to a previously captured [snapshot].
  void restore(RandomSnapshot snapshot);
}
