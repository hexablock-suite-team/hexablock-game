import 'package:hexa/domain/domain.dart';

/// Production monotonic [IClock] backed by a running [Stopwatch], so timed
/// variants measure play time without reading wall-clock time in `domain/`
/// (ADR-0006).
final class StopwatchClock implements IClock {
  final Stopwatch _stopwatch = Stopwatch()..start();

  @override
  Duration now() => _stopwatch.elapsed;
}
