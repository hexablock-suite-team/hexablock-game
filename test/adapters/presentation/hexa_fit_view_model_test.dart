import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_fit/hexa_fit.dart';
import 'package:test/test.dart';

import '../../_support/builders/level_config_builder.dart';
import '../../_support/builders/piece_builder.dart';
import '../../_support/fakes/fake_clock.dart';
import '../../_support/fakes/fake_fit_level_catalog.dart';
import '../../_support/fakes/fake_progress_repository.dart';
import '../../_support/fakes/fake_seed_generator.dart';

const _levelId = 'fit_1';

/// Shape (0,0) (1,0) (0,1); pool #0 domino (0,0)-(1,0), #1 monomino.
/// One solution: #0 at (0,0), #1 at (0,1).
LevelConfig<PieceId> _level() => LevelConfigBuilder<PieceId>()
    .withId(_levelId)
    .withShape(CustomShape(const [Coord(0, 0), Coord(1, 0), Coord(0, 1)]))
    .withPiece(
      PieceBuilder<PieceId>()
          .cell(0, 0, const PieceId(0))
          .cell(1, 0, const PieceId(0))
          .build(),
    )
    .withPiece(PieceBuilder<PieceId>().cell(0, 0, const PieceId(1)).build())
    .build();

/// Par: 2 moves within 30 seconds.
final _goals = FakeFitLevelCatalog({
  _levelId: FitLevelGoals(parMoves: 2, parTime: const Duration(seconds: 30)),
});

typedef _FitViewModel = GameViewModel<PieceId, FitMove, FitState, FitBoardView>;

_FitViewModel _viewModel(FakeProgressRepository progress) {
  final factory = HexaFitFactory(catalog: _goals);
  return _FitViewModel(
    gameId: factory.gameId,
    factory: factory,
    startGameUseCase: StartGameUseCase<PieceId, FitMove, FitState>(
      progressRepository: progress,
      seedGenerator: FakeSeedGenerator(const [1]),
    ),
    submitMoveUseCase: SubmitMoveUseCase<PieceId, FitMove, FitState>(
      recordGameResultUseCase: RecordGameResultUseCase(
        progressRepository: progress,
      ),
    ),
    presenter: const HexaFitPresenter(),
  );
}

