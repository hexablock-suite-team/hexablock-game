import 'dart:math' as math;

import 'game_result.dart';
import 'progress.dart';
import 'progress_model.dart';

/// Progress model for endless variants that monotonically retains the best score.
final class HighScoreProgress implements IProgressModel {
  const HighScoreProgress();

  @override
  Progress update(Progress current, GameResult result) => Progress(
    gameId: current.gameId,
    bestScore: math.max(current.bestScore, result.score.value),
    levelRecords: current.levelRecords,
  );
}
