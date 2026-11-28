import 'dart:math';

import 'package:hexa/application/ports/seed_generator.dart';

/// Production [ISeedGenerator] backed by `dart:math` [Random].
///
/// Lives exclusively in `lib/infrastructure/` so `domain/` and `application/`
/// never invoke `Random()` directly (`ADR-0002`).
final class SystemSeedGenerator implements ISeedGenerator {
  static const int _maxSeedExclusive = 0x7FFFFFFF;
  final Random _random;

  SystemSeedGenerator({Random? random}) : _random = random ?? Random();

  @override
  int nextSeed() => _random.nextInt(_maxSeedExclusive);
}