void main() {
  group('GameViewModel (HexaFit sociable)', () {
    test('should_start_clean_session_projecting_shape_and_pool_when_level_is_selected', () async {
      // Given
      final viewModel = _viewModel(FakeProgressRepository());

      // When
      final state = await viewModel.start(config: _level(), clock: FakeClock());

      // Then
      expect(state.gameId, 'hexa_fit');
      expect(state.moveCount, 0);
      expect(state.elapsed, Duration.zero);
      expect(state.status, GameStatus.playing);
      expect(state.supportsUndo, isTrue);
      expect(state.canUndo, isFalse);
      final board = state.boardView!;
      expect(board.shapeCoords.toSet(), {
        const Coord(0, 0),
        const Coord(1, 0),
        const Coord(0, 1),
      });
      expect(board.placedPieces, isEmpty);
      expect(board.poolPieces.map((p) => p.pieceId), [0, 1]);
      expect(board.poolPieces[0].offsets.toSet(), {
        const Coord(0, 0),
        const Coord(1, 0),
      });
      expect(board.poolPieces[1].offsets, [const Coord(0, 0)]);
      expect(board.poolPieces.map((p) => p.colorIndex), [0, 1]);
    });

    test(
      'should_move_piece_from_pool_to_board_when_placement_fits_the_shape',
      () async {
        // Given
        final viewModel = await _started(FakeProgressRepository());

        // When
        final state = await viewModel.submitMove(
          const FitPlacePiece(pieceId: PieceId(0), origin: Coord(0, 0)),
        );

        // Then
        expect(state.lastRejection, isNull);
        expect(state.moveCount, 1);
        final board = state.boardView!;
        expect(board.poolPieces.map((p) => p.pieceId), [1]);
        expect(board.placedPieces, hasLength(1));
        expect(board.placedPieces.single.pieceId, 0);
        expect(board.placedPieces.single.coords.toSet(), {
          const Coord(0, 0),
          const Coord(1, 0),
        });
        expect(board.pieceAt(const Coord(1, 0)), 0);
        expect(board.pieceAt(const Coord(0, 1)), isNull);
      },
    );

    test('should_rotate_pool_piece_clockwise_and_restore_it_after_six_rotations_when_rotated', () async {
      // Given
      final viewModel = await _started(FakeProgressRepository());
      const rotate = FitRotatePiece(pieceId: PieceId(0), steps: 1);

      // When
      final once = await viewModel.submitMove(rotate);
      for (var i = 0; i < 5; i++) {
        await viewModel.submitMove(rotate);
      }

      // Then — east neighbour (1,0) turns 60° clockwise to south-east (0,1)
      expect(once.boardView!.poolPieces[0].offsets.toSet(), {
        const Coord(0, 0),
        const Coord(0, 1),
      });
      expect(viewModel.state.boardView!.poolPieces[0].offsets.toSet(), {
        const Coord(0, 0),
        const Coord(1, 0),
      });
      expect(viewModel.state.moveCount, 6);
    });

    test('should_return_piece_to_pool_in_its_current_orientation_when_placed_piece_is_removed', () async {
      // Given
      final viewModel = await _started(FakeProgressRepository());
      await viewModel.submitMove(
        const FitRotatePiece(pieceId: PieceId(0), steps: 1),
      );
      await viewModel.submitMove(
        const FitPlacePiece(pieceId: PieceId(0), origin: Coord(0, 0)),
      );

      // When
      final state = await viewModel.submitMove(
        const FitRemovePiece(pieceId: PieceId(0)),
      );

      // Then
      final board = state.boardView!;
      expect(board.placedPieces, isEmpty);
      expect(board.poolPieces.map((p) => p.pieceId), [0, 1]);
      expect(board.poolPieces[0].offsets.toSet(), {
        const Coord(0, 0),
        const Coord(0, 1),
      });
      expect(state.moveCount, 3);
    });

    test('should_reject_and_leave_board_pool_and_moves_unchanged_when_placement_leaves_the_shape', () async {
      // Given
      final viewModel = await _started(FakeProgressRepository());
      final before = viewModel.state;

      // When — the domino's (1,0) cell would land on (2,0), outside the Shape
      final state = await viewModel.submitMove(
        const FitPlacePiece(pieceId: PieceId(0), origin: Coord(1, 0)),
      );

      // Then
      expect(state.lastRejection?.code, HexaFitRules.outOfShapeCode);
      expect(state.boardView, before.boardView);
      expect(state.moveCount, 0);
    });

    test('should_reject_and_leave_board_pool_and_moves_unchanged_when_placement_overlaps_a_piece', () async {
      // Given
      final viewModel = await _started(FakeProgressRepository());
      await viewModel.submitMove(
        const FitPlacePiece(pieceId: PieceId(0), origin: Coord(0, 0)),
      );
      final before = viewModel.state;

      // When
      final state = await viewModel.submitMove(
        const FitPlacePiece(pieceId: PieceId(1), origin: Coord(1, 0)),
      );

      // Then
      expect(state.lastRejection?.code, HexaFitRules.overlapCode);
      expect(state.boardView, before.boardView);
      expect(state.moveCount, 1);
    });

    test('should_preview_valid_inside_shape_and_invalid_off_shape_or_overlapping_when_dragging_a_pool_piece', () async {
      // Given — the monomino occupies (0,1)
      final viewModel = await _started(FakeProgressRepository());
      await viewModel.submitMove(
        const FitPlacePiece(pieceId: PieceId(1), origin: Coord(0, 1)),
      );
      final board = viewModel.state.boardView!;

      // When
      final fits = board.previewPlacement(0, const Coord(0, 0));
      final offShape = board.previewPlacement(0, const Coord(1, 0));
      final overlaps = board.previewPlacement(0, const Coord(-1, 1));
      final notInPool = board.previewPlacement(1, const Coord(0, 0));

      // Then
      expect(fits.isValid, isTrue);
      expect(fits.coords.toSet(), {const Coord(0, 0), const Coord(1, 0)});
      expect(offShape.isValid, isFalse);
      expect(offShape.coords.toSet(), {const Coord(1, 0), const Coord(2, 0)});
      expect(overlaps.isValid, isFalse);
      expect(notInPool.isEmpty, isTrue);
    });

    test('should_revert_every_accepted_move_and_rewind_move_count_when_undo_is_repeated', () async {
      // Given — three accepted moves, more than any bounded history of 1
      final viewModel = await _started(FakeProgressRepository());
      final initialBoard = viewModel.state.boardView;
      await viewModel.submitMove(
        const FitRotatePiece(pieceId: PieceId(0), steps: 1),
      );
      await viewModel.submitMove(
        const FitRotatePiece(pieceId: PieceId(0), steps: -1),
      );
      await viewModel.submitMove(
        const FitPlacePiece(pieceId: PieceId(1), origin: Coord(0, 1)),
      );

      // When
      await viewModel.undo();
      final afterOne = viewModel.state;
      await viewModel.undo();
      await viewModel.undo();

      // Then
      expect(afterOne.moveCount, 2);
      expect(afterOne.boardView!.placedPieces, isEmpty);
      expect(viewModel.state.moveCount, 0);
      expect(viewModel.state.boardView, initialBoard);
      expect(viewModel.state.canUndo, isFalse);
    });

    test('should_replay_every_undone_move_without_adding_moves_when_redo_is_repeated', () async {
      // Given — three accepted moves, all undone
      final viewModel = await _started(FakeProgressRepository());
      await viewModel.submitMove(
        const FitRotatePiece(pieceId: PieceId(0), steps: 1),
      );
      await viewModel.submitMove(
        const FitRotatePiece(pieceId: PieceId(0), steps: -1),
      );
      final afterThird = await viewModel.submitMove(
        const FitPlacePiece(pieceId: PieceId(1), origin: Coord(0, 1)),
      );
      await viewModel.undo();
      await viewModel.undo();
      await viewModel.undo();

      // When
      await viewModel.redo();
      await viewModel.redo();
      final afterRedos = await viewModel.redo();

      // Then — unlimited redo back to the post-move state; Par count unchanged
      expect(afterRedos.moveCount, 3);
      expect(afterRedos.boardView, afterThird.boardView);
      expect(afterRedos.canRedo, isFalse);
      expect(afterRedos.canUndo, isTrue);
    });

    test('should_clear_redo_history_when_a_new_move_is_accepted_after_undo', () async {
      // Given — two moves, one undone
      final viewModel = await _started(FakeProgressRepository());
      await viewModel.submitMove(
        const FitRotatePiece(pieceId: PieceId(0), steps: 1),
      );
      await viewModel.submitMove(
        const FitRotatePiece(pieceId: PieceId(0), steps: 1),
      );
      expect((await viewModel.undo()).canRedo, isTrue);

      // When
      final afterNewMove = await viewModel.submitMove(
        const FitRotatePiece(pieceId: PieceId(0), steps: -1),
      );
      final redoAttempt = await viewModel.redo();

      // Then
      expect(afterNewMove.canRedo, isFalse);
      expect(redoAttempt.moveCount, 2);
    });

    test('should_win_and_record_three_stars_when_shape_is_covered_exactly_within_par', () async {
      // Given
      final progress = FakeProgressRepository();
      final viewModel = await _started(progress);

      // When
      await _solve(viewModel);

      // Then
      expect(viewModel.state.status, GameStatus.won);
      expect(viewModel.state.boardView!.poolPieces, isEmpty);
      final record = progress.snapshot['hexa_fit']!.levelRecords[_levelId]!;
      expect(record.stars, 3);
      expect(record.bestMoves, 2);
    });

    test('should_record_two_stars_when_shape_is_covered_over_par_moves_but_within_par_time', () async {
      // Given — one extra rotation makes 3 moves against a Par of 2
      final progress = FakeProgressRepository();
      final viewModel = await _started(progress);
      await viewModel.submitMove(
        const FitRotatePiece(pieceId: PieceId(1), steps: 1),
      );

      // When
      await _solve(viewModel);

      // Then
      final record = progress.snapshot['hexa_fit']!.levelRecords[_levelId]!;
      expect(record.stars, 2);
      expect(record.bestMoves, 3);
    });

    test(
      'should_keep_the_better_stored_record_when_a_retry_is_worse',
      () async {
        // Given — a 3-star win already recorded
        final progress = FakeProgressRepository();
        final clock = FakeClock();
        final viewModel = await _started(progress, clock: clock);
        await _solve(viewModel);

        // When — retry the same level, over par in moves and time
        await viewModel.playAgain(clock: clock);
        await viewModel.submitMove(
          const FitRotatePiece(pieceId: PieceId(1), steps: 1),
        );
        clock.advance(const Duration(minutes: 5));
        await _solve(viewModel);

        // Then
        expect(viewModel.state.status, GameStatus.won);
        final record = progress.snapshot['hexa_fit']!.levelRecords[_levelId]!;
        expect(record.stars, 3);
        expect(record.bestMoves, 2);
        expect(record.bestElapsed, Duration.zero);
      },
    );
  });
}

Future<_FitViewModel> _started(
  FakeProgressRepository progress, {
  FakeClock? clock,
}) async {
  final viewModel = _viewModel(progress);
  await viewModel.start(config: _level(), clock: clock ?? FakeClock());
  return viewModel;
}

Future<void> _solve(_FitViewModel viewModel) async {
  await viewModel.submitMove(
    const FitPlacePiece(pieceId: PieceId(0), origin: Coord(0, 0)),
  );
  await viewModel.submitMove(
    const FitPlacePiece(pieceId: PieceId(1), origin: Coord(0, 1)),
  );
}
