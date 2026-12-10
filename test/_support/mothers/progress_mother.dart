import 'package:hexa/domain/domain.dart';

/// Pure-Dart Object Mother for [Progress] and [LevelRecord] aggregates
/// (`ADR-0004`).
///
/// Centralizes aggregate construction so schema evolutions (e.g. timestamps or
/// metadata) update one mother instead of cascading across test suites.
final class ProgressMother {
  const ProgressMother._();

  static Progress empty({String gameId = 'hexa_lines'}) =>
      Progress.empty(gameId);

  static Progress highScore({
    String gameId = 'hexa_lines',
    int bestScore = 1000,
  }) => Progress.highScore(gameId, bestScore);

  static LevelRecord levelRecord({
    int stars = 3,
    int bestScore = 100,
    int bestMoves = 5,
    Duration bestElapsed = const Duration(seconds: 20),
  }) => LevelRecord(
    stars: stars,
    bestScore: bestScore,
    bestMoves: bestMoves,
    bestElapsed: bestElapsed,
  );

  static Progress withLevels({
    String gameId = 'hexa_fit',
    int bestScore = 0,
    Map<String, LevelRecord> levelRecords = const <String, LevelRecord>{},
  }) => Progress(
    gameId: gameId,
    bestScore: bestScore,
    levelRecords: levelRecords,
  );
}
