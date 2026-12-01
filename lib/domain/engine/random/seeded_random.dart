import '../capabilities/random_seeded.dart';
import 'random_snapshot.dart';
import 'random_source.dart';

/// Pure-Dart 32-bit web-safe Mulberry32 PRNG supporting immutable snapshots.
///
/// Uses 16-bit split multiplication so output is bit-identical on both
/// 64-bit Dart VM and JavaScript (Dart web) targets.
class SeededRandom implements IRandomSource, IRandomSeeded {
  static const int _maxBound = 0x100000000;

  @override
  final int seed;

  int _state;

  SeededRandom(this.seed) : _state = seed & 0xFFFFFFFF;

  @override
  int nextInt(int bound) {
    if (bound <= 0 || bound > _maxBound) {
      throw ArgumentError.value(
        bound,
        'bound',
        'Must be in the range 1..$_maxBound.',
      );
    }
    if (bound == 1) {
      return 0;
    }
    final limit = (_maxBound ~/ bound) * bound;
    while (true) {
      final sample = _nextUint32();
      if (sample < limit) {
        return sample % bound;
      }
    }
  }

  @override
  SeededRandomSnapshot snapshot() => SeededRandomSnapshot(_state);

  @override
  void restore(RandomSnapshot snapshot) {
    if (snapshot is! SeededRandomSnapshot) {
      throw ArgumentError.value(
        snapshot,
        'snapshot',
        'Snapshot was not produced by SeededRandom.',
      );
    }
    _state = snapshot.state;
  }

  int _nextUint32() {
    _state = (_state + 0x6D2B79F5) & 0xFFFFFFFF;
    var t = _state;
    t = _imul32(t ^ (t >>> 15), t | 1);
    final mixed = (t + _imul32(t ^ (t >>> 7), t | 61)) & 0xFFFFFFFF;
    t = (t ^ mixed) & 0xFFFFFFFF;
    return (t ^ (t >>> 14)) & 0xFFFFFFFF;
  }

  static int _imul32(int a, int b) {
    final aHi = (a >>> 16) & 0xFFFF;
    final aLo = a & 0xFFFF;
    final bHi = (b >>> 16) & 0xFFFF;
    final bLo = b & 0xFFFF;
    final low = aLo * bLo;
    final cross = ((aHi * bLo + aLo * bHi) & 0xFFFF) << 16;
    return (low + cross) & 0xFFFFFFFF;
  }
}

/// Immutable value object capturing the internal 32-bit unsigned integer state
/// of a [SeededRandom] instance for deterministic undo and session persistence.
final class SeededRandomSnapshot extends RandomSnapshot {
  static const int maxState = 0xFFFFFFFF;

  final int state;

  SeededRandomSnapshot(this.state) {
    if (state < 0 || state > maxState) {
      throw ArgumentError.value(
        state,
        'state',
        'Must be an unsigned 32-bit integer in 0..0xFFFFFFFF.',
      );
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SeededRandomSnapshot && other.state == state;

  @override
  int get hashCode => state.hashCode;

  @override
  String toString() => 'SeededRandomSnapshot($state)';
}
