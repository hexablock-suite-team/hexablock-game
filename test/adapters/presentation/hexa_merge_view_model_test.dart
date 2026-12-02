import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_merge/hexa_merge.dart';
import 'package:test/test.dart';

import '../../_support/builders/saved_merge_session_builder.dart';
import '../../_support/fakes/fake_progress_repository.dart';
import '../../_support/fakes/fake_saved_session_repository.dart';
import '../../_support/fakes/fake_seed_generator.dart';

GameViewModel<Tile, Slide, MergeState<Tile>, HexaMergeBoardView>
_createHexaMergeViewModel({
  required FakeProgressRepository progressRepo,
  required FakeSeedGenerator seedGenerator,
  FakeSavedSessionRepository? savedSessionRepo,
  HexaMergeFactory? factory,
}) {
  final effectiveFactory = factory ?? HexaMergeFactory();
  final persistUseCase = savedSessionRepo == null
      ? null
      : PersistSessionUseCase(savedSessionRepository: savedSessionRepo);
  return GameViewModel<Tile, Slide, MergeState<Tile>, HexaMergeBoardView>(
    gameId: effectiveFactory.gameId,
    factory: effectiveFactory,
    startGameUseCase: StartGameUseCase<Tile, Slide, MergeState<Tile>>(
      progressRepository: progressRepo,
      seedGenerator: seedGenerator,
      savedSessionRepository: savedSessionRepo,
      persistSessionUseCase: persistUseCase,
    ),
    submitMoveUseCase: SubmitMoveUseCase<Tile, Slide, MergeState<Tile>>(
      recordGameResultUseCase: RecordGameResultUseCase(
        progressRepository: progressRepo,
      ),
      persistSessionUseCase: persistUseCase,
    ),
    undoMoveUseCase: UndoMoveUseCase<Tile, Slide, MergeState<Tile>>(
      persistSessionUseCase: persistUseCase,
    ),
    redoMoveUseCase: RedoMoveUseCase<Tile, Slide, MergeState<Tile>>(
      persistSessionUseCase: persistUseCase,
    ),
    presenter: const HexaMergePresenter(),
  );
}

