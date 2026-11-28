/// Port supplying integer seeds for deterministic endless [GameSession]s
/// (`BR-003-4`, `RF-019`).
abstract interface class ISeedGenerator {
  /// Returns the next non-negative integer seed.
  int nextSeed();
}
