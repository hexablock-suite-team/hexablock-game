import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_lines/hexa_lines.dart';
import 'package:test/test.dart';

import '../../_support/fakes/fake_progress_repository.dart';
import '../../_support/fakes/fake_saved_session_repository.dart';
import '../../_support/harnesses/game_test_harness.dart';
import '../../_support/mothers/hexa_lines_mother.dart';
import '../../_support/mothers/progress_mother.dart';
import '../../_support/mothers/session_mother.dart';

void main() {
  group('GameViewModel (HexaLines sociable)', () {
    test(
      'should_initialize_clean_session_with_empty_61_cell_board_and_three_tray_pieces_when_started',
      () async {
        // Given
        final harness = GameTestHarness.hexaLines(
          seeds: const [42],
          enableSavedSession: false,
        );
        final observed = <GameViewState<HexaLinesBoardView>>[];
        harness.viewModel.addListener(observed.add);

        // When
        final state = await harness.start();

        // Then
        expect(state.gameId, 'hexa_lines');
        expect(state.isLoading, isFalse);
        expect(state.score, 0);
        expect(state.bestScore, 0);
        expect(state.isNewBest, isFalse);
        expect(state.moveCount, 0);
        expect(state.status, GameStatus.playing);
        expect(state.isResolving, isFalse);
        expect(state.lastRejection, isNull);
        expect(state.lastEvents, isEmpty);
        expect(state.errorCode, isNull);
        expect(state.persistenceWarningCode, isNull);
        expect(state.canUndo, isFalse);
        expect(state.canRedo, isFalse);
        expect(state.elapsed, isNull);

        final boardView = state.boardView;
        expect(boardView, isNotNull);
        expect(boardView!.boardRadius, 4);
        expect(boardView.boardCoords.length, 61);
        expect(boardView.occupiedCells, isEmpty);
        expect(boardView.tray.length, 3);
        expect(boardView.tray.every((piece) => piece != null), isTrue);
        expect(boardView.streak, 0);
        expect(boardView.lastClearedCoords, isEmpty);
        expect(harness.state, state);
        expect(observed, isNotEmpty);
        expect(harness.progressRepo.saveCount, 0);
      },
    );

    test(
      'should_deal_identical_initial_tray_pieces_when_started_with_same_seed',
      () async {
        // Given
        final firstHarness = GameTestHarness.hexaLines(
          seeds: const [202607],
          enableSavedSession: false,
        );
        final secondHarness = GameTestHarness.hexaLines(
          seeds: const [202607],
          enableSavedSession: false,
        );

        // When
        final first = await firstHarness.start();
        final second = await secondHarness.start();

        // Then
        expect(first.boardView!.tray, second.boardView!.tray);
      },
    );

    test(
      'should_load_best_score_from_progress_without_mutating_repository_when_progress_exists',
      () async {
        // Given
        final existing = ProgressMother.highScore(
          gameId: 'hexa_lines',
          bestScore: 4200,
        );
        final harness = GameTestHarness.hexaLines(
          seeds: const [7],
          enableSavedSession: false,
        )..givenProgress(existing);

        // When
        final state = await harness.start();

        // Then
        expect(state.score, 0);
        expect(state.bestScore, 4200);
        expect(state.isNewBest, isFalse);
        expect(state.persistenceWarningCode, isNull);
        expect(harness.progressRepo.saveCount, 0);
        expect(harness.progressRepo.snapshot, <String, Progress>{
          'hexa_lines': existing,
        });
      },
    );

    test(
      'should_surface_persistence_warning_and_zero_best_score_when_progress_read_fails',
      () async {
        // Given
        final harness = GameTestHarness.hexaLines(
          progressRepo: FakeProgressRepository(
            readError: StateError('storage offline'),
          ),
          seeds: const [9],
          enableSavedSession: false,
        );

        // When
        final state = await harness.start();

        // Then
        expect(state.bestScore, 0);
        expect(
          state.persistenceWarningCode,
          GameWarningCodes.progressLoadFailed,
        );
        expect(state.boardView, isNotNull);
        expect(state.boardView!.tray.length, 3);
      },
    );

    test(
      'should_place_pieces_update_score_clear_slots_and_refill_tray_when_three_valid_moves_submitted',
      () async {
        // Given
        final harness = GameTestHarness.hexaLines(
          boardRadius: 4,
          catalog: <Piece<HexColor>>[HexaLinesMother.monomino(HexColor.cyan)],
          seeds: const [11],
          enableSavedSession: false,
        );
        await harness.start();

        // When — Place slot 0 and slot 1
        final afterFirst = await harness.submitMove(
          const PlacePiece(slotIndex: 0, origin: Coord(0, 0)),
        );
        final afterSecond = await harness.submitMove(
          const PlacePiece(slotIndex: 1, origin: Coord(1, 0)),
        );

        // Then — Slots 0 and 1 are cleared, slot 2 remains occupied, input unlocked
        expect(afterFirst.moveCount, 1);
        expect(afterFirst.score, 1);
        expect(afterFirst.isResolving, isFalse);
        expect(
          afterFirst.boardView!.occupiedCells[const Coord(0, 0)],
          HexColor.cyan,
        );
        expect(afterFirst.boardView!.tray[0], isNull);
        expect(afterFirst.boardView!.tray[1], isNotNull);
        expect(afterFirst.boardView!.tray[2], isNotNull);

        expect(afterSecond.moveCount, 2);
        expect(afterSecond.score, 2);
        expect(afterSecond.isResolving, isFalse);
        expect(afterSecond.boardView!.tray[0], isNull);
        expect(afterSecond.boardView!.tray[1], isNull);
        expect(afterSecond.boardView!.tray[2], isNotNull);

        // When — Place final piece in slot 2
        final afterThird = await harness.submitMove(
          const PlacePiece(slotIndex: 2, origin: Coord(-1, 1)),
        );

        // Then — All 3 tray slots refill together (BR-004-2)
        expect(afterThird.moveCount, 3);
        expect(afterThird.score, 3);
        expect(afterThird.isResolving, isFalse);
        expect(afterThird.boardView!.occupiedCells.length, 3);
        expect(afterThird.boardView!.tray.length, 3);
        expect(
          afterThird.boardView!.tray.every((piece) => piece != null),
          isTrue,
        );
        expect(afterThird.lastEvents.whereType<TrayRefilled>(), hasLength(1));
      },
    );

    test(
      'should_clear_all_three_axes_apply_combo_score_and_lock_resolving_when_triple_line_completed',
      () async {
        // Given — Radius-2 board with all 12 outer cells of q=0, r=0, s=0 pre-placed
        final harness = GameTestHarness.hexaLines(
          boardRadius: 2,
          catalog: <Piece<HexColor>>[HexaLinesMother.monomino(HexColor.cyan)],
          seeds: const [21],
          enableSavedSession: false,
        );
        await harness.start();

        const setupCoords = <Coord>[
          Coord(-2, 0),
          Coord(-1, 0),
          Coord(1, 0),
          Coord(2, 0),
          Coord(0, -2),
          Coord(0, -1),
          Coord(0, 1),
          Coord(0, 2),
          Coord(-2, 2),
          Coord(-1, 1),
          Coord(1, -1),
          Coord(2, -2),
        ];
        for (var i = 0; i < setupCoords.length; i++) {
          final slot = i % 3;
          await harness.submitMove(
            PlacePiece(slotIndex: slot, origin: setupCoords[i]),
          );
          expect(harness.state.isResolving, isFalse);
        }
        expect(harness.state.score, 12);
        expect(harness.state.boardView!.occupiedCells.length, 12);

        // When — Place center (0, 0) completing q=0, r=0, and s=0 simultaneously
        final clearedState = await harness.submitMove(
          const PlacePiece(slotIndex: 0, origin: Coord(0, 0)),
        );

        // Then — 3 lines cleared across all axes, score += 1 + 10 * 3^2 * 1 = 91 -> 103
        final clearedEvents = clearedState.lastEvents
            .whereType<LineCleared>()
            .toList();
        expect(clearedEvents, hasLength(3));
        expect(
          clearedEvents.map((e) => e.line.axis).toSet(),
          <LineAxis>{LineAxis.q, LineAxis.r, LineAxis.s},
        );
        expect(clearedState.boardView!.occupiedCells, isEmpty);
        expect(
          clearedState.boardView!.lastClearedCoords,
          <Coord>{const Coord(0, 0), ...setupCoords},
        );
        expect(clearedState.boardView!.streak, 1);
        expect(clearedState.score, 103);
        expect(clearedState.moveCount, 13);
        expect(clearedState.isResolving, isTrue);

        // When — Concurrent move attempted while isResolving is active (UC-004 A2)
        final ignoredState = await harness.submitMove(
          const PlacePiece(slotIndex: 1, origin: Coord(0, 0)),
        );

        // Then — Concurrent move is ignored completely
        expect(ignoredState.moveCount, 13);
        expect(ignoredState.score, 103);
        expect(ignoredState.boardView!.occupiedCells, isEmpty);
        expect(ignoredState.isResolving, isTrue);

        // When — UI resolution window completes
        harness.completeResolution();
        expect(harness.state.isResolving, isFalse);

        final afterUnlock = await harness.submitMove(
          const PlacePiece(slotIndex: 1, origin: Coord(0, 0)),
        );

        // Then — Moves are accepted again after resolution completes
        expect(afterUnlock.moveCount, 14);
        expect(
          afterUnlock.boardView!.occupiedCells[const Coord(0, 0)],
          HexColor.cyan,
        );
      },
    );

    test(
      'should_increment_streak_and_apply_streak_bonus_when_consecutive_lines_cleared',
      () async {
        // Given — Radius-2 board with two separate edge lines missing 1 cell each
        final harness = GameTestHarness.hexaLines(
          boardRadius: 2,
          catalog: <Piece<HexColor>>[HexaLinesMother.monomino(HexColor.cyan)],
          seeds: const [31],
          enableSavedSession: false,
        );
        await harness.start();

        // Line q=2: (2,-2), (2,-1), (2,0); Line r=2: (-2,2), (-1,2), (0,2)
        await harness.submitMove(
          const PlacePiece(slotIndex: 0, origin: Coord(2, -2)),
        );
        await harness.submitMove(
          const PlacePiece(slotIndex: 1, origin: Coord(2, -1)),
        );
        await harness.submitMove(
          const PlacePiece(slotIndex: 2, origin: Coord(-2, 2)),
        );
        await harness.submitMove(
          const PlacePiece(slotIndex: 0, origin: Coord(-1, 2)),
        );
        expect(harness.state.score, 4);

        // When — First clear (q=2) -> streak 1, delta = 1 + 10 * 1^2 * 1 = 11 -> 15
        final firstClear = await harness.submitMove(
          const PlacePiece(slotIndex: 1, origin: Coord(2, 0)),
        );
        expect(firstClear.boardView!.streak, 1);
        expect(firstClear.score, 15);
        expect(firstClear.isResolving, isTrue);
        harness.completeResolution();

        // When — Consecutive second clear (r=2) -> streak 2, delta = 1 + 10 * 1^2 * 2 = 21 -> 36
        final secondClear = await harness.submitMove(
          const PlacePiece(slotIndex: 2, origin: Coord(0, 2)),
        );

        // Then
        expect(secondClear.boardView!.streak, 2);
        expect(secondClear.score, 36);
        expect(secondClear.boardView!.occupiedCells, isEmpty);
        expect(secondClear.isResolving, isTrue);
      },
    );

    test(
      'should_reject_invalid_placements_without_mutating_state_when_out_of_bounds_occupied_or_empty_slot',
      () async {
        // Given
        final harness = GameTestHarness.hexaLines(
          boardRadius: 4,
          catalog: <Piece<HexColor>>[HexaLinesMother.monomino(HexColor.cyan)],
          seeds: const [41],
          enableSavedSession: false,
        );
        await harness.start();
        await harness.submitMove(
          const PlacePiece(slotIndex: 0, origin: Coord(0, 0)),
        );
        final beforeInvalid = harness.state;

        // When — Out of bounds on radius-4 board
        final outOfBounds = await harness.submitMove(
          const PlacePiece(slotIndex: 1, origin: Coord(5, 0)),
        );

        // Then
        expect(outOfBounds.lastRejection, Rejection.invalidMove);
        expect(outOfBounds.isResolving, isFalse);
        expect(outOfBounds.score, beforeInvalid.score);
        expect(outOfBounds.moveCount, beforeInvalid.moveCount);
        expect(outOfBounds.boardView, beforeInvalid.boardView);
        expect(outOfBounds.lastEvents, isEmpty);

        // When — Overlapping occupied cell (0, 0)
        final overlapping = await harness.submitMove(
          const PlacePiece(slotIndex: 1, origin: Coord(0, 0)),
        );

        // Then
        expect(overlapping.lastRejection, Rejection.invalidMove);
        expect(overlapping.score, beforeInvalid.score);
        expect(overlapping.moveCount, beforeInvalid.moveCount);
        expect(overlapping.boardView, beforeInvalid.boardView);

        // When — Targeting empty tray slot 0
        final emptySlot = await harness.submitMove(
          const PlacePiece(slotIndex: 0, origin: Coord(1, 0)),
        );

        // Then
        expect(emptySlot.lastRejection, Rejection.invalidMove);
        expect(emptySlot.score, beforeInvalid.score);
        expect(emptySlot.moveCount, beforeInvalid.moveCount);
        expect(emptySlot.boardView, beforeInvalid.boardView);
      },
    );

    test(
      'should_transition_to_lost_and_update_monotonic_progress_when_no_remaining_piece_fits_on_board',
      () async {
        // Given — Radius-1 board with 4-cell Y-piece (scores 4, beats prior best 2)
        final defeatPiece = HexaLinesMother.radiusOneDefeatPiece();
        final firstHarness = GameTestHarness.hexaLines(
          boardRadius: 1,
          catalog: <Piece<HexColor>>[defeatPiece],
          seeds: const [71],
          enableSavedSession: false,
        )..givenHighScore(2);
        await firstHarness.start();

        // When — Place piece at (0, 0), leaving 3 empty cells where no 4-cell piece fits
        final newRecordState = await firstHarness.submitMove(
          const PlacePiece(slotIndex: 0, origin: Coord(0, 0)),
        );

        // Then — Defeat declared, bestScore updated monotonically to 4, isNewBest flagged
        expect(newRecordState.status, GameStatus.lost);
        expect(newRecordState.score, 4);
        expect(newRecordState.bestScore, 4);
        expect(newRecordState.isNewBest, isTrue);
        expect(newRecordState.persistenceWarningCode, isNull);
        expect(newRecordState.lastEvents.whereType<GameOver>(), hasLength(1));
        expect(firstHarness.progressRepo.saveCount, 1);
        expect(firstHarness.progressRepo.snapshot['hexa_lines']!.bestScore, 4);

        // Given — Second session with higher stored best (100 > 4)
        final secondHarness = GameTestHarness.hexaLines(
          boardRadius: 1,
          catalog: <Piece<HexColor>>[defeatPiece],
          seeds: const [72],
          enableSavedSession: false,
        )..givenHighScore(100);
        await secondHarness.start();

        // When
        final lowerScoreState = await secondHarness.submitMove(
          const PlacePiece(slotIndex: 0, origin: Coord(0, 0)),
        );

        // Then — BR-G3: prior best 100 preserved and isNewBest remains false
        expect(lowerScoreState.status, GameStatus.lost);
        expect(lowerScoreState.score, 4);
        expect(lowerScoreState.bestScore, 100);
        expect(lowerScoreState.isNewBest, isFalse);
        expect(lowerScoreState.persistenceWarningCode, isNull);
        expect(
          secondHarness.progressRepo.snapshot['hexa_lines']!.bestScore,
          100,
        );
      },
    );

    test(
      'should_preserve_terminal_lost_state_and_set_warning_when_progress_save_fails_on_defeat',
      () async {
        // Given
        final harness = GameTestHarness.hexaLines(
          boardRadius: 1,
          catalog: <Piece<HexColor>>[HexaLinesMother.radiusOneDefeatPiece()],
          progressRepo: FakeProgressRepository(
            writeError: StateError('disk write error'),
          ),
          seeds: const [81],
          enableSavedSession: false,
        )..givenHighScore(2);
        await harness.start();

        // When
        final lostState = await harness.submitMove(
          const PlacePiece(slotIndex: 0, origin: Coord(0, 0)),
        );

        // Then — Terminal GameSession stays intact and synced with engine, non-blocking warning set
        expect(lostState.status, GameStatus.lost);
        expect(lostState.score, 4);
        expect(lostState.moveCount, 1);
        expect(lostState.bestScore, 2);
        expect(lostState.isNewBest, isFalse);
        expect(lostState.errorCode, isNull);
        expect(
          lostState.persistenceWarningCode,
          GameWarningCodes.progressSaveFailed,
        );
        expect(harness.state, lostState);
        expect(lostState.boardView!.occupiedCells.length, 4);

        // Verify engine itself stayed in terminal GameOver phase
        final postDefeat = await harness.submitMove(
          const PlacePiece(slotIndex: 1, origin: Coord(0, 0)),
        );
        expect(postDefeat.status, GameStatus.lost);
        expect(postDefeat.lastRejection, Rejection.engineGameOver);
      },
    );

    test(
      'should_reset_to_clean_session_with_refreshed_best_score_and_new_tray_when_play_again_called',
      () async {
        // Given — Finish a session that achieves a new record (score 4)
        final harness = GameTestHarness.hexaLines(
          boardRadius: 1,
          catalog: <Piece<HexColor>>[HexaLinesMother.radiusOneDefeatPiece()],
          seeds: const [91, 92],
          enableSavedSession: false,
        );
        await harness.start();
        final endedState = await harness.submitMove(
          const PlacePiece(slotIndex: 0, origin: Coord(0, 0)),
        );
        expect(endedState.status, GameStatus.lost);
        expect(endedState.isNewBest, isTrue);
        expect(endedState.bestScore, 4);

        // When — Trigger playAgain()
        final restarted = await harness.playAgain();

        // Then — Fresh clean session with refreshed bestScore 4, score 0, and full tray
        expect(restarted.status, GameStatus.playing);
        expect(restarted.score, 0);
        expect(restarted.bestScore, 4);
        expect(restarted.isNewBest, isFalse);
        expect(restarted.moveCount, 0);
        expect(restarted.isLoading, isFalse);
        expect(restarted.isResolving, isFalse);
        expect(restarted.lastRejection, isNull);
        expect(restarted.errorCode, isNull);
        expect(restarted.persistenceWarningCode, isNull);
        expect(restarted.lastEvents, isEmpty);
        expect(restarted.boardView!.occupiedCells, isEmpty);
        expect(restarted.boardView!.tray.length, 3);
        expect(
          restarted.boardView!.tray.every((piece) => piece != null),
          isTrue,
        );
        expect(harness.seedGenerator.callCount, 2);
      },
    );

    test(
      'should_not_save_session_when_started_without_making_any_move',
      () async {
        // Given
        final harness = GameTestHarness.hexaLines(seeds: const [1001]);

        // When
        final state = await harness.start();

        // Then
        expect(state.moveCount, 0);
        expect(harness.savedSessionRepo!.saveCount, 0);
        expect(
          await harness.savedSessionRepo!.hasSavedSession('hexa_lines'),
          isFalse,
        );
      },
    );

    test(
      'should_auto_save_after_valid_move_and_restore_exact_state_when_resumed',
      () async {
        // Given — Play through a line clear so board, tray, streak, score, and moveCount are non-trivial
        final mono = HexaLinesMother.monomino(HexColor.cyan);
        final sharedSavedRepo = FakeSavedSessionRepository();
        final sharedProgressRepo = FakeProgressRepository();
        final first = GameTestHarness.hexaLines(
          boardRadius: 2,
          catalog: <Piece<HexColor>>[mono],
          progressRepo: sharedProgressRepo,
          savedSessionRepo: sharedSavedRepo,
          seeds: const [505],
        );
        await first.start();
        await first.submitMove(
          const PlacePiece(slotIndex: 0, origin: Coord(2, -2)),
        );
        await first.submitMove(
          const PlacePiece(slotIndex: 1, origin: Coord(2, -1)),
        );
        // Clear line q=2 to reach streak 1, leaving slot 2 unoccupied on next turn
        final beforeExit = await first.submitMove(
          const PlacePiece(slotIndex: 2, origin: Coord(2, 0)),
        );
        first.completeResolution();
        // Place one more piece so board is non-empty and tray slot 0 is null
        final savedState = await first.submitMove(
          const PlacePiece(slotIndex: 0, origin: Coord(0, 0)),
        );
        expect(beforeExit.boardView!.streak, 1);
        expect(await sharedSavedRepo.hasSavedSession('hexa_lines'), isTrue);

        // When — A fresh GameViewModel resumes the saved session
        final resumed = GameTestHarness.hexaLines(
          boardRadius: 2,
          catalog: <Piece<HexColor>>[mono],
          progressRepo: sharedProgressRepo,
          savedSessionRepo: sharedSavedRepo,
          seeds: const [999],
        );
        final resumedState = await resumed.start(resume: true);

        // Then — Exact board, tray, streak, score, and moveCount restored without consuming a new seed
        expect(resumedState.score, savedState.score);
        expect(resumedState.moveCount, savedState.moveCount);
        expect(resumedState.status, GameStatus.playing);
        expect(resumedState.boardView, savedState.boardView);
        expect(resumed.seedGenerator.callCount, 0);
        expect(
          (await sharedSavedRepo.load<LinesState>('hexa_lines'))!.seed,
          505,
        );
      },
    );

    test(
      'should_discard_saved_session_and_start_fresh_when_start_called_with_resume_false_or_play_again',
      () async {
        // Given
        final harness = GameTestHarness.hexaLines(
          boardRadius: 4,
          catalog: <Piece<HexColor>>[HexaLinesMother.monomino(HexColor.cyan)],
          seeds: const [601, 602, 603],
        );
        final savedSessionRepo = harness.savedSessionRepo!;
        await harness.start();
        await harness.submitMove(
          const PlacePiece(slotIndex: 0, origin: Coord(0, 0)),
        );
        expect(await savedSessionRepo.hasSavedSession('hexa_lines'), isTrue);

        // When — Start fresh with resume: false
        final fresh = await harness.start(resume: false);

        // Then
        expect(await savedSessionRepo.hasSavedSession('hexa_lines'), isFalse);
        expect(fresh.score, 0);
        expect(fresh.moveCount, 0);
        expect(fresh.boardView!.occupiedCells, isEmpty);
        expect(harness.seedGenerator.callCount, 2);

        // Given — Play one move again to save another checkpoint with seed 602
        await harness.submitMove(
          const PlacePiece(slotIndex: 0, origin: Coord(0, 0)),
        );
        expect(await savedSessionRepo.hasSavedSession('hexa_lines'), isTrue);
        expect(
          (await savedSessionRepo.load<LinesState>('hexa_lines'))!.seed,
          602,
        );

        // When — playAgain() called
        final playedAgain = await harness.playAgain();

        // Then — Saved session discarded and fresh game started with seed 603
        expect(await savedSessionRepo.hasSavedSession('hexa_lines'), isFalse);
        expect(playedAgain.score, 0);
        expect(playedAgain.moveCount, 0);
        expect(playedAgain.boardView!.occupiedCells, isEmpty);
        expect(harness.seedGenerator.callCount, 3);
      },
    );

    test(
      'should_delete_saved_session_when_session_reaches_defeat',
      () async {
        // Given
        final defeatPiece = HexaLinesMother.radiusOneDefeatPiece();
        final harness = GameTestHarness.hexaLines(
          boardRadius: 1,
          catalog: <Piece<HexColor>>[defeatPiece],
          seeds: const [701],
        );
        await harness.start();

        // Pre-seed an existing saved session to confirm terminal defeat deletes it
        harness.givenSavedSession(
          SessionMother.hexaLines(
            boardRadius: 1,
            tray: <Piece<HexColor>?>[defeatPiece, defeatPiece, defeatPiece],
            seed: 701,
            moveCount: 0,
            includeRng: false,
          ),
        );
        expect(
          await harness.savedSessionRepo!.hasSavedSession('hexa_lines'),
          isTrue,
        );

        // When — Trigger immediate defeat
        final lost = await harness.submitMove(
          const PlacePiece(slotIndex: 0, origin: Coord(0, 0)),
        );

        // Then
        expect(lost.status, GameStatus.lost);
        expect(
          await harness.savedSessionRepo!.hasSavedSession('hexa_lines'),
          isFalse,
        );
        expect(
          await harness.savedSessionRepo!.load<LinesState>('hexa_lines'),
          isNull,
        );
      },
    );

    test(
      'should_surface_session_save_failed_warning_and_keep_state_synced_when_checkpoint_throws',
      () async {
        // Given
        final harness = GameTestHarness.hexaLines(
          boardRadius: 4,
          catalog: <Piece<HexColor>>[HexaLinesMother.monomino(HexColor.cyan)],
          savedSessionRepo: FakeSavedSessionRepository(
            writeError: StateError('disk full'),
          ),
          seeds: const [801],
        );
        final savedSessionRepo = harness.savedSessionRepo!;
        await harness.start();

        // When
        final afterMove = await harness.submitMove(
          const PlacePiece(slotIndex: 0, origin: Coord(0, 0)),
        );

        // Then — Gameplay continues uninterrupted and synchronized with engine
        expect(afterMove.moveCount, 1);
        expect(afterMove.score, 1);
        expect(afterMove.status, GameStatus.playing);
        expect(afterMove.errorCode, isNull);
        expect(
          afterMove.persistenceWarningCode,
          GameWarningCodes.sessionSaveFailed,
        );
        expect(
          afterMove.boardView!.occupiedCells[const Coord(0, 0)],
          HexColor.cyan,
        );
        expect(harness.state, afterMove);

        // When — Storage recovers on the next move
        savedSessionRepo.writeError = null;
        final recovered = await harness.submitMove(
          const PlacePiece(slotIndex: 1, origin: Coord(1, 0)),
        );

        // Then — Warning clears once checkpoint succeeds and engine stayed synced
        expect(recovered.moveCount, 2);
        expect(recovered.score, 2);
        expect(recovered.persistenceWarningCode, isNull);
        expect(await savedSessionRepo.hasSavedSession('hexa_lines'), isTrue);
        expect(
          (await savedSessionRepo.load<LinesState>('hexa_lines'))!
              .snapshot
              .session
              .moveCount,
          2,
        );
      },
    );

    test(
      'should_rotate_tray_piece_and_persist_orientation_without_changing_score_when_rotate_move_submitted',
      () async {
        // Given
        final bar2 = HexaLinesMother.horizontalBar2(HexColor.cyan);
        final harness = GameTestHarness.hexaLines(
          boardRadius: 3,
          catalog: <Piece<HexColor>>[bar2],
          seeds: const [901],
        );
        await harness.start();

        // When
        final afterRotate = await harness.submitMove(
          const RotatePiece(slotIndex: 0, steps: 1),
        );

        // Then
        final expectedRotated = bar2.rotate(1, const HexTopology());
        expect(afterRotate.score, 0);
        expect(afterRotate.moveCount, 1);
        expect(afterRotate.isResolving, isFalse);
        expect(afterRotate.lastRejection, isNull);
        expect(afterRotate.boardView!.tray[0], equals(expectedRotated));
        expect(afterRotate.boardView!.tray[1], equals(bar2));
        expect(afterRotate.lastEvents.whereType<PieceRotated>(), hasLength(1));

        final saved = await harness.savedSessionRepo!.load<LinesState>(
          'hexa_lines',
        );
        expect(saved, isNotNull);
        expect(saved!.snapshot.session.state.tray[0], equals(expectedRotated));
      },
    );
  });
}
