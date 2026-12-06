import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_fit/hexa_fit.dart';
import 'package:test/test.dart';

import '../../_support/fakes/fake_cell.dart';
import '../../_support/fakes/fake_move.dart';
import '../../_support/fakes/fake_state.dart';
import '../../_support/harnesses/game_test_harness.dart';

Future<GameViewState<FitBoardView>> _placeDomino(
  GameTestHarness<PieceId, FitMove, FitState, FitBoardView> harness,
) => harness.submitMove(
  const FitPlacePiece(pieceId: PieceId(0), origin: Coord(0, 0)),
);

Future<GameViewState<FitBoardView>> _placeMonomino(
  GameTestHarness<PieceId, FitMove, FitState, FitBoardView> harness,
) => harness.submitMove(
  const FitPlacePiece(pieceId: PieceId(1), origin: Coord(0, 1)),
);

/// Starts a variant-agnostic undoable harness whose presenter signals a
/// resolution feedback window (`isResolving`) after each accepted move.
Future<GameTestHarness<FakeCell, FakeMove, FakeState, ProjectedFakeBoardView>>
_startResolvingUndoableHarness() async {
  final harness = GameTestHarness.fakeProjected(
    gameId: 'fake_resolving_pause',
    undoLimit: 1,
    allowRedo: false,
    resolveOnEvent: true,
    enableSavedSession: true,
    seeds: const [42],
  );
  await harness.start();
  return harness;
}

void main() {
  group('GameViewModel pause (UC-007)', () {
    test(
      'should_freeze_elapsed_time_when_the_clock_advances_while_paused',
      () async {
        // Given
        final harness = GameTestHarness.hexaFit(levelCount: 2);
        await harness.startLevel('fit_1');
        harness.advanceClock(const Duration(seconds: 5));

        // When
        final paused = harness.pause();
        harness.advanceClock(const Duration(seconds: 10));
        final whilePaused = harness.refreshElapsed();

        // Then (AC-007-1)
        expect(paused.isPaused, isTrue);
        expect(whilePaused.elapsed, const Duration(seconds: 5));
      },
    );

    test('should_refuse_moves_and_keep_the_board_when_paused', () async {
      // Given
      final harness = GameTestHarness.hexaFit(levelCount: 2);
      await harness.startLevel('fit_1');
      final paused = harness.pause();

      // When
      final afterMove = await _placeDomino(harness);

      // Then
      expect(afterMove, paused);
      expect(afterMove.moveCount, 0);
      expect(afterMove.boardView, paused.boardView);
    });

    test('should_accept_moves_and_tick_again_when_resumed', () async {
      // Given
      final harness = GameTestHarness.hexaFit(levelCount: 2);
      await harness.startLevel('fit_1');
      harness.pause();
      harness.advanceClock(const Duration(seconds: 10));

      // When
      final resumed = harness.resume();
      harness.advanceClock(const Duration(seconds: 3));
      final afterMove = await _placeDomino(harness);

      // Then
      expect(resumed.isPaused, isFalse);
      expect(afterMove.moveCount, 1);
      expect(afterMove.elapsed, const Duration(seconds: 3));
    });

    test('should_change_nothing_when_pausing_an_already_paused_game', () async {
      // Given
      final harness = GameTestHarness.hexaFit(levelCount: 2);
      await harness.startLevel('fit_1');
      final paused = harness.pause();
      harness.advanceClock(const Duration(seconds: 4));

      // When
      final pausedAgain = harness.pause();
      final resumed = harness.resume();

      // Then (UC-007 A3)
      expect(pausedAgain, paused);
      expect(resumed.isPaused, isFalse);
    });

    test('should_not_pause_when_the_level_is_already_won', () async {
      // Given
      final harness = GameTestHarness.hexaFit(levelCount: 2);
      await harness.startLevel('fit_1');
      await _placeDomino(harness);
      final victory = await _placeMonomino(harness);

      // When
      final afterPause = harness.pause();

      // Then
      expect(victory.status, GameStatus.won);
      expect(afterPause, victory);
    });

    test('should_start_paused_when_pause_is_requested_while_loading', () async {
      // Given
      final harness = GameTestHarness.hexaFit(levelCount: 2);
      final config = await harness.findLevel('fit_1');
      final loading = harness.start(config: config);

      // When
      harness.pause();
      final started = await loading;
      harness.advanceClock(const Duration(seconds: 10));

      // Then
      expect(started.isPaused, isTrue);
      expect(harness.refreshElapsed().elapsed, Duration.zero);
    });

    test(
      'should_complete_the_resolution_then_pause_when_paused_during_the_feedback_window',
      () async {
        // Given
        final harness = await _startResolvingUndoableHarness();
        final afterMove = await harness.submitMove(
          const FakeMove.place(Coord(0, 0), 'A'),
        );

        // When
        final paused = harness.pause();

        // Then (UC-007 A1)
        expect(afterMove.isResolving, isTrue);
        expect(paused.isResolving, isFalse);
        expect(paused.isPaused, isTrue);
        expect(paused.moveCount, afterMove.moveCount);
        expect(paused.score, afterMove.score);
      },
    );

    test(
      'should_stay_paused_without_a_pending_resolution_when_a_move_completes_after_pausing',
      () async {
        // Given
        final harness = await _startResolvingUndoableHarness();
        final inFlight = harness.submitMove(
          const FakeMove.place(Coord(0, 0), 'A'),
        );

        // When
        harness.pause();
        final completed = await inFlight;
        final refused = await harness.submitMove(
          const FakeMove.place(Coord(1, 0), 'B'),
        );

        // Then
        expect(completed.moveCount, 1);
        expect(completed.isPaused, isTrue);
        expect(completed.isResolving, isFalse);
        expect(refused.moveCount, 1);
      },
    );

    test(
      'should_show_the_result_instead_of_the_pause_when_a_winning_move_completes_after_pausing',
      () async {
        // Given
        final harness = GameTestHarness.hexaFit(levelCount: 2);
        await harness.startLevel('fit_1');
        await _placeDomino(harness);
        final inFlight = _placeMonomino(harness);

        // When
        harness.pause();
        final completed = await inFlight;

        // Then
        expect(completed.status, GameStatus.won);
        expect(completed.isPaused, isFalse);
      },
    );

    test(
      'should_allow_undo_only_after_resume_when_undo_is_requested_while_paused',
      () async {
        // Given
        final harness = await _startResolvingUndoableHarness();
        await harness.submitMove(const FakeMove.place(Coord(0, 0), 'A'));
        harness.completeResolution();

        // When
        final paused = harness.pause();
        final undoWhilePaused = await harness.undo();
        harness.resume();
        final undoAfterResume = await harness.undo();

        // Then
        expect(paused.canUndo, isFalse);
        expect(undoWhilePaused.moveCount, 1);
        expect(undoAfterResume.moveCount, 0);
      },
    );
  });
}
