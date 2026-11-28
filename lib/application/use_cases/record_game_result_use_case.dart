import 'package:hexa/domain/domain.dart';

import '../ports/progress_repository.dart';
import 'use_case.dart';

/// Input parameters for [RecordGameResultUseCase] (`UC-004`, `BR-G3`).
final class RecordGameResultInput {
  final String gameId;
  final IProgressModel progressModel;
  final Score score;
  final GameStatus status;
  final int moveCount;
  final Duration elapsed;
  final String? levelId;

  const RecordGameResultInput({
    required this.gameId,
    required this.progressModel,
    required this.score,
    required this.status,
    required this.moveCount,
    this.elapsed = Duration.zero,
    this.levelId,
  });
}

/// Result returned by [RecordGameResultUseCase] containing the updated
/// monotonic [Progress] and whether a new best score was achieved (`BR-G3`).
final class RecordGameResultOutput {
  final Progress progress;
  final bool isNewBest;

  const RecordGameResultOutput({
    required this.progress,
    required this.isNewBest,
  });
}

/// Single-responsibility use case recording terminal [Progress] monotonically
/// via the variant's [IProgressModel] and [IProgressRepository] (`BR-G3`,
/// `ADR-0008`).
final class RecordGameResultUseCase
    implements IUseCase<RecordGameResultInput, RecordGameResultOutput> {
  final IProgressRepository _progressRepository;

  const RecordGameResultUseCase({
    required this._progressRepository,
  });

  @override
  Future<RecordGameResultOutput> call(RecordGameResultInput input) async {
    final existing =
        (await _progressRepository.get(input.gameId)) ??
        Progress.empty(input.gameId);

    final result = GameResult(
      score: input.score,
      status: input.status,
      moveCount: input.moveCount,
      elapsed: input.elapsed,
      levelId: input.levelId,
    );

    final modelUpdated = input.progressModel.update(existing, result);
    final updated = existing.merge(modelUpdated);

    await _progressRepository.save(updated);

    return RecordGameResultOutput(
      progress: updated,
      isNewBest: updated.bestScore > existing.bestScore,
    );
  }
}
