import 'dart:math' as math;

import '../core/game_status.dart';
import 'game_result.dart';
import 'level_record.dart';
import 'progress.dart';
import 'progress_model.dart';
import 'star_rule.dart';

/// Progress model for level-based variants updating per-level records only on
/// victory while preserving best stars, highest score, fewest moves, and
/// shortest elapsed time.
final class LevelStarsProgress implements IProgressModel {
  final IStarRule starRule;

  const LevelStarsProgress({required this.starRule});

  @override
  Progress update(Progress current, GameResult result) {
    final levelId = result.levelId;
    if (result.status != GameStatus.won || levelId == null) {
      return current;
    }

    final stars = starRule.calculateStars(result);
    if (stars < 0) {
      throw StateError('Star rule returned negative stars ($stars).');
    }

    final candidate = LevelRecord(
      stars: stars,
      bestScore: result.score.value,
      bestMoves: result.moveCount,
      bestElapsed: result.elapsed,
    );

    final updatedRecords = Map<String, LevelRecord>.of(current.levelRecords);
    final existing = updatedRecords[levelId];
    updatedRecords[levelId] =
        existing == null ? candidate : existing.merge(candidate);

    return Progress(
      gameId: current.gameId,
      bestScore: math.max(current.bestScore, result.score.value),
      levelRecords: updatedRecords,
    );
  }
}
