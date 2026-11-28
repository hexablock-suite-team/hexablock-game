import 'package:hexa/domain/engine/capabilities/clock.dart';

/// Deterministic manual clock for testing [TimedEngine] without wall-clock time.
class FakeClock implements IClock {
  Duration _current;

  FakeClock([this._current = Duration.zero]);

  void advance(Duration delta) {
    _current += delta;
  }

  @override
  Duration now() => _current;
}
