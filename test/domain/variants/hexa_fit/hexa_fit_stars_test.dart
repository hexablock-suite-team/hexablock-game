import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_fit/hexa_fit.dart';
import 'package:test/test.dart';

import '../../../_support/fakes/fake_fit_level_catalog.dart';
import '../../../_support/mothers/hexa_fit_mother.dart';
import '../../../_support/mothers/progress_mother.dart';

void main() {
  const levelId = HexaFitMother.defaultLevelId;
  final goals = HexaFitMother.parGoals(
    parMoves: 5,
    parTime: const Duration(seconds: 60),
  );

  IProgressModel progressModel({Map<String, FitLevelGoals>? catalog}) =>
      HexaFitFactory(catalog: FakeFitLevelCatalog(catalog ?? {levelId: goals}))
          .createProgressModel();

  GameResult win({
    required int moves,
    required Duration elapsed,
    int score = 4,
    String id = levelId,
  }) => GameResult(
    score: Score(score),
    status: GameStatus.won,
    moveCount: moves,
    elapsed: elapsed,
    levelId: id,
  );

  int starsAfter(GameResult result, {IProgressModel? model}) =>
      (model ?? progressModel())
          .update(ProgressMother.empty(gameId: 'hexa_fit'), result)
          .levelRecords[result.levelId]!
          .stars;

  group('Hexa Fit — par-based stars', () {
    test(
      'should_award_three_stars_when_both_par_moves_and_par_time_are_met',
      () {
        // Given / When
        final stars = starsAfter(
          win(moves: 5, elapsed: const Duration(seconds: 60)),
        );

        // Then
        expect(stars, equals(3));
      },
    );

    test('should_award_two_stars_when_only_par_moves_is_met', () {
      // Given / When
      final stars = starsAfter(
        win(moves: 4, elapsed: const Duration(seconds: 61)),
      );

      // Then
      expect(stars, equals(2));
    });

    test('should_award_two_stars_when_only_par_time_is_met', () {
      // Given / When
      final stars = starsAfter(
        win(moves: 6, elapsed: const Duration(seconds: 10)),
      );

      // Then
      expect(stars, equals(2));
    });

    test('should_award_one_star_when_neither_par_is_met', () {
      // Given / When
      final stars = starsAfter(
        win(moves: 20, elapsed: const Duration(minutes: 5)),
      );

      // Then
      expect(stars, equals(1));
    });

    test('should_award_one_star_when_level_has_no_goals_in_catalog', () {
      // Given
      final model = progressModel(catalog: const {});

      // When
      final stars = starsAfter(
        win(moves: 1, elapsed: const Duration(seconds: 1)),
        model: model,
      );

      // Then
      expect(stars, equals(1));
    });

    test('should_keep_best_record_when_worse_retry_is_recorded', () {
      // Given
      final model = progressModel();
      final best = model.update(
        ProgressMother.empty(gameId: 'hexa_fit'),
        win(moves: 5, elapsed: const Duration(seconds: 30)),
      );

      // When
      final after = model.update(
        best,
        win(moves: 30, elapsed: const Duration(minutes: 10)),
      );

      // Then
      final record = after.levelRecords[levelId]!;
      expect(record.stars, equals(3));
      expect(record.bestScore, equals(4));
      expect(record.bestMoves, equals(5));
      expect(record.bestElapsed, equals(const Duration(seconds: 30)));
    });
  });
}
