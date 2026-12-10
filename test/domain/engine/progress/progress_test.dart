import 'package:hexa/domain/engine/core/game_status.dart';
import 'package:hexa/domain/engine/core/score.dart';
import 'package:hexa/domain/engine/progress/game_result.dart';
import 'package:hexa/domain/engine/progress/high_score_progress.dart';
import 'package:hexa/domain/engine/progress/level_stars_progress.dart';
import 'package:hexa/domain/engine/progress/star_rule.dart';
import 'package:test/test.dart';

import '../../../_support/mothers/progress_mother.dart';

final class _MovesStarRule implements IStarRule {
  const _MovesStarRule();

  @override
  int calculateStars(GameResult result) {
    if (result.moveCount <= 5) return 3;
    if (result.moveCount <= 10) return 2;
    return 1;
  }
}

void main() {
  group('Progress', () {
    test('should_merge_monotonically_without_degrading_records_when_merging_progress', () {
      // Given
      final local = ProgressMother.withLevels(
        gameId: 'hexa_fit',
        bestScore: 500,
        levelRecords: {
          'lvl_1': ProgressMother.levelRecord(
            stars: 2,
            bestScore: 200,
            bestMoves: 8,
            bestElapsed: const Duration(seconds: 40),
          ),
          'lvl_2': ProgressMother.levelRecord(
            stars: 1,
            bestScore: 100,
            bestMoves: 12,
            bestElapsed: const Duration(seconds: 60),
          ),
        },
      );
      final remote = ProgressMother.withLevels(
        gameId: 'hexa_fit',
        bestScore: 300,
        levelRecords: {
          'lvl_1': ProgressMother.levelRecord(
            stars: 3,
            bestScore: 180,
            bestMoves: 9,
            bestElapsed: const Duration(seconds: 30),
          ),
          'lvl_3': ProgressMother.levelRecord(
            stars: 3,
            bestScore: 400,
            bestMoves: 4,
            bestElapsed: const Duration(seconds: 15),
          ),
        },
      );

      // When
      final merged = local.merge(remote);

      // Then
      expect(merged.gameId, equals('hexa_fit'));
      expect(merged.bestScore, equals(500));
      expect(merged.levelRecords.keys, unorderedEquals(['lvl_1', 'lvl_2', 'lvl_3']));
      expect(
        merged.levelRecords['lvl_1'],
        equals(
          ProgressMother.levelRecord(
            stars: 3,
            bestScore: 200,
            bestMoves: 8,
            bestElapsed: const Duration(seconds: 30),
          ),
        ),
      );
      expect(merged.levelRecords['lvl_2'], equals(local.levelRecords['lvl_2']));
      expect(merged.levelRecords['lvl_3'], equals(remote.levelRecords['lvl_3']));
    });

    test('should_throw_argument_error_when_merging_progress_for_different_game_ids', () {
      // Given
      final a = ProgressMother.empty(gameId: 'hexa_lines');
      final b = ProgressMother.empty(gameId: 'hexa_merge');

      // When / Then
      expect(() => a.merge(b), throwsArgumentError);
    });
  });

  group('HighScoreProgress', () {
    test('should_keep_maximum_best_score_when_updating_from_game_results', () {
      // Given
      const model = HighScoreProgress();
      final initial = ProgressMother.highScore(
        gameId: 'hexa_lines',
        bestScore: 1000,
      );

      // When
      final afterLower = model.update(
        initial,
        const GameResult(
          score: Score(600),
          status: GameStatus.lost,
          moveCount: 15,
          elapsed: Duration(seconds: 90),
        ),
      );
      final afterHigher = model.update(
        afterLower,
        const GameResult(
          score: Score(1500),
          status: GameStatus.lost,
          moveCount: 25,
          elapsed: Duration(seconds: 120),
        ),
      );

      // Then
      expect(afterLower.bestScore, equals(1000));
      expect(afterHigher.bestScore, equals(1500));
    });
  });

  group('LevelStarsProgress', () {
    test('should_ignore_non_winning_results_when_updating_level_progress', () {
      // Given
      const model = LevelStarsProgress(starRule: _MovesStarRule());
      final initial = ProgressMother.empty(gameId: 'hexa_fit');

      // When
      final updated = model.update(
        initial,
        const GameResult(
          score: Score(500),
          status: GameStatus.lost,
          moveCount: 4,
          elapsed: Duration(seconds: 10),
          levelId: 'lvl_1',
        ),
      );

      // Then
      expect(updated, equals(initial));
      expect(updated.levelRecords, isEmpty);
    });

    test('should_update_level_record_monotonically_when_level_is_won_multiple_times', () {
      // Given
      const model = LevelStarsProgress(starRule: _MovesStarRule());
      final initial = ProgressMother.empty(gameId: 'hexa_fit');

      // When — first win: 2 stars, 8 moves, 45s, score 300
      final afterFirstWin = model.update(
        initial,
        const GameResult(
          score: Score(300),
          status: GameStatus.won,
          moveCount: 8,
          elapsed: Duration(seconds: 45),
          levelId: 'lvl_1',
        ),
      );

      // When — second win: 3 stars, 5 moves, slower 50s, lower score 250
      final afterSecondWin = model.update(
        afterFirstWin,
        const GameResult(
          score: Score(250),
          status: GameStatus.won,
          moveCount: 5,
          elapsed: Duration(seconds: 50),
          levelId: 'lvl_1',
        ),
      );

      // Then
      expect(
        afterSecondWin.levelRecords['lvl_1'],
        equals(
          ProgressMother.levelRecord(
            stars: 3,
            bestScore: 300,
            bestMoves: 5,
            bestElapsed: const Duration(seconds: 45),
          ),
        ),
      );
      expect(afterSecondWin.bestScore, equals(300));
    });
  });
}
