import 'package:hexa/application/ports/seed_generator.dart';

/// Deterministic [ISeedGenerator] fake returning a configured sequence of
/// seeds (repeating the last seed once exhausted) for tests.
final class FakeSeedGenerator implements ISeedGenerator {
  final List<int> _seeds;
  int _index = 0;
  int callCount = 0;

  FakeSeedGenerator([Iterable<int> seeds = const <int>[42]])
    : _seeds = List<int>.unmodifiable(seeds) {
    if (_seeds.isEmpty) {
      throw ArgumentError.value(seeds, 'seeds', 'Must provide at least one seed.');
    }
  }

  @override
  int nextSeed() {
    callCount += 1;
    final value = _seeds[_index < _seeds.length ? _index : _seeds.length - 1];
    if (_index < _seeds.length - 1) {
      _index += 1;
    }
    return value;
  }
}
