import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_fit/hexa_fit.dart';
import 'package:test/test.dart';

import '../../_support/harnesses/game_test_harness.dart';
import '../../_support/mothers/hexa_fit_mother.dart';

/// Level lookup that can no longer load any level.
final class _UnloadableLevels implements IUseCase<LevelRef, IGameConfig?> {
  @override
  Future<IGameConfig?> call(LevelRef input) async => null;
}

/// Level position lookup that cannot place any level in the catalog.
final class _UnknownPositions implements IUseCase<LevelRef, LevelPosition?> {
  @override
  Future<LevelPosition?> call(LevelRef input) async => null;
}

Future<void> _rotateMonomino(
  GameTestHarness<PieceId, FitMove, FitState, FitBoardView> harness,
) => harness.submitMove(const FitRotatePiece(pieceId: PieceId(1), steps: 1));

void main() {
  group('GameViewModel (level-based play)', () {
    test(
      'should_expose_level_number_par_and_next_level_when_a_level_is_started',
      () async {
        // Given
        final harness = GameTestHarness.hexaFit(levelCount: 2);

        // When
        final state = await harness.startLevel('fit_1');

        // Then
        final level = state.level!;
        expect(level.levelId, 'fit_1');
        expect(level.order, 1);
        expect(level.parMoves, 3);
        expect(level.parTime, const Duration(seconds: 30));
        expect(level.hasNextLevel, isTrue);
        expect(level.stars, isNull);
        expect(state.elapsed, Duration.zero);
        expect(state.moveCount, 0);
      },
    );

    test(
      'should_not_claim_the_last_level_when_the_catalog_position_is_unknown',
      () async {
        // Given
        final harness = GameTestHarness.hexaFit(
          levelLocator: _UnknownPositions(),
        );

        // When
        final state = await harness.startLevel('fit_1');

        // Then
        expect(state.level!.order, isNull);
        expect(state.level!.hasNextLevel, isFalse);
        expect(state.level!.isLastLevel, isFalse);
        expect(state.level!.parMoves, 3);
      },
    );

    test(
      'should_have_no_next_level_when_the_last_level_is_started',
      () async {
        // Given
        final harness = GameTestHarness.hexaFit(levelCount: 2);

        // When
        final state = await harness.startLevel('fit_2');

        // Then
        expect(state.level!.order, 2);
        expect(state.level!.hasNextLevel, isFalse);
        expect(state.level!.isLastLevel, isTrue);
      },
    );

    test(
      'should_report_elapsed_time_and_flag_it_over_par_when_the_clock_passes_par_time',
      () async {
        // Given
        final harness = GameTestHarness.hexaFit();
        await harness.startLevel('fit_1');

        // When
        harness.advanceClock(const Duration(seconds: 30));
        final atPar = harness.refreshElapsed();
        harness.advanceClock(const Duration(seconds: 12));
        final overPar = harness.refreshElapsed();

        // Then
        expect(atPar.elapsed, const Duration(seconds: 30));
        expect(atPar.level!.isOverParTime(atPar.elapsed), isFalse);
        expect(overPar.elapsed, const Duration(seconds: 42));
        expect(overPar.level!.isOverParTime(overPar.elapsed), isTrue);
      },
    );

    test(
      'should_flag_moves_over_par_when_move_count_exceeds_par_moves',
      () async {
        // Given — Par is 3 moves
        final harness = GameTestHarness.hexaFit();
        await harness.startLevel('fit_1');
        for (var i = 0; i < 3; i++) {
          await _rotateMonomino(harness);
        }
        final atPar = harness.state;

        // When
        await _rotateMonomino(harness);

        // Then
        final overPar = harness.state;
        expect(atPar.moveCount, 3);
        expect(atPar.level!.isOverParMoves(atPar.moveCount), isFalse);
        expect(overPar.moveCount, 4);
        expect(overPar.level!.isOverParMoves(overPar.moveCount), isTrue);
      },
    );

    test(
      'should_award_three_stars_and_a_new_record_when_the_first_win_meets_both_pars',
      () async {
        // Given
        final harness = GameTestHarness.hexaFit();
        await harness.startLevel('fit_1');
        harness.advanceClock(const Duration(seconds: 10));

        // When
        await harness.submitMoves(HexaFitMother.minimalThreeCellSolution);

        // Then
        final state = harness.state;
        expect(state.status, GameStatus.won);
        expect(state.level!.stars, 3);
        expect(state.level!.isNewRecord, isTrue);
        expect(state.moveCount, 2);
        expect(state.elapsed, const Duration(seconds: 10));
      },
    );

    test(
      'should_award_two_stars_when_the_win_meets_par_moves_but_not_par_time',
      () async {
        // Given
        final harness = GameTestHarness.hexaFit();
        await harness.startLevel('fit_1');
        harness.advanceClock(const Duration(seconds: 31));

        // When
        await harness.submitMoves(HexaFitMother.minimalThreeCellSolution);

        // Then
        expect(harness.state.level!.stars, 2);
      },
    );

    test('should_award_one_star_when_the_win_misses_both_pars', () async {
      // Given — 2 rotations + 2 placements = 4 moves against a Par of 3
      final harness = GameTestHarness.hexaFit();
      await harness.startLevel('fit_1');
      await _rotateMonomino(harness);
      await _rotateMonomino(harness);
      harness.advanceClock(const Duration(minutes: 1));

      // When
      await harness.submitMoves(HexaFitMother.minimalThreeCellSolution);

      // Then
      final state = harness.state;
      expect(state.level!.stars, 1);
      expect(state.level!.isOverParMoves(state.moveCount), isTrue);
      expect(state.level!.isOverParTime(state.elapsed), isTrue);
    });

    test(
      'should_restart_clean_without_a_new_record_and_keep_best_stars_when_a_worse_retry_is_won',
      () async {
        // Given — a 3-star win
        final harness = GameTestHarness.hexaFit();
        await harness.startLevel('fit_1');
        await harness.submitMoves(HexaFitMother.minimalThreeCellSolution);

        // When — retry, then win over both pars
        final retried = await harness.playAgain();
        await _rotateMonomino(harness);
        await _rotateMonomino(harness);
        harness.advanceClock(const Duration(minutes: 1));
        await harness.submitMoves(HexaFitMother.minimalThreeCellSolution);

        // Then
        expect(retried.elapsed, Duration.zero);
        expect(retried.moveCount, 0);
        expect(retried.level!.stars, isNull);
        expect(retried.level!.levelId, 'fit_1');
        final state = harness.state;
        expect(state.level!.stars, 1);
        expect(state.level!.isNewRecord, isFalse);
        final record =
            harness.progressRepo.snapshot['hexa_fit']!.levelRecords['fit_1']!;
        expect(record.stars, 3);
      },
    );

    test(
      'should_open_the_following_level_in_a_playable_state_when_next_level_is_chosen_after_a_win',
      () async {
        // Given — level 1 of 3 won after 20 seconds
        final harness = GameTestHarness.hexaFit(levelCount: 3);
        await harness.startLevel('fit_1');
        harness.advanceClock(const Duration(seconds: 20));
        await harness.submitMoves(HexaFitMother.minimalThreeCellSolution);

        // When
        final opened = await harness.startNextLevel();

        // Then
        final state = harness.state;
        expect(opened, isTrue);
        expect(state.status, GameStatus.playing);
        expect(state.level!.levelId, 'fit_2');
        expect(state.level!.order, 2);
        expect(state.level!.hasNextLevel, isTrue);
        expect(state.level!.stars, isNull);
        expect(state.moveCount, 0);
        expect(state.elapsed, Duration.zero);
        expect(state.boardView!.poolPieces, hasLength(2));
      },
    );

    test(
      'should_keep_the_victory_and_report_failure_when_the_next_level_cannot_be_loaded',
      () async {
        // Given
        final harness = GameTestHarness.hexaFit(
          nextLevelLookup: _UnloadableLevels(),
        );
        await harness.startLevel('fit_1');
        await harness.submitMoves(HexaFitMother.minimalThreeCellSolution);
        final victory = harness.state;

        // When
        final opened = await harness.startNextLevel();

        // Then
        expect(opened, isFalse);
        expect(harness.state, victory);
      },
    );

    test(
      'should_not_open_anything_when_the_last_level_is_won',
      () async {
        // Given
        final harness = GameTestHarness.hexaFit(levelCount: 2);
        await harness.startLevel('fit_2');
        await harness.submitMoves(HexaFitMother.minimalThreeCellSolution);
        final victory = harness.state;

        // When
        final opened = await harness.startNextLevel();

        // Then
        expect(opened, isFalse);
        expect(harness.state, victory);
      },
    );
  });
}