void main() {
  group('GameViewModel (HexaMerge sociable)', () {
    test(
      'should_slide_merge_tiles_spawn_new_tile_update_score_and_checkpoint_when_valid_slide_submitted',
      () async {
        // Given — Saved radius-2 session with two mergeable 2-tiles on row r=0
        final savedSessionRepo = FakeSavedSessionRepository();
        await savedSessionRepo.save<MergeState<Tile>>(
          buildSavedMergeSession(
            boardRadius: 2,
            cells: <Coord, Tile>{
              const Coord(-1, 0): Tile(2),
              const Coord(0, 0): Tile(2),
            },
            moveCount: 1,
          ),
        );
        final viewModel = _createHexaMergeViewModel(
          progressRepo: FakeProgressRepository(),
          seedGenerator: FakeSeedGenerator(const [42]),
          savedSessionRepo: savedSessionRepo,
        );
        await viewModel.start(resume: true);

        // When — Slide East to merge (0,0) and (-1,0) into 4 at (2,0)
        final afterSlide = await viewModel.submitMove(
          const Slide(HexDirection.e),
        );

        // Then — Tile 4 at (2,0), 1 new tile spawned (2 total), score +4, checkpoint updated
        expect(afterSlide.status, GameStatus.playing);
        expect(afterSlide.isResolving, isTrue);
        expect(afterSlide.score, 4);
        expect(afterSlide.moveCount, 2);
        expect(afterSlide.lastRejection, isNull);
        expect(afterSlide.canUndo, isTrue);
        expect(afterSlide.supportsUndo, isTrue);
        expect(afterSlide.boardView!.tiles[const Coord(2, 0)], 4);
        expect(afterSlide.boardView!.tiles.length, 2);
        expect(afterSlide.boardView!.lastMergedCoords, <Coord>{
          const Coord(2, 0),
        });
        expect(afterSlide.boardView!.lastSpawnedCoord, isNotNull);
        expect(await savedSessionRepo.hasSavedSession('hexa_merge'), isTrue);
        final saved = await savedSessionRepo.load<MergeState<Tile>>(
          'hexa_merge',
        );
        expect(saved!.snapshot.session.score.value, 4);
        expect(saved.snapshot.session.moveCount, 2);

        // Concurrent slide and undo are ignored while isResolving is active (UC-004 A2)
        final ignoredSlide = await viewModel.submitMove(
          const Slide(HexDirection.w),
        );
        final ignoredUndo = await viewModel.undo();
        expect(ignoredSlide.moveCount, 2);
        expect(ignoredSlide.isResolving, isTrue);
        expect(ignoredUndo.moveCount, 2);
        expect(ignoredUndo.isResolving, isTrue);

        // When — UI completes resolution window
        viewModel.completeResolution();

        // Then — Resolution lock released
        expect(viewModel.state.isResolving, isFalse);
      },
    );

    test(
      'should_reject_blocked_slide_without_mutating_board_score_or_move_count_when_no_tile_can_move',
      () async {
        // Given — Single tile anchored at the East edge (2, 0)
        final savedSessionRepo = FakeSavedSessionRepository();
        await savedSessionRepo.save<MergeState<Tile>>(
          buildSavedMergeSession(
            boardRadius: 2,
            cells: <Coord, Tile>{const Coord(2, 0): Tile(2)},
            score: 12,
            moveCount: 3,
          ),
        );
        final viewModel = _createHexaMergeViewModel(
          progressRepo: FakeProgressRepository(),
          seedGenerator: FakeSeedGenerator(const [42]),
          savedSessionRepo: savedSessionRepo,
        );
        final before = await viewModel.start(resume: true);

        // When — Attempt blocked East slide
        final afterBlocked = await viewModel.submitMove(
          const Slide(HexDirection.e),
        );

        // Then — Rejected with invalidMove; board, score, and moveCount untouched
        expect(afterBlocked.lastRejection, Rejection.invalidMove);
        expect(afterBlocked.score, before.score);
        expect(afterBlocked.moveCount, before.moveCount);
        expect(afterBlocked.boardView!.tiles, before.boardView!.tiles);
        expect(afterBlocked.lastEvents, isEmpty);
      },
    );

    test(
      'should_revert_slide_restore_rng_for_identical_repeat_spawn_and_discard_checkpoint_on_move_one_when_undone',
      () async {
        // Given — Fresh session with deterministic seed
        final savedSessionRepo = FakeSavedSessionRepository();
        final viewModel = _createHexaMergeViewModel(
          progressRepo: FakeProgressRepository(),
          seedGenerator: FakeSeedGenerator(const [77]),
          savedSessionRepo: savedSessionRepo,
        );
        final initial = await viewModel.start();
        expect(initial.supportsUndo, isTrue);
        expect(initial.canUndo, isFalse);

        // Find a direction that produces a valid first slide
        HexDirection? chosenDirection;
        late GameViewState<HexaMergeBoardView> afterFirstSlide;
        for (final direction in HexDirection.values) {
          final candidate = await viewModel.submitMove(Slide(direction));
          if (candidate.moveCount == 1) {
            chosenDirection = direction;
            afterFirstSlide = candidate;
            break;
          }
        }
        expect(chosenDirection, isNotNull);
        expect(afterFirstSlide.isResolving, isTrue);
        expect(afterFirstSlide.canUndo, isTrue);
        expect(await savedSessionRepo.hasSavedSession('hexa_merge'), isTrue);
        final firstSpawnCoord = afterFirstSlide.boardView!.lastSpawnedCoord!;
        final firstTilesSnapshot = Map<Coord, int>.of(
          afterFirstSlide.boardView!.tiles,
        );
        final firstScore = afterFirstSlide.score;

        // Release resolution window before Undo
        viewModel.completeResolution();

        // When — Undo move 1
        final afterUndo = await viewModel.undo();

        // Then — Exact initial board/score/moveCount restored, undo disabled, stale checkpoint discarded
        expect(afterUndo.moveCount, 0);
        expect(afterUndo.score, 0);
        expect(afterUndo.canUndo, isFalse);
        expect(afterUndo.boardView!.tiles, initial.boardView!.tiles);
        expect(await savedSessionRepo.hasSavedSession('hexa_merge'), isFalse);

        // When — Repeat the exact same Slide after Undo (AC-005-2)
        final afterRepeatedSlide = await viewModel.submitMove(
          Slide(chosenDirection!),
        );

        // Then — Restored RandomSnapshot spawns the exact same Tile at the exact same Coord
        expect(afterRepeatedSlide.score, firstScore);
        expect(afterRepeatedSlide.moveCount, 1);
        expect(afterRepeatedSlide.boardView!.lastSpawnedCoord, firstSpawnCoord);
        expect(afterRepeatedSlide.boardView!.tiles, firstTilesSnapshot);
      },
    );

    test('should_restore_post_move_board_score_spawned_tile_and_checkpoint_when_redo_follows_undo', () async {
      // Given — A valid first slide, resolved, then undone
      final savedSessionRepo = FakeSavedSessionRepository();
      final viewModel = _createHexaMergeViewModel(
        progressRepo: FakeProgressRepository(),
        seedGenerator: FakeSeedGenerator(const [77]),
        savedSessionRepo: savedSessionRepo,
      );
      final initial = await viewModel.start();
      expect(initial.canRedo, isFalse);
      late GameViewState<HexaMergeBoardView> afterSlide;
      for (final direction in HexDirection.values) {
        final candidate = await viewModel.submitMove(Slide(direction));
        if (candidate.moveCount == 1) {
          afterSlide = candidate;
          break;
        }
      }
      expect(afterSlide.canRedo, isFalse);
      viewModel.completeResolution();
      final afterUndo = await viewModel.undo();
      expect(afterUndo.moveCount, 0);
      expect(afterUndo.canRedo, isTrue);
      expect(await savedSessionRepo.hasSavedSession('hexa_merge'), isFalse);

      // When
      final afterRedo = await viewModel.redo();

      // Then — Exact post-move state (incl. spawned tile) restored, Par not bumped
      expect(afterRedo.moveCount, 1);
      expect(afterRedo.score, afterSlide.score);
      expect(afterRedo.boardView!.tiles, afterSlide.boardView!.tiles);
      expect(afterRedo.canRedo, isFalse);
      expect(afterRedo.canUndo, isTrue);
      final saved = await savedSessionRepo.load<MergeState<Tile>>('hexa_merge');
      expect(saved!.snapshot.session.moveCount, 1);
      expect(saved.snapshot.session.score.value, afterSlide.score);
    });

    test(
      'should_disable_redo_when_a_new_move_is_accepted_after_undo',
      () async {
        // Given — Slide, undo (redo becomes available)
        final viewModel = _createHexaMergeViewModel(
          progressRepo: FakeProgressRepository(),
          seedGenerator: FakeSeedGenerator(const [77]),
        );
        await viewModel.start();
        HexDirection? chosen;
        for (final direction in HexDirection.values) {
          final candidate = await viewModel.submitMove(Slide(direction));
          if (candidate.moveCount == 1) {
            chosen = direction;
            break;
          }
        }
        viewModel.completeResolution();
        expect((await viewModel.undo()).canRedo, isTrue);

        // When — A new move is accepted
        final afterNewMove = await viewModel.submitMove(Slide(chosen!));
        viewModel.completeResolution();
        final redoAttempt = await viewModel.redo();

        // Then — Redo history cleared and redo ignored
        expect(afterNewMove.canRedo, isFalse);
        expect(redoAttempt.moveCount, 1);
        expect(redoAttempt.canRedo, isFalse);
      },
    );

    test(
      'should_restore_saved_board_score_and_rng_with_undo_disabled_when_resumed_and_discard_on_new_game',
      () async {
        // Given — Play one valid move in session 1 so a SavedSession exists
        final savedSessionRepo = FakeSavedSessionRepository();
        final firstVm = _createHexaMergeViewModel(
          progressRepo: FakeProgressRepository(),
          seedGenerator: FakeSeedGenerator(const [108]),
          savedSessionRepo: savedSessionRepo,
        );
        await firstVm.start();
        late GameViewState<HexaMergeBoardView> checkpointed;
        for (final direction in HexDirection.values) {
          final next = await firstVm.submitMove(Slide(direction));
          if (next.moveCount == 1) {
            checkpointed = next;
            break;
          }
        }
        expect(await savedSessionRepo.hasSavedSession('hexa_merge'), isTrue);

        // When — Resume in a fresh ViewModel (UC-003 A1)
        final resumeSeedGenerator = FakeSeedGenerator(const [999]);
        final resumedVm = _createHexaMergeViewModel(
          progressRepo: FakeProgressRepository(),
          seedGenerator: resumeSeedGenerator,
          savedSessionRepo: savedSessionRepo,
        );
        final resumed = await resumedVm.start(resume: true);

        // Then — Board, score, moveCount restored; supportsUndo true; canUndo false
        expect(resumed.score, checkpointed.score);
        expect(resumed.moveCount, checkpointed.moveCount);
        expect(resumed.boardView!.tiles, checkpointed.boardView!.tiles);
        expect(resumed.supportsUndo, isTrue);
        expect(resumed.canUndo, isFalse);
        expect(resumeSeedGenerator.callCount, 0);

        // When — Start a New Game (resume: false)
        final fresh = await resumedVm.start(resume: false);

        // Then — SavedSession discarded and fresh session started at score 0
        expect(await savedSessionRepo.hasSavedSession('hexa_merge'), isFalse);
        expect(fresh.score, 0);
        expect(fresh.moveCount, 0);
        expect(fresh.boardView!.tiles, hasLength(2));
        expect(fresh.canUndo, isFalse);
      },
    );

    test(
      'should_reach_victory_disable_undo_record_monotonic_best_and_delete_saved_session_when_target_tile_created',
      () async {
        // Given — Pre-seeded near-victory board with target 8
        final progressRepo = FakeProgressRepository(
          initial: <String, Progress>{
            'hexa_merge': Progress.highScore('hexa_merge', 4),
          },
        );
        final savedSessionRepo = FakeSavedSessionRepository();
        final factory = HexaMergeFactory(
          boardRadius: 2,
          targetTile: Tile(8),
        );
        await savedSessionRepo.save<MergeState<Tile>>(
          buildSavedMergeSession(
            boardRadius: 2,
            target: Tile(8),
            cells: <Coord, Tile>{
              const Coord(-1, 0): Tile(4),
              const Coord(0, 0): Tile(4),
            },
            score: 4,
            moveCount: 2,
          ),
        );
        final viewModel = _createHexaMergeViewModel(
          progressRepo: progressRepo,
          seedGenerator: FakeSeedGenerator(const [15, 16]),
          savedSessionRepo: savedSessionRepo,
          factory: factory,
        );
        await viewModel.start(resume: true);

        // When — Slide East to merge 4 + 4 -> 8 (Target Tile reached)
        final won = await viewModel.submitMove(const Slide(HexDirection.e));

        // Then — Victory declared, Undo disabled (UC-005 E1), best score recorded, SavedSession deleted
        expect(won.status, GameStatus.won);
        expect(won.score, 12);
        expect(won.bestScore, 12);
        expect(won.isNewBest, isTrue);
        expect(won.canUndo, isFalse);
        expect(await savedSessionRepo.hasSavedSession('hexa_merge'), isFalse);
        expect(progressRepo.snapshot['hexa_merge']!.bestScore, 12);

        // Undo attempt after victory is ignored
        final afterUndoAttempt = await viewModel.undo();
        expect(afterUndoAttempt.status, GameStatus.won);
        expect(afterUndoAttempt.score, 12);

        // When — Play Again starts fresh preserving best score 12
        final replayed = await viewModel.playAgain();
        expect(replayed.status, GameStatus.playing);
        expect(replayed.score, 0);
        expect(replayed.bestScore, 12);
        expect(replayed.canUndo, isFalse);
      },
    );

    test(
      'should_reach_game_over_disable_undo_record_monotonic_best_and_delete_saved_session_when_no_valid_slide_remains',
      () async {
        // Given — Radius-1 board where 1 East slide merges 4+4->8 and spawns 2 into (-1,0), leaving all 7 tiles distinct
        final progressRepo = FakeProgressRepository(
          initial: <String, Progress>{
            'hexa_merge': Progress.highScore('hexa_merge', 50),
          },
        );
        final savedSessionRepo = FakeSavedSessionRepository();
        final factory = HexaMergeFactory(
          boardRadius: 1,
          fourSpawnPercent: 0,
        );
        await savedSessionRepo.save<MergeState<Tile>>(
          buildSavedMergeSession(
            boardRadius: 1,
            cells: <Coord, Tile>{
              const Coord(0, -1): Tile(16),
              const Coord(1, -1): Tile(32),
              const Coord(-1, 0): Tile(4),
              const Coord(0, 0): Tile(4),
              const Coord(1, 0): Tile(64),
              const Coord(-1, 1): Tile(128),
              const Coord(0, 1): Tile(256),
            },
            score: 10,
            moveCount: 5,
          ),
        );
        final viewModel = _createHexaMergeViewModel(
          progressRepo: progressRepo,
          seedGenerator: FakeSeedGenerator(const [25, 26]),
          savedSessionRepo: savedSessionRepo,
          factory: factory,
        );
        await viewModel.start(resume: true);

        // When — Slide East fills the board with 7 distinct tiles -> no valid slide remains
        final lost = await viewModel.submitMove(const Slide(HexDirection.e));

        // Then — Game Over declared, Undo disabled, prior higher best 50 preserved monotonically, SavedSession deleted
        expect(lost.status, GameStatus.lost);
        expect(lost.score, 18);
        expect(lost.bestScore, 50);
        expect(lost.isNewBest, isFalse);
        expect(lost.canUndo, isFalse);
        expect(await savedSessionRepo.hasSavedSession('hexa_merge'), isFalse);
        expect(progressRepo.snapshot['hexa_merge']!.bestScore, 50);
      },
    );

    test(
      'should_re_checkpoint_move_one_and_restore_rng_across_resume_when_move_two_undone',
      () async {
        // Given — Two identical sessions from seed 303: reference plays 2 moves directly
        final referenceVm = _createHexaMergeViewModel(
          progressRepo: FakeProgressRepository(),
          seedGenerator: FakeSeedGenerator(const [303]),
        );
        await referenceVm.start();
        late HexDirection moveOneDir;
        for (final dir in HexDirection.values) {
          final next = await referenceVm.submitMove(Slide(dir));
          if (next.moveCount == 1) {
            moveOneDir = dir;
            referenceVm.completeResolution();
            break;
          }
        }
        late HexDirection moveTwoDir;
        late GameViewState<HexaMergeBoardView> referenceAfterMoveTwo;
        for (final dir in HexDirection.values) {
          final next = await referenceVm.submitMove(Slide(dir));
          if (next.moveCount == 2) {
            moveTwoDir = dir;
            referenceAfterMoveTwo = next;
            referenceVm.completeResolution();
            break;
          }
        }

        // Session under test plays move 1 -> move 2 -> undoes move 2 -> resumes from checkpoint -> plays move 2
        final savedSessionRepo = FakeSavedSessionRepository();
        final sessionVm = _createHexaMergeViewModel(
          progressRepo: FakeProgressRepository(),
          seedGenerator: FakeSeedGenerator(const [303]),
          savedSessionRepo: savedSessionRepo,
        );
        await sessionVm.start();
        final afterMoveOne = await sessionVm.submitMove(Slide(moveOneDir));
        sessionVm.completeResolution();
        await sessionVm.submitMove(Slide(moveTwoDir));
        sessionVm.completeResolution();

        // When — Undo move 2 back to moveCount == 1
        final afterUndo = await sessionVm.undo();

        // Then — Checkpoint updated back to moveCount == 1 (NOT discarded)
        expect(afterUndo.moveCount, 1);
        expect(afterUndo.boardView!.tiles, afterMoveOne.boardView!.tiles);
        expect(await savedSessionRepo.hasSavedSession('hexa_merge'), isTrue);
        final saved = await savedSessionRepo.load<MergeState<Tile>>(
          'hexa_merge',
        );
        expect(saved!.snapshot.session.moveCount, 1);

        // When — Fresh ViewModel resumes the re-checkpointed session and plays move 2
        final resumedVm = _createHexaMergeViewModel(
          progressRepo: FakeProgressRepository(),
          seedGenerator: FakeSeedGenerator(const [999]),
          savedSessionRepo: savedSessionRepo,
        );
        final resumed = await resumedVm.start(resume: true);
        expect(resumed.canUndo, isFalse);
        final resumedAfterMoveTwo = await resumedVm.submitMove(
          Slide(moveTwoDir),
        );

        // Then — Restored RNG yields the exact same board & spawn as uninterrupted reference
        expect(resumedAfterMoveTwo.score, referenceAfterMoveTwo.score);
        expect(
          resumedAfterMoveTwo.boardView!.tiles,
          referenceAfterMoveTwo.boardView!.tiles,
        );
        expect(
          resumedAfterMoveTwo.boardView!.lastSpawnedCoord,
          referenceAfterMoveTwo.boardView!.lastSpawnedCoord,
        );
      },
    );
  });
}
