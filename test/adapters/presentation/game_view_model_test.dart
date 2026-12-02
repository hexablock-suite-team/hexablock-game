import 'dart:async';

import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_lines/hexa_lines.dart';
import 'package:test/test.dart';

import '../../_support/builders/board_builder.dart';
import '../../_support/fakes/fake_audio_service.dart';
import '../../_support/fakes/fake_cell.dart';
import '../../_support/fakes/fake_clock.dart';
import '../../_support/fakes/fake_move.dart';
import '../../_support/fakes/fake_progress_repository.dart';
import '../../_support/fakes/fake_saved_session_repository.dart';
import '../../_support/fakes/fake_seed_generator.dart';
import '../../_support/fakes/fake_state.dart';
import '../../_support/fakes/stub_rules.dart';
import '../../_support/scenarios/engine_scenario.dart';

final Piece<HexColor> _singleCellPiece = Piece<HexColor>(<Coord, HexColor>{
  const Coord(0, 0): HexColor.cyan,
});

/// 4-cell Y-shaped piece that fits once at (0, 0) on a radius-1 board (7 cells),
/// completes zero lines, and leaves only 3 empty cells so no remaining 4-cell
/// tray piece can fit (triggering immediate `GameStatus.lost`).
final Piece<HexColor> _radiusOneDefeatPiece = Piece<HexColor>(<Coord, HexColor>{
  const Coord(0, 0): HexColor.red,
  const Coord(1, -1): HexColor.red,
  const Coord(0, 1): HexColor.red,
  const Coord(-1, 0): HexColor.red,
});

GameViewModel<HexColor, PlacePiece, LinesState, HexaLinesBoardView>
_createHexaLinesViewModel({
  required FakeProgressRepository progressRepo,
  required FakeSeedGenerator seedGenerator,
  FakeSavedSessionRepository? savedSessionRepo,
  HexaLinesFactory? factory,
  IUseCase<
    SubmitMoveInput<HexColor, PlacePiece, LinesState>,
    SubmitMoveOutput<HexColor, LinesState>
  >?
  submitMoveUseCase,
}) {
  final effectiveFactory = factory ?? HexaLinesFactory();
  final persistUseCase = savedSessionRepo == null
      ? null
      : PersistSessionUseCase(savedSessionRepository: savedSessionRepo);
  return GameViewModel<HexColor, PlacePiece, LinesState, HexaLinesBoardView>(
    gameId: effectiveFactory.gameId,
    factory: effectiveFactory,
    startGameUseCase: StartGameUseCase<HexColor, PlacePiece, LinesState>(
      progressRepository: progressRepo,
      seedGenerator: seedGenerator,
      savedSessionRepository: savedSessionRepo,
      persistSessionUseCase: persistUseCase,
    ),
    submitMoveUseCase:
        submitMoveUseCase ??
        SubmitMoveUseCase<HexColor, PlacePiece, LinesState>(
          recordGameResultUseCase: RecordGameResultUseCase(
            progressRepository: progressRepo,
          ),
          persistSessionUseCase: persistUseCase,
        ),
    presenter: const HexaLinesPresenter(),
  );
}

final class _FakeBoardPresenter
    extends IVariantPresenter<FakeState, Map<Coord, FakeCell>> {
  const _FakeBoardPresenter();

  @override
  Map<Coord, FakeCell> present(
    FakeState state, {
    List<IDomainEvent> lastEvents = const <IDomainEvent>[],
  }) => state.board.cells;
}

final class _DelayedSubmitMoveUseCase<
  TCell,
  TMove extends IMove,
  TState extends IGameState<TCell>
>
    implements
        IUseCase<
          SubmitMoveInput<TCell, TMove, TState>,
          SubmitMoveOutput<TCell, TState>
        > {
  final SubmitMoveUseCase<TCell, TMove, TState> _inner;
  final Completer<void> gate;
  int invocationCount = 0;

  _DelayedSubmitMoveUseCase({
    required this.gate,
    SubmitMoveUseCase<TCell, TMove, TState>? inner,
  }) : _inner = inner ?? SubmitMoveUseCase<TCell, TMove, TState>();

  @override
  Future<SubmitMoveOutput<TCell, TState>> call(
    SubmitMoveInput<TCell, TMove, TState> input,
  ) async {
    invocationCount += 1;
    await gate.future;
    return _inner(input);
  }
}

void main() {
  group('GameViewModel (HexaLines sociable)', () {
    test(
      'should_initialize_clean_session_with_empty_61_cell_board_and_three_tray_pieces_when_started',
      () async {
        // Given
        final progressRepo = FakeProgressRepository();
        final seedGenerator = FakeSeedGenerator(const [42]);
        final viewModel = _createHexaLinesViewModel(
          progressRepo: progressRepo,
          seedGenerator: seedGenerator,
        );
        final observed = <GameViewState<HexaLinesBoardView>>[];
        viewModel.addListener(observed.add);

        // When
        final state = await viewModel.start();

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
        expect(viewModel.state, state);
        expect(observed, isNotEmpty);
        expect(progressRepo.saveCount, 0);
      },
    );

    test(
      'should_deal_identical_initial_tray_pieces_when_started_with_same_seed',
      () async {
        // Given
        final firstVm = _createHexaLinesViewModel(
          progressRepo: FakeProgressRepository(),
          seedGenerator: FakeSeedGenerator(const [202607]),
        );
        final secondVm = _createHexaLinesViewModel(
          progressRepo: FakeProgressRepository(),
          seedGenerator: FakeSeedGenerator(const [202607]),
        );

        // When
        final first = await firstVm.start();
        final second = await secondVm.start();

        // Then
        expect(first.boardView!.tray, second.boardView!.tray);
      },
    );

    test(
      'should_load_best_score_from_progress_without_mutating_repository_when_progress_exists',
      () async {
        // Given
        final existing = Progress.highScore('hexa_lines', 4200);
        final progressRepo = FakeProgressRepository(
          initial: <String, Progress>{'hexa_lines': existing},
        );
        final viewModel = _createHexaLinesViewModel(
          progressRepo: progressRepo,
          seedGenerator: FakeSeedGenerator(const [7]),
        );

        // When
        final state = await viewModel.start();

        // Then
        expect(state.score, 0);
        expect(state.bestScore, 4200);
        expect(state.isNewBest, isFalse);
        expect(state.persistenceWarningCode, isNull);
        expect(progressRepo.saveCount, 0);
        expect(progressRepo.snapshot, <String, Progress>{
          'hexa_lines': existing,
        });
      },
    );

    test(
      'should_surface_persistence_warning_and_zero_best_score_when_progress_read_fails',
      () async {
        // Given
        final progressRepo = FakeProgressRepository(
          readError: StateError('storage offline'),
        );
        final viewModel = _createHexaLinesViewModel(
          progressRepo: progressRepo,
          seedGenerator: FakeSeedGenerator(const [9]),
        );

        // When
        final state = await viewModel.start();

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
        final factory = HexaLinesFactory(
          boardRadius: 4,
          catalog: <Piece<HexColor>>[_singleCellPiece],
        );
        final viewModel = _createHexaLinesViewModel(
          progressRepo: FakeProgressRepository(),
          seedGenerator: FakeSeedGenerator(const [11]),
          factory: factory,
        );
        await viewModel.start();

        // When — Place slot 0 and slot 1
        final afterFirst = await viewModel.submitMove(
          const PlacePiece(slotIndex: 0, origin: Coord(0, 0)),
        );
        final afterSecond = await viewModel.submitMove(
          const PlacePiece(slotIndex: 1, origin: Coord(1, 0)),
        );

        // Then — Slots 0 and 1 are cleared, slot 2 remains occupied, input unlocked
        expect(afterFirst.moveCount, 1);
        expect(afterFirst.score, 1);
        expect(afterFirst.isResolving, isFalse);
        expect(afterFirst.boardView!.occupiedCells[const Coord(0, 0)], HexColor.cyan);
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
        final afterThird = await viewModel.submitMove(
          const PlacePiece(slotIndex: 2, origin: Coord(-1, 1)),
        );

        // Then — All 3 tray slots refill together (BR-004-2)
        expect(afterThird.moveCount, 3);
        expect(afterThird.score, 3);
        expect(afterThird.isResolving, isFalse);
        expect(afterThird.boardView!.occupiedCells.length, 3);
        expect(afterThird.boardView!.tray.length, 3);
        expect(afterThird.boardView!.tray.every((piece) => piece != null), isTrue);
        expect(afterThird.lastEvents.whereType<TrayRefilled>(), hasLength(1));
      },
    );

    test(
      'should_clear_all_three_axes_apply_combo_score_and_lock_resolving_when_triple_line_completed',
      () async {
        // Given — Radius-2 board with all 12 outer cells of q=0, r=0, s=0 pre-placed
        final factory = HexaLinesFactory(
          boardRadius: 2,
          catalog: <Piece<HexColor>>[_singleCellPiece],
        );
        final viewModel = _createHexaLinesViewModel(
          progressRepo: FakeProgressRepository(),
          seedGenerator: FakeSeedGenerator(const [21]),
          factory: factory,
        );
        await viewModel.start();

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
          await viewModel.submitMove(
            PlacePiece(slotIndex: slot, origin: setupCoords[i]),
          );
          expect(viewModel.state.isResolving, isFalse);
        }
        expect(viewModel.state.score, 12);
        expect(viewModel.state.boardView!.occupiedCells.length, 12);

        // When — Place center (0, 0) completing q=0, r=0, and s=0 simultaneously
        final clearedState = await viewModel.submitMove(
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
          <Coord>{
            const Coord(0, 0),
            ...setupCoords,
          },
        );
        expect(clearedState.boardView!.streak, 1);
        expect(clearedState.score, 103);
        expect(clearedState.moveCount, 13);
        expect(clearedState.isResolving, isTrue);

        // When — Concurrent move attempted while isResolving is active (UC-004 A2)
        final ignoredState = await viewModel.submitMove(
          const PlacePiece(slotIndex: 1, origin: Coord(0, 0)),
        );

        // Then — Concurrent move is ignored completely
        expect(ignoredState.moveCount, 13);
        expect(ignoredState.score, 103);
        expect(ignoredState.boardView!.occupiedCells, isEmpty);
        expect(ignoredState.isResolving, isTrue);

        // When — UI resolution window completes
        viewModel.completeResolution();
        expect(viewModel.state.isResolving, isFalse);

        final afterUnlock = await viewModel.submitMove(
          const PlacePiece(slotIndex: 1, origin: Coord(0, 0)),
        );

        // Then — Moves are accepted again after resolution completes
        expect(afterUnlock.moveCount, 14);
        expect(afterUnlock.boardView!.occupiedCells[const Coord(0, 0)], HexColor.cyan);
      },
    );

    test(
      'should_increment_streak_and_apply_streak_bonus_when_consecutive_lines_cleared',
      () async {
        // Given — Radius-2 board with two separate edge lines missing 1 cell each
        final factory = HexaLinesFactory(
          boardRadius: 2,
          catalog: <Piece<HexColor>>[_singleCellPiece],
        );
        final viewModel = _createHexaLinesViewModel(
          progressRepo: FakeProgressRepository(),
          seedGenerator: FakeSeedGenerator(const [31]),
          factory: factory,
        );
        await viewModel.start();

        // Line q=2: (2,-2), (2,-1), (2,0); Line r=2: (-2,2), (-1,2), (0,2)
        await viewModel.submitMove(
          const PlacePiece(slotIndex: 0, origin: Coord(2, -2)),
        );
        await viewModel.submitMove(
          const PlacePiece(slotIndex: 1, origin: Coord(2, -1)),
        );
        await viewModel.submitMove(
          const PlacePiece(slotIndex: 2, origin: Coord(-2, 2)),
        );
        await viewModel.submitMove(
          const PlacePiece(slotIndex: 0, origin: Coord(-1, 2)),
        );
        expect(viewModel.state.score, 4);

        // When — First clear (q=2) -> streak 1, delta = 1 + 10 * 1^2 * 1 = 11 -> 15
        final firstClear = await viewModel.submitMove(
          const PlacePiece(slotIndex: 1, origin: Coord(2, 0)),
        );
        expect(firstClear.boardView!.streak, 1);
        expect(firstClear.score, 15);
        expect(firstClear.isResolving, isTrue);
        viewModel.completeResolution();

        // When — Consecutive second clear (r=2) -> streak 2, delta = 1 + 10 * 1^2 * 2 = 21 -> 36
        final secondClear = await viewModel.submitMove(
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
        final factory = HexaLinesFactory(
          boardRadius: 4,
          catalog: <Piece<HexColor>>[_singleCellPiece],
        );
        final viewModel = _createHexaLinesViewModel(
          progressRepo: FakeProgressRepository(),
          seedGenerator: FakeSeedGenerator(const [41]),
          factory: factory,
        );
        await viewModel.start();
        await viewModel.submitMove(
          const PlacePiece(slotIndex: 0, origin: Coord(0, 0)),
        );
        final beforeInvalid = viewModel.state;

        // When — Out of bounds on radius-4 board
        final outOfBounds = await viewModel.submitMove(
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
        final overlapping = await viewModel.submitMove(
          const PlacePiece(slotIndex: 1, origin: Coord(0, 0)),
        );

        // Then
        expect(overlapping.lastRejection, Rejection.invalidMove);
        expect(overlapping.score, beforeInvalid.score);
        expect(overlapping.moveCount, beforeInvalid.moveCount);
        expect(overlapping.boardView, beforeInvalid.boardView);

        // When — Targeting empty tray slot 0
        final emptySlot = await viewModel.submitMove(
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
      'should_ignore_concurrent_move_when_async_turn_execution_is_in_flight',
      () async {
        // Given
        final gate = Completer<void>();
        final delayedUseCase =
            _DelayedSubmitMoveUseCase<HexColor, PlacePiece, LinesState>(
              gate: gate,
            );
        final factory = HexaLinesFactory(
          boardRadius: 4,
          catalog: <Piece<HexColor>>[_singleCellPiece],
        );
        final viewModel = _createHexaLinesViewModel(
          progressRepo: FakeProgressRepository(),
          seedGenerator: FakeSeedGenerator(const [51]),
          factory: factory,
          submitMoveUseCase: delayedUseCase,
        );
        await viewModel.start();

        // When — Launch first move and immediately submit a second while in-flight
        final firstFuture = viewModel.submitMove(
          const PlacePiece(slotIndex: 0, origin: Coord(0, 0)),
        );
        expect(viewModel.state.isResolving, isTrue);

        final ignoredResult = await viewModel.submitMove(
          const PlacePiece(slotIndex: 1, origin: Coord(1, 0)),
        );

        gate.complete();
        final firstResult = await firstFuture;

        // Then — Only the first move executed
        expect(delayedUseCase.invocationCount, 1);
        expect(ignoredResult.isResolving, isTrue);
        expect(firstResult.moveCount, 1);
        expect(firstResult.isResolving, isFalse);
        expect(firstResult.boardView!.occupiedCells.containsKey(const Coord(0, 0)), isTrue);
        expect(firstResult.boardView!.occupiedCells.containsKey(const Coord(1, 0)), isFalse);
      },
    );

    test(
      'should_preserve_exact_prior_view_state_and_set_error_code_when_turn_throws_unexpected_exception',
      () async {
        // Given — Generic fake variant to test UC-004 E1 exception safety
        final factory = StubVariantFactory<FakeCell, FakeMove, FakeState>(
          gameId: 'fault_variant',
          mode: GameMode.endless,
          rulesBuilder: (rng) => StubRules(rng: rng),
          scoring: const FixedScoringPolicy(20),
          initialStateBuilder: (_) =>
              FakeState(board: BoardBuilder.hex<FakeCell>(radius: 1).build()),
        );
        final viewModel =
            GameViewModel<FakeCell, FakeMove, FakeState, Map<Coord, FakeCell>>(
              gameId: factory.gameId,
              factory: factory,
              startGameUseCase: StartGameUseCase<FakeCell, FakeMove, FakeState>(
                progressRepository: FakeProgressRepository(
                  initial: <String, Progress>{
                    'fault_variant': Progress.highScore('fault_variant', 500),
                  },
                ),
                seedGenerator: FakeSeedGenerator(const [61]),
              ),
              submitMoveUseCase:
                  const SubmitMoveUseCase<FakeCell, FakeMove, FakeState>(),
              presenter: const _FakeBoardPresenter(),
            );
        await viewModel.start();
        final beforeFailure = await viewModel.submitMove(
          const FakeMove.place(Coord(0, 0), 'X'),
        );

        // When — Turn execution throws an unexpected StateError
        final afterFailure = await viewModel.submitMove(
          const FakeMove.throwInApply(),
        );

        // Then — Exact prior game state preserved and errorCode set
        expect(afterFailure.errorCode, GameErrorCodes.unexpectedTurnError);
        expect(afterFailure.isResolving, isFalse);
        expect(afterFailure.lastRejection, isNull);
        expect(afterFailure.score, beforeFailure.score);
        expect(afterFailure.bestScore, beforeFailure.bestScore);
        expect(afterFailure.moveCount, beforeFailure.moveCount);
        expect(afterFailure.status, beforeFailure.status);
        expect(afterFailure.boardView, beforeFailure.boardView);
        expect(afterFailure.lastEvents, beforeFailure.lastEvents);
      },
    );

    test(
      'should_transition_to_lost_and_update_monotonic_progress_when_no_remaining_piece_fits_on_board',
      () async {
        // Given — Radius-1 board with 4-cell Y-piece (scores 4, beats prior best 2)
        final factory = HexaLinesFactory(
          boardRadius: 1,
          catalog: <Piece<HexColor>>[_radiusOneDefeatPiece],
        );
        final progressRepo = FakeProgressRepository(
          initial: <String, Progress>{
            'hexa_lines': Progress.highScore('hexa_lines', 2),
          },
        );
        final viewModel = _createHexaLinesViewModel(
          progressRepo: progressRepo,
          seedGenerator: FakeSeedGenerator(const [71]),
          factory: factory,
        );
        await viewModel.start();

        // When — Place piece at (0, 0), leaving 3 empty cells where no 4-cell piece fits
        final newRecordState = await viewModel.submitMove(
          const PlacePiece(slotIndex: 0, origin: Coord(0, 0)),
        );

        // Then — Defeat declared, bestScore updated monotonically to 4, isNewBest flagged
        expect(newRecordState.status, GameStatus.lost);
        expect(newRecordState.score, 4);
        expect(newRecordState.bestScore, 4);
        expect(newRecordState.isNewBest, isTrue);
        expect(newRecordState.persistenceWarningCode, isNull);
        expect(newRecordState.lastEvents.whereType<GameOver>(), hasLength(1));
        expect(progressRepo.saveCount, 1);
        expect(progressRepo.snapshot['hexa_lines']!.bestScore, 4);

        // Given — Second session with higher stored best (100 > 4)
        final higherRepo = FakeProgressRepository(
          initial: <String, Progress>{
            'hexa_lines': Progress.highScore('hexa_lines', 100),
          },
        );
        final secondVm = _createHexaLinesViewModel(
          progressRepo: higherRepo,
          seedGenerator: FakeSeedGenerator(const [72]),
          factory: factory,
        );
        await secondVm.start();

        // When
        final lowerScoreState = await secondVm.submitMove(
          const PlacePiece(slotIndex: 0, origin: Coord(0, 0)),
        );

        // Then — BR-G3: prior best 100 preserved and isNewBest remains false
        expect(lowerScoreState.status, GameStatus.lost);
        expect(lowerScoreState.score, 4);
        expect(lowerScoreState.bestScore, 100);
        expect(lowerScoreState.isNewBest, isFalse);
        expect(lowerScoreState.persistenceWarningCode, isNull);
        expect(higherRepo.snapshot['hexa_lines']!.bestScore, 100);
      },
    );

    test(
      'should_preserve_terminal_lost_state_and_set_warning_when_progress_save_fails_on_defeat',
      () async {
        // Given
        final factory = HexaLinesFactory(
          boardRadius: 1,
          catalog: <Piece<HexColor>>[_radiusOneDefeatPiece],
        );
        final progressRepo = FakeProgressRepository(
          initial: <String, Progress>{
            'hexa_lines': Progress.highScore('hexa_lines', 2),
          },
          writeError: StateError('disk write error'),
        );
        final viewModel = _createHexaLinesViewModel(
          progressRepo: progressRepo,
          seedGenerator: FakeSeedGenerator(const [81]),
          factory: factory,
        );
        await viewModel.start();

        // When
        final lostState = await viewModel.submitMove(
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
        expect(viewModel.state, lostState);
        expect(lostState.boardView!.occupiedCells.length, 4);

        // Verify engine itself stayed in terminal GameOver phase
        final postDefeat = await viewModel.submitMove(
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
        final factory = HexaLinesFactory(
          boardRadius: 1,
          catalog: <Piece<HexColor>>[_radiusOneDefeatPiece],
        );
        final progressRepo = FakeProgressRepository();
        final seedGenerator = FakeSeedGenerator(const [91, 92]);
        final viewModel = _createHexaLinesViewModel(
          progressRepo: progressRepo,
          seedGenerator: seedGenerator,
          factory: factory,
        );
        await viewModel.start();
        final endedState = await viewModel.submitMove(
          const PlacePiece(slotIndex: 0, origin: Coord(0, 0)),
        );
        expect(endedState.status, GameStatus.lost);
        expect(endedState.isNewBest, isTrue);
        expect(endedState.bestScore, 4);

        // When — Trigger playAgain()
        final restarted = await viewModel.playAgain();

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
        expect(restarted.boardView!.tray.every((piece) => piece != null), isTrue);
        expect(seedGenerator.callCount, 2);
      },
    );

    test(
      'should_not_save_session_when_started_without_making_any_move',
      () async {
        // Given
        final savedSessionRepo = FakeSavedSessionRepository();
        final viewModel = _createHexaLinesViewModel(
          progressRepo: FakeProgressRepository(),
          seedGenerator: FakeSeedGenerator(const [1001]),
          savedSessionRepo: savedSessionRepo,
        );

        // When
        final state = await viewModel.start();

        // Then
        expect(state.moveCount, 0);
        expect(savedSessionRepo.saveCount, 0);
        expect(await savedSessionRepo.hasSavedSession('hexa_lines'), isFalse);
      },
    );

    test(
      'should_auto_save_after_valid_move_and_restore_exact_state_when_resumed',
      () async {
        // Given — Play through a line clear so board, tray, streak, score, and moveCount are non-trivial
        final factory = HexaLinesFactory(
          boardRadius: 2,
          catalog: <Piece<HexColor>>[_singleCellPiece],
        );
        final progressRepo = FakeProgressRepository();
        final savedSessionRepo = FakeSavedSessionRepository();
        final firstVm = _createHexaLinesViewModel(
          progressRepo: progressRepo,
          seedGenerator: FakeSeedGenerator(const [505]),
          savedSessionRepo: savedSessionRepo,
          factory: factory,
        );
        await firstVm.start();
        await firstVm.submitMove(
          const PlacePiece(slotIndex: 0, origin: Coord(2, -2)),
        );
        await firstVm.submitMove(
          const PlacePiece(slotIndex: 1, origin: Coord(2, -1)),
        );
        // Clear line q=2 to reach streak 1, leaving slot 2 unoccupied on next turn
        final beforeExit = await firstVm.submitMove(
          const PlacePiece(slotIndex: 2, origin: Coord(2, 0)),
        );
        firstVm.completeResolution();
        // Place one more piece so board is non-empty and tray slot 0 is null
        final savedState = await firstVm.submitMove(
          const PlacePiece(slotIndex: 0, origin: Coord(0, 0)),
        );
        expect(beforeExit.boardView!.streak, 1);
        expect(await savedSessionRepo.hasSavedSession('hexa_lines'), isTrue);

        // When — A fresh GameViewModel resumes the saved session
        final resumeSeedGenerator = FakeSeedGenerator(const [999]);
        final resumedVm = _createHexaLinesViewModel(
          progressRepo: progressRepo,
          seedGenerator: resumeSeedGenerator,
          savedSessionRepo: savedSessionRepo,
          factory: factory,
        );
        final resumedState = await resumedVm.start(resume: true);

        // Then — Exact board, tray, streak, score, and moveCount restored without consuming a new seed
        expect(resumedState.score, savedState.score);
        expect(resumedState.moveCount, savedState.moveCount);
        expect(resumedState.status, GameStatus.playing);
        expect(resumedState.boardView, savedState.boardView);
        expect(resumeSeedGenerator.callCount, 0);
        expect(
          (await savedSessionRepo.load<LinesState>('hexa_lines'))!.seed,
          505,
        );
      },
    );

    test(
      'should_discard_saved_session_and_start_fresh_when_start_called_with_resume_false_or_play_again',
      () async {
        // Given
        final factory = HexaLinesFactory(
          boardRadius: 4,
          catalog: <Piece<HexColor>>[_singleCellPiece],
        );
        final savedSessionRepo = FakeSavedSessionRepository();
        final seedGenerator = FakeSeedGenerator(const [601, 602, 603]);
        final viewModel = _createHexaLinesViewModel(
          progressRepo: FakeProgressRepository(),
          seedGenerator: seedGenerator,
          savedSessionRepo: savedSessionRepo,
          factory: factory,
        );
        await viewModel.start();
        await viewModel.submitMove(
          const PlacePiece(slotIndex: 0, origin: Coord(0, 0)),
        );
        expect(await savedSessionRepo.hasSavedSession('hexa_lines'), isTrue);

        // When — Start fresh with resume: false
        final fresh = await viewModel.start(resume: false);

        // Then
        expect(await savedSessionRepo.hasSavedSession('hexa_lines'), isFalse);
        expect(fresh.score, 0);
        expect(fresh.moveCount, 0);
        expect(fresh.boardView!.occupiedCells, isEmpty);
        expect(seedGenerator.callCount, 2);

        // Given — Play one move again to save another checkpoint with seed 602
        await viewModel.submitMove(
          const PlacePiece(slotIndex: 0, origin: Coord(0, 0)),
        );
        expect(await savedSessionRepo.hasSavedSession('hexa_lines'), isTrue);
        expect(
          (await savedSessionRepo.load<LinesState>('hexa_lines'))!.seed,
          602,
        );

        // When — playAgain() called
        final playedAgain = await viewModel.playAgain();

        // Then — Saved session discarded and fresh game started with seed 603
        expect(await savedSessionRepo.hasSavedSession('hexa_lines'), isFalse);
        expect(playedAgain.score, 0);
        expect(playedAgain.moveCount, 0);
        expect(playedAgain.boardView!.occupiedCells, isEmpty);
        expect(seedGenerator.callCount, 3);
      },
    );

    test(
      'should_delete_saved_session_when_session_reaches_defeat',
      () async {
        // Given
        final factory = HexaLinesFactory(
          boardRadius: 1,
          catalog: <Piece<HexColor>>[_radiusOneDefeatPiece],
        );
        final savedSessionRepo = FakeSavedSessionRepository();
        final viewModel = _createHexaLinesViewModel(
          progressRepo: FakeProgressRepository(),
          seedGenerator: FakeSeedGenerator(const [701]),
          savedSessionRepo: savedSessionRepo,
          factory: factory,
        );
        await viewModel.start();

        // Pre-seed an existing saved session to confirm terminal defeat deletes it
        await savedSessionRepo.save<LinesState>(
          SavedSession<LinesState>(
            gameId: 'hexa_lines',
            seed: 701,
            snapshot: GameSnapshot<LinesState>(
              session: GameSession<LinesState>(
                state: LinesState(
                  board: HexBoard<HexColor>.hexagon(radius: 1),
                  tray: <Piece<HexColor>?>[
                    _radiusOneDefeatPiece,
                    _radiusOneDefeatPiece,
                    _radiusOneDefeatPiece,
                  ],
                ),
                score: Score.zero,
                status: GameStatus.playing,
                moveCount: 0,
              ),
            ),
          ),
        );
        expect(await savedSessionRepo.hasSavedSession('hexa_lines'), isTrue);

        // When — Trigger immediate defeat
        final lost = await viewModel.submitMove(
          const PlacePiece(slotIndex: 0, origin: Coord(0, 0)),
        );

        // Then
        expect(lost.status, GameStatus.lost);
        expect(await savedSessionRepo.hasSavedSession('hexa_lines'), isFalse);
        expect(await savedSessionRepo.load<LinesState>('hexa_lines'), isNull);
      },
    );

    test(
      'should_surface_session_save_failed_warning_and_keep_state_synced_when_checkpoint_throws',
      () async {
        // Given
        final factory = HexaLinesFactory(
          boardRadius: 4,
          catalog: <Piece<HexColor>>[_singleCellPiece],
        );
        final savedSessionRepo = FakeSavedSessionRepository(
          writeError: StateError('disk full'),
        );
        final viewModel = _createHexaLinesViewModel(
          progressRepo: FakeProgressRepository(),
          seedGenerator: FakeSeedGenerator(const [801]),
          savedSessionRepo: savedSessionRepo,
          factory: factory,
        );
        await viewModel.start();

        // When
        final afterMove = await viewModel.submitMove(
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
        expect(afterMove.boardView!.occupiedCells[const Coord(0, 0)], HexColor.cyan);
        expect(viewModel.state, afterMove);

        // When — Storage recovers on the next move
        savedSessionRepo.writeError = null;
        final recovered = await viewModel.submitMove(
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
  });

  group('HexaLinesPresenter', () {
    test(
      'should_report_resolution_feedback_only_when_events_include_line_cleared',
      () {
        // Given
        const presenter = HexaLinesPresenter();
        final line = Line(
          axis: LineAxis.q,
          index: 0,
          coords: const <Coord>[Coord(0, -1), Coord(0, 0), Coord(0, 1)],
        );

        // When / Then
        expect(
          presenter.hasResolutionFeedback(const <IDomainEvent>[
            PiecePlaced(slotIndex: 0, origin: Coord(0, 0), cellCount: 1),
          ]),
          isFalse,
        );
        expect(
          presenter.hasResolutionFeedback(<IDomainEvent>[
            const PiecePlaced(slotIndex: 0, origin: Coord(0, 0), cellCount: 1),
            LineCleared(line),
          ]),
          isTrue,
        );
      },
    );
    test(
      'should_validate_piece_placement_using_domain_board_rules_when_checking_can_place',
      () {
        // Given
        final singlePiece = Piece<HexColor>(<Coord, HexColor>{
          const Coord(0, 0): HexColor.cyan,
        });
        final twoCellPiece = Piece<HexColor>(<Coord, HexColor>{
          const Coord(0, 0): HexColor.red,
          const Coord(1, 0): HexColor.red,
        });
        final board = HexBoard<HexColor>.hexagon(
          radius: 4,
          cells: <Coord, HexColor>{const Coord(0, 0): HexColor.blue},
        );
        final linesState = LinesState(
          board: board,
          tray: <Piece<HexColor>?>[singlePiece, null, twoCellPiece],
          streak: 2,
        );
        const presenter = HexaLinesPresenter();

        // When
        final view = presenter.present(linesState);

        // Then
        expect(view.boardRadius, 4);
        expect(view.streak, 2);
        expect(view.occupiedCells, <Coord, HexColor>{
          const Coord(0, 0): HexColor.blue,
        });
        // Valid empty cell
        expect(presenter.canPlace(linesState, 0, const Coord(1, 0)), isTrue);
        expect(view.canPlace(0, const Coord(1, 0)), isTrue);
        // Overlapping occupied cell
        expect(presenter.canPlace(linesState, 0, const Coord(0, 0)), isFalse);
        expect(view.canPlace(0, const Coord(0, 0)), isFalse);
        // Empty tray slot & out-of-range slot index
        expect(presenter.canPlace(linesState, 1, const Coord(1, 0)), isFalse);
        expect(view.canPlace(1, const Coord(1, 0)), isFalse);
        expect(view.canPlace(-1, const Coord(1, 0)), isFalse);
        expect(view.canPlace(3, const Coord(1, 0)), isFalse);
        // Overflowing right edge of radius-4 board (q=4, r=0 plus offset (1,0) -> (5,0) out of bounds)
        expect(presenter.canPlace(linesState, 2, const Coord(4, 0)), isFalse);
        expect(view.canPlace(2, const Coord(4, 0)), isFalse);
        // Exact edge fit (q=3, r=0 plus offset (1,0) -> (4,0) inside bounds)
        expect(presenter.canPlace(linesState, 2, const Coord(3, 0)), isTrue);
        expect(view.canPlace(2, const Coord(3, 0)), isTrue);
      },
    );
  });

  group('GameViewModel generic undo', () {
    test('should_expose_no_undo_or_redo_and_ignore_redo_when_variant_is_not_undoable', () async {
      // Given — Hexa Lines after one accepted move
      final linesVm = _createHexaLinesViewModel(
        progressRepo: FakeProgressRepository(),
        seedGenerator: FakeSeedGenerator(const [42]),
      );
      await linesVm.start();
      final afterMove = await linesVm.submitMove(
        const PlacePiece(slotIndex: 0, origin: Coord(0, 0)),
      );
      linesVm.completeResolution();

      // When
      final afterRedo = await linesVm.redo();

      // Then
      expect(afterMove.moveCount, 1);
      expect(afterRedo.supportsUndo, isFalse);
      expect(afterRedo.canUndo, isFalse);
      expect(afterRedo.canRedo, isFalse);
      expect(afterRedo.moveCount, 1);
      expect(afterRedo.boardView, afterMove.boardView);
    });

    test(
      'should_expose_supports_undo_matching_variant_capability_when_started',
      () async {
        // Given
        final linesVm = _createHexaLinesViewModel(
          progressRepo: FakeProgressRepository(),
          seedGenerator: FakeSeedGenerator(const [42]),
        );
        final undoableFactory =
            StubVariantFactory<FakeCell, FakeMove, FakeState>(
              gameId: 'fake_undoable',
              mode: GameMode.endless,
              rulesBuilder: (rng) => StubRules(rng: rng),
              scoring: const FixedScoringPolicy(10),
              initialStateBuilder: (_) => FakeState(
                board: BoardBuilder.hex<FakeCell>(radius: 1).build(),
              ),
              historyBuilder: () =>
                  BoundedUndoHistory<FakeState>(limit: 1, allowRedo: false),
            );
        final undoableVm =
            GameViewModel<
              FakeCell,
              FakeMove,
              FakeState,
              Map<Coord, FakeCell>
            >(
              gameId: undoableFactory.gameId,
              factory: undoableFactory,
              startGameUseCase: StartGameUseCase<FakeCell, FakeMove, FakeState>(
                progressRepository: FakeProgressRepository(),
                seedGenerator: FakeSeedGenerator(const [42]),
              ),
              presenter: const _FakeBoardPresenter(),
            );

        // When
        final linesState = await linesVm.start();
        final undoableState = await undoableVm.start();

        // Then
        expect(linesState.supportsUndo, isFalse);
        expect(linesState.canUndo, isFalse);
        expect(undoableState.supportsUndo, isTrue);
        expect(undoableState.canUndo, isFalse);
      },
    );

    test(
      'should_restore_prior_state_and_clear_transient_feedback_when_undo_succeeds',
      () async {
        // Given
        final savedSessionRepo = FakeSavedSessionRepository();
        final persistUseCase = PersistSessionUseCase(
          savedSessionRepository: savedSessionRepo,
        );
        final factory = StubVariantFactory<FakeCell, FakeMove, FakeState>(
          gameId: 'fake_undoable',
          mode: GameMode.endless,
          rulesBuilder: (rng) => StubRules(rng: rng),
          scoring: const FixedScoringPolicy(25),
          initialStateBuilder: (_) =>
              FakeState(board: BoardBuilder.hex<FakeCell>(radius: 1).build()),
          historyBuilder: () =>
              BoundedUndoHistory<FakeState>(limit: 1, allowRedo: false),
        );
        final viewModel =
            GameViewModel<
              FakeCell,
              FakeMove,
              FakeState,
              _ProjectedFakeBoardView
            >(
              gameId: factory.gameId,
              factory: factory,
              startGameUseCase: StartGameUseCase<FakeCell, FakeMove, FakeState>(
                progressRepository: FakeProgressRepository(),
                seedGenerator: FakeSeedGenerator(const [77]),
                savedSessionRepository: savedSessionRepo,
                persistSessionUseCase: persistUseCase,
              ),
              submitMoveUseCase:
                  SubmitMoveUseCase<FakeCell, FakeMove, FakeState>(
                    persistSessionUseCase: persistUseCase,
                  ),
              undoMoveUseCase: UndoMoveUseCase<FakeCell, FakeMove, FakeState>(
                persistSessionUseCase: persistUseCase,
              ),
              presenter: const _ProjectedFakePresenter(),
            );
        await viewModel.start();

        // Execute valid move -> rejection -> unexpected error so all transient
        // feedback fields are populated before undo.
        final afterPlace = await viewModel.submitMove(
          const FakeMove.place(Coord(0, 0), 'A'),
        );
        expect(afterPlace.moveCount, 1);
        expect(afterPlace.score, 25);
        expect(afterPlace.canUndo, isTrue);
        expect(afterPlace.boardView!.lastEvents, isNotEmpty);

        final afterReject = await viewModel.submitMove(
          const FakeMove.invalid(),
        );
        expect(afterReject.lastRejection, isNotNull);

        final afterError = await viewModel.submitMove(
          const FakeMove.throwInApply(),
        );
        expect(afterError.errorCode, GameErrorCodes.unexpectedTurnError);

        // When
        final undone = await viewModel.undo();

        // Then
        expect(undone.supportsUndo, isTrue);
        expect(undone.canUndo, isFalse);
        expect(undone.canRedo, isFalse);
        expect(undone.moveCount, 0);
        expect(undone.score, 0);
        expect(undone.status, GameStatus.playing);
        expect(undone.isResolving, isFalse);
        expect(undone.lastRejection, isNull);
        expect(undone.lastEvents, isEmpty);
        expect(undone.errorCode, isNull);
        expect(undone.persistenceWarningCode, isNull);
        expect(undone.boardView!.cells, isEmpty);
        expect(undone.boardView!.lastEvents, isEmpty);
        expect(await savedSessionRepo.hasSavedSession('fake_undoable'), isFalse);
      },
    );

    test(
      'should_surface_session_save_failed_warning_non_blockingly_when_undo_checkpoint_resync_fails',
      () async {
        // Given
        final savedSessionRepo = FakeSavedSessionRepository();
        final persistUseCase = PersistSessionUseCase(
          savedSessionRepository: savedSessionRepo,
        );
        final factory = StubVariantFactory<FakeCell, FakeMove, FakeState>(
          gameId: 'fake_undoable',
          mode: GameMode.endless,
          rulesBuilder: (rng) => StubRules(rng: rng),
          scoring: const FixedScoringPolicy(10),
          initialStateBuilder: (_) =>
              FakeState(board: BoardBuilder.hex<FakeCell>(radius: 1).build()),
          historyBuilder: () =>
              BoundedUndoHistory<FakeState>(limit: 2, allowRedo: false),
        );
        final viewModel =
            GameViewModel<
              FakeCell,
              FakeMove,
              FakeState,
              Map<Coord, FakeCell>
            >(
              gameId: factory.gameId,
              factory: factory,
              startGameUseCase: StartGameUseCase<FakeCell, FakeMove, FakeState>(
                progressRepository: FakeProgressRepository(),
                seedGenerator: FakeSeedGenerator(const [77]),
                savedSessionRepository: savedSessionRepo,
                persistSessionUseCase: persistUseCase,
              ),
              submitMoveUseCase:
                  SubmitMoveUseCase<FakeCell, FakeMove, FakeState>(
                    persistSessionUseCase: persistUseCase,
                  ),
              undoMoveUseCase: UndoMoveUseCase<FakeCell, FakeMove, FakeState>(
                persistSessionUseCase: persistUseCase,
              ),
              presenter: const _FakeBoardPresenter(),
            );
        await viewModel.start();
        await viewModel.submitMove(const FakeMove.place(Coord(0, 0), 'A'));
        await viewModel.submitMove(const FakeMove.place(Coord(1, 0), 'B'));

        // When — First undo hits storage write error
        savedSessionRepo.writeError = StateError('disk full');
        final firstUndo = await viewModel.undo();

        // Then
        expect(firstUndo.moveCount, 1);
        expect(firstUndo.score, 10);
        expect(firstUndo.canUndo, isTrue);
        expect(
          firstUndo.persistenceWarningCode,
          GameWarningCodes.sessionSaveFailed,
        );

        // When — Storage recovers and second undo succeeds
        savedSessionRepo.writeError = null;
        final secondUndo = await viewModel.undo();

        // Then
        expect(secondUndo.moveCount, 0);
        expect(secondUndo.score, 0);
        expect(secondUndo.canUndo, isFalse);
        expect(secondUndo.persistenceWarningCode, isNull);
      },
    );

    test(
      'should_ignore_undo_when_loading_resolving_empty_history_or_terminal',
      () async {
        // Given
        final factory = StubVariantFactory<FakeCell, FakeMove, FakeState>(
          gameId: 'fake_undoable',
          mode: GameMode.endless,
          rulesBuilder: (rng) => StubRules(rng: rng),
          scoring: const FixedScoringPolicy(10),
          initialStateBuilder: (_) =>
              FakeState(board: BoardBuilder.hex<FakeCell>(radius: 1).build()),
          historyBuilder: () =>
              BoundedUndoHistory<FakeState>(limit: 2, allowRedo: false),
        );
        final viewModel =
            GameViewModel<
              FakeCell,
              FakeMove,
              FakeState,
              _ProjectedFakeBoardView
            >(
              gameId: factory.gameId,
              factory: factory,
              startGameUseCase: StartGameUseCase<FakeCell, FakeMove, FakeState>(
                progressRepository: FakeProgressRepository(),
                seedGenerator: FakeSeedGenerator(const [99]),
              ),
              presenter: const _ProjectedFakePresenter(resolveOnEvent: true),
            );

        // When / Then — Before start (isLoading == true, no running game)
        final beforeStart = await viewModel.undo();
        expect(beforeStart.isLoading, isTrue);

        // When / Then — Immediately after start (canUndo == false)
        final started = await viewModel.start();
        expect(started.supportsUndo, isTrue);
        expect(started.canUndo, isFalse);
        final afterEmptyUndo = await viewModel.undo();
        expect(afterEmptyUndo, started);

        // When / Then — During isResolving == true (UC-005 E1)
        final resolving = await viewModel.submitMove(
          const FakeMove.place(Coord(0, 0), 'A'),
        );
        expect(resolving.isResolving, isTrue);
        expect(resolving.canUndo, isTrue);
        expect(resolving.moveCount, 1);
        final duringResolving = await viewModel.undo();
        expect(duringResolving.moveCount, 1);
        expect(duringResolving.isResolving, isTrue);

        // Complete resolution -> move to terminal Victory (UC-005 E1)
        viewModel.completeResolution();
        final won = await viewModel.submitMove(const FakeMove.win());
        viewModel.completeResolution();
        expect(won.status, GameStatus.won);
        expect(viewModel.state.canUndo, isFalse);
        final afterWinUndo = await viewModel.undo();
        expect(afterWinUndo.status, GameStatus.won);
        expect(afterWinUndo.moveCount, 2);

        // Restart and move to terminal Game Over (UC-005 E1)
        await viewModel.playAgain();
        final lost = await viewModel.submitMove(const FakeMove.lose());
        viewModel.completeResolution();
        expect(lost.status, GameStatus.lost);
        expect(viewModel.state.canUndo, isFalse);
        final afterLossUndo = await viewModel.undo();
        expect(afterLossUndo.status, GameStatus.lost);
        expect(afterLossUndo.moveCount, 1);
      },
    );

    test(
      'should_start_with_supports_undo_true_and_can_undo_false_when_resuming_saved_session',
      () async {
        // Given — Play 1 move so a SavedSession checkpoint exists
        final savedSessionRepo = FakeSavedSessionRepository();
        final persistUseCase = PersistSessionUseCase(
          savedSessionRepository: savedSessionRepo,
        );
        final factory = StubVariantFactory<FakeCell, FakeMove, FakeState>(
          gameId: 'fake_undoable',
          mode: GameMode.endless,
          rulesBuilder: (rng) => StubRules(rng: rng),
          scoring: const FixedScoringPolicy(15),
          initialStateBuilder: (_) =>
              FakeState(board: BoardBuilder.hex<FakeCell>(radius: 1).build()),
          historyBuilder: () =>
              BoundedUndoHistory<FakeState>(limit: 1, allowRedo: false),
        );
        final firstVm =
            GameViewModel<
              FakeCell,
              FakeMove,
              FakeState,
              Map<Coord, FakeCell>
            >(
              gameId: factory.gameId,
              factory: factory,
              startGameUseCase: StartGameUseCase<FakeCell, FakeMove, FakeState>(
                progressRepository: FakeProgressRepository(),
                seedGenerator: FakeSeedGenerator(const [123]),
                savedSessionRepository: savedSessionRepo,
                persistSessionUseCase: persistUseCase,
              ),
              submitMoveUseCase:
                  SubmitMoveUseCase<FakeCell, FakeMove, FakeState>(
                    persistSessionUseCase: persistUseCase,
                  ),
              undoMoveUseCase: UndoMoveUseCase<FakeCell, FakeMove, FakeState>(
                persistSessionUseCase: persistUseCase,
              ),
              presenter: const _FakeBoardPresenter(),
            );
        await firstVm.start();
        await firstVm.submitMove(const FakeMove.place(Coord(0, 0), 'A'));
        expect(firstVm.state.canUndo, isTrue);

        // When — Resume in a fresh ViewModel
        final resumedVm =
            GameViewModel<
              FakeCell,
              FakeMove,
              FakeState,
              Map<Coord, FakeCell>
            >(
              gameId: factory.gameId,
              factory: factory,
              startGameUseCase: StartGameUseCase<FakeCell, FakeMove, FakeState>(
                progressRepository: FakeProgressRepository(),
                seedGenerator: FakeSeedGenerator(const [999]),
                savedSessionRepository: savedSessionRepo,
                persistSessionUseCase: persistUseCase,
              ),
              submitMoveUseCase:
                  SubmitMoveUseCase<FakeCell, FakeMove, FakeState>(
                    persistSessionUseCase: persistUseCase,
                  ),
              undoMoveUseCase: UndoMoveUseCase<FakeCell, FakeMove, FakeState>(
                persistSessionUseCase: persistUseCase,
              ),
              presenter: const _FakeBoardPresenter(),
            );
        final resumed = await resumedVm.start(resume: true);

        // Then — Restored board/score/moveCount, supportsUndo true, canUndo false
        expect(resumed.moveCount, 1);
        expect(resumed.score, 15);
        expect(resumed.boardView![const Coord(0, 0)], const FakeCell('A'));
        expect(resumed.supportsUndo, isTrue);
        expect(resumed.canUndo, isFalse);

        final afterUndoAttempt = await resumedVm.undo();
        expect(afterUndoAttempt.moveCount, 1);
      },
    );
  });

  group('GameViewModel audio & observer lifecycle', () {
    test(
      'should_play_invalid_move_cue_when_any_variant_returns_domain_rejection',
      () async {
        // Given — HexaLines ViewModel and generic StubVariant ViewModel with FakeAudioService
        final audioService = FakeAudioService();
        final linesFactory = HexaLinesFactory(
          boardRadius: 4,
          catalog: <Piece<HexColor>>[_singleCellPiece],
        );
        final linesVm =
            GameViewModel<HexColor, PlacePiece, LinesState, HexaLinesBoardView>(
              gameId: linesFactory.gameId,
              factory: linesFactory,
              startGameUseCase: StartGameUseCase<HexColor, PlacePiece, LinesState>(
                progressRepository: FakeProgressRepository(),
                seedGenerator: FakeSeedGenerator(const [42]),
              ),
              presenter: const HexaLinesPresenter(),
              audioService: audioService,
            );
        await linesVm.start();

        final stubFactory = StubVariantFactory<FakeCell, FakeMove, FakeState>(
          gameId: 'fake_audio_variant',
          mode: GameMode.endless,
          rulesBuilder: (rng) => StubRules(rng: rng),
          scoring: const FixedScoringPolicy(10),
          initialStateBuilder: (_) =>
              FakeState(board: BoardBuilder.hex<FakeCell>(radius: 1).build()),
        );
        final stubVm =
            GameViewModel<FakeCell, FakeMove, FakeState, Map<Coord, FakeCell>>(
              gameId: stubFactory.gameId,
              factory: stubFactory,
              startGameUseCase: StartGameUseCase<FakeCell, FakeMove, FakeState>(
                progressRepository: FakeProgressRepository(),
                seedGenerator: FakeSeedGenerator(const [43]),
              ),
              presenter: const _FakeBoardPresenter(),
              audioService: audioService,
            );
        await stubVm.start();

        // When — Accepted move followed by domain rejections across both variants
        await linesVm.submitMove(
          const PlacePiece(slotIndex: 0, origin: Coord(0, 0)),
        );
        expect(audioService.playedCues, isEmpty);

        final linesRejected = await linesVm.submitMove(
          const PlacePiece(slotIndex: 1, origin: Coord(0, 0)),
        );
        final stubRejected = await stubVm.submitMove(const FakeMove.invalid());

        // Then
        expect(linesRejected.lastRejection, Rejection.invalidMove);
        expect(stubRejected.lastRejection, isNotNull);
        expect(audioService.playedCues, const <SoundCue>[
          SoundCue.invalidMove,
          SoundCue.invalidMove,
        ]);
      },
    );

    test(
      'should_dispose_previous_observer_when_restarting_or_disposing_view_model_and_emit_lifecycle_cues',
      () async {
        // Given
        final audioService = FakeAudioService();
        final observers = <AudioGameObserver>[];
        final factory = StubVariantFactory<FakeCell, FakeMove, FakeState>(
          gameId: 'lifecycle_audio',
          mode: GameMode.endless,
          rulesBuilder: (rng) => StubRules(rng: rng),
          scoring: const FixedScoringPolicy(10),
          initialStateBuilder: (_) =>
              FakeState(board: BoardBuilder.hex<FakeCell>(radius: 1).build()),
          historyBuilder: () =>
              BoundedUndoHistory<FakeState>(limit: 2, allowRedo: false),
        );
        final viewModel =
            GameViewModel<FakeCell, FakeMove, FakeState, Map<Coord, FakeCell>>(
              gameId: factory.gameId,
              factory: factory,
              startGameUseCase: StartGameUseCase<FakeCell, FakeMove, FakeState>(
                progressRepository: FakeProgressRepository(),
                seedGenerator: FakeSeedGenerator(const [1, 2]),
                observerFactory: (gameId) {
                  final observer = AudioGameObserver(
                    gameId: gameId,
                    audioService: audioService,
                  );
                  observers.add(observer);
                  return observer;
                },
              ),
              presenter: const _FakeBoardPresenter(),
              audioService: audioService,
            );

        await viewModel.start();
        await viewModel.submitMove(const FakeMove.place(Coord(0, 0), 'A'));
        await viewModel.undo();
        await Future<void>.delayed(Duration.zero);

        expect(observers, hasLength(1));
        expect(observers[0].isDisposed, isFalse);
        expect(audioService.playedCues, const <SoundCue>[SoundCue.undo]);

        // When — Restart via playAgain()
        await viewModel.playAgain();

        // Then — First observer unsubscribed & disposed; second active
        expect(observers, hasLength(2));
        expect(observers[0].isDisposed, isTrue);
        expect(observers[1].isDisposed, isFalse);

        // When — Trigger GameOver on second session, then dispose ViewModel
        await viewModel.submitMove(const FakeMove.lose());
        await Future<void>.delayed(Duration.zero);
        expect(audioService.playedCues, const <SoundCue>[
          SoundCue.undo,
          SoundCue.gameOver,
        ]);

        viewModel.dispose();

        // Then — Second observer also disposed
        expect(observers[1].isDisposed, isTrue);
      },
    );
  });

  group('GameViewModel pause and resume', () {
    test(
      'should_freeze_elapsed_time_and_guard_mutations_when_paused_and_resume_ticking_when_resumed',
      () async {
        // Given
        final clock = FakeClock();
        final factory = StubVariantFactory<FakeCell, FakeMove, FakeState>(
          gameId: 'fake_timed_undoable',
          mode: GameMode.endless,
          isTimed: true,
          rulesBuilder: (rng) => StubRules(rng: rng),
          scoring: const FixedScoringPolicy(10),
          initialStateBuilder: (_) =>
              FakeState(board: BoardBuilder.hex<FakeCell>(radius: 1).build()),
          historyBuilder: () =>
              BoundedUndoHistory<FakeState>(limit: 2, allowRedo: false),
        );
        final viewModel =
            GameViewModel<
              FakeCell,
              FakeMove,
              FakeState,
              Map<Coord, FakeCell>
            >(
              gameId: factory.gameId,
              factory: factory,
              startGameUseCase: StartGameUseCase<FakeCell, FakeMove, FakeState>(
                progressRepository: FakeProgressRepository(),
                seedGenerator: FakeSeedGenerator(const [42]),
              ),
              presenter: const _FakeBoardPresenter(),
            );

        final started = await viewModel.start(clock: clock);
        expect(started.isPaused, isFalse);
        expect(started.elapsed, Duration.zero);

        clock.advance(const Duration(seconds: 4));
        final afterFirstMove = await viewModel.submitMove(
          const FakeMove.place(Coord(0, 0), 'A'),
        );
        expect(afterFirstMove.moveCount, 1);
        expect(afterFirstMove.score, 10);
        expect(afterFirstMove.canUndo, isTrue);
        expect(afterFirstMove.elapsed, const Duration(seconds: 4));

        // When — Advance 2s then pause, then advance 10s while paused
        clock.advance(const Duration(seconds: 2));
        viewModel.pause();
        final pausedState = viewModel.state;
        clock.advance(const Duration(seconds: 10));

        // Then — Elapsed froze at 6s, isPaused is true, moves/undo are ignored
        expect(pausedState.isPaused, isTrue);
        expect(pausedState.elapsed, const Duration(seconds: 6));
        expect(pausedState.canUndo, isFalse);

        final moveWhilePaused = await viewModel.submitMove(
          const FakeMove.place(Coord(1, 0), 'B'),
        );
        expect(moveWhilePaused.moveCount, 1);
        expect(moveWhilePaused.score, 10);
        expect(moveWhilePaused.boardView!.containsKey(const Coord(1, 0)), isFalse);
        expect(moveWhilePaused.lastRejection, isNull);

        final undoWhilePaused = await viewModel.undo();
        expect(undoWhilePaused.moveCount, 1);

        // When — Resume and advance 3s before submitting next move
        viewModel.resume();
        expect(viewModel.state.isPaused, isFalse);
        expect(viewModel.state.elapsed, const Duration(seconds: 6));
        expect(viewModel.state.canUndo, isTrue);

        clock.advance(const Duration(seconds: 3));
        final afterResumeMove = await viewModel.submitMove(
          const FakeMove.place(Coord(1, 0), 'B'),
        );

        // Then — Only post-resume 3s accrued (6s + 3s = 9s)
        expect(afterResumeMove.isPaused, isFalse);
        expect(afterResumeMove.moveCount, 2);
        expect(afterResumeMove.score, 20);
        expect(afterResumeMove.elapsed, const Duration(seconds: 9));
      },
    );

    test(
      'should_ignore_pause_and_resume_when_not_started_or_in_terminal_status',
      () async {
        // Given
        final clock = FakeClock();
        final factory = StubVariantFactory<FakeCell, FakeMove, FakeState>(
          gameId: 'fake_timed',
          mode: GameMode.endless,
          isTimed: true,
          rulesBuilder: (rng) => StubRules(rng: rng),
          scoring: const FixedScoringPolicy(10),
          initialStateBuilder: (_) =>
              FakeState(board: BoardBuilder.hex<FakeCell>(radius: 1).build()),
        );
        final viewModel =
            GameViewModel<
              FakeCell,
              FakeMove,
              FakeState,
              Map<Coord, FakeCell>
            >(
              gameId: factory.gameId,
              factory: factory,
              startGameUseCase: StartGameUseCase<FakeCell, FakeMove, FakeState>(
                progressRepository: FakeProgressRepository(),
                seedGenerator: FakeSeedGenerator(const [42]),
              ),
              presenter: const _FakeBoardPresenter(),
            );

        // When / Then — Before start
        viewModel.pause();
        expect(viewModel.state.isPaused, isFalse);
        viewModel.resume();
        expect(viewModel.state.isPaused, isFalse);

        // Given — Reach Victory
        await viewModel.start(clock: clock);
        clock.advance(const Duration(seconds: 5));
        final won = await viewModel.submitMove(const FakeMove.win());
        expect(won.status, GameStatus.won);
        expect(won.elapsed, const Duration(seconds: 5));

        // When — Attempt pause/resume on Victory
        viewModel.pause();
        expect(viewModel.state.isPaused, isFalse);
        clock.advance(const Duration(seconds: 7));
        viewModel.resume();

        // Then — Still won, not paused, frozen timer did not restart
        expect(viewModel.state.isPaused, isFalse);
        expect(viewModel.state.status, GameStatus.won);
        expect(viewModel.state.elapsed, const Duration(seconds: 5));

        // Given — Play again and reach GameOver
        await viewModel.playAgain(clock: clock);
        clock.advance(const Duration(seconds: 2));
        final lost = await viewModel.submitMove(const FakeMove.lose());
        expect(lost.status, GameStatus.lost);
        expect(lost.elapsed, const Duration(seconds: 2));

        // When — Attempt pause/resume on GameOver
        viewModel.pause();
        expect(viewModel.state.isPaused, isFalse);
        clock.advance(const Duration(seconds: 8));
        viewModel.resume();

        // Then
        expect(viewModel.state.isPaused, isFalse);
        expect(viewModel.state.status, GameStatus.lost);
        expect(viewModel.state.elapsed, const Duration(seconds: 2));
      },
    );

    test(
      'should_reset_is_paused_to_false_when_start_or_play_again_called_while_paused',
      () async {
        // Given
        final viewModel = _createHexaLinesViewModel(
          progressRepo: FakeProgressRepository(),
          seedGenerator: FakeSeedGenerator(const [11, 22]),
        );
        await viewModel.start();
        viewModel.pause();
        expect(viewModel.state.isPaused, isTrue);

        // When
        final restarted = await viewModel.playAgain();

        // Then
        expect(restarted.isPaused, isFalse);
        expect(restarted.status, GameStatus.playing);
      },
    );

    test(
      'should_preserve_is_paused_when_complete_resolution_called_while_paused',
      () async {
        // Given
        final factory = StubVariantFactory<FakeCell, FakeMove, FakeState>(
          gameId: 'fake_resolving_pause',
          mode: GameMode.endless,
          rulesBuilder: (rng) => StubRules(rng: rng),
          scoring: const FixedScoringPolicy(10),
          initialStateBuilder: (_) =>
              FakeState(board: BoardBuilder.hex<FakeCell>(radius: 1).build()),
        );
        final viewModel =
            GameViewModel<
              FakeCell,
              FakeMove,
              FakeState,
              _ProjectedFakeBoardView
            >(
              gameId: factory.gameId,
              factory: factory,
              startGameUseCase: StartGameUseCase<FakeCell, FakeMove, FakeState>(
                progressRepository: FakeProgressRepository(),
                seedGenerator: FakeSeedGenerator(const [77]),
              ),
              presenter: const _ProjectedFakePresenter(resolveOnEvent: true),
            );
        await viewModel.start();
        final resolving = await viewModel.submitMove(
          const FakeMove.place(Coord(0, 0), 'A'),
        );
        expect(resolving.isResolving, isTrue);

        // When — Pause while UI resolution window is active (`UC-007 A1`)
        viewModel.pause();
        expect(viewModel.state.isPaused, isTrue);
        expect(viewModel.state.isResolving, isFalse);

        viewModel.completeResolution();

        // Then — Session remains paused until resume()
        expect(viewModel.state.isResolving, isFalse);
        expect(viewModel.state.isPaused, isTrue);

        viewModel.resume();
        expect(viewModel.state.isPaused, isFalse);
      },
    );

    test(
      'should_queue_pause_while_start_is_loading_complete_paused_and_resume_when_resumed',
      () async {
        // Given
        final clock = FakeClock();
        final readGate = Completer<void>();
        final progressRepo = _GatedProgressRepository(readGate);
        final factory = StubVariantFactory<FakeCell, FakeMove, FakeState>(
          gameId: 'fake_timed_loading_pause',
          mode: GameMode.endless,
          isTimed: true,
          rulesBuilder: (rng) => StubRules(rng: rng),
          scoring: const FixedScoringPolicy(10),
          initialStateBuilder: (_) =>
              FakeState(board: BoardBuilder.hex<FakeCell>(radius: 1).build()),
          historyBuilder: () =>
              BoundedUndoHistory<FakeState>(limit: 2, allowRedo: false),
        );
        final viewModel =
            GameViewModel<
              FakeCell,
              FakeMove,
              FakeState,
              Map<Coord, FakeCell>
            >(
              gameId: factory.gameId,
              factory: factory,
              startGameUseCase: StartGameUseCase<FakeCell, FakeMove, FakeState>(
                progressRepository: progressRepo,
                seedGenerator: FakeSeedGenerator(const [42]),
              ),
              presenter: const _FakeBoardPresenter(),
            );

        // When — Start loading and call pause() before start() completes
        final startFuture = viewModel.start(clock: clock);
        expect(viewModel.state.isLoading, isTrue);
        expect(viewModel.state.canPause, isTrue);

        viewModel.pause();
        expect(viewModel.state.isLoading, isTrue);
        expect(viewModel.state.isPaused, isTrue);

        readGate.complete();
        final started = await startFuture;

        // Then — Start finishes already paused; timer is frozen and moves ignored
        expect(started.isLoading, isFalse);
        expect(started.isPaused, isTrue);
        expect(started.status, GameStatus.playing);
        expect(started.canPause, isTrue);
        expect(started.elapsed, Duration.zero);

        clock.advance(const Duration(seconds: 10));
        final ignoredMove = await viewModel.submitMove(
          const FakeMove.place(Coord(0, 0), 'A'),
        );
        expect(ignoredMove.moveCount, 0);
        expect(ignoredMove.boardView, isEmpty);

        // When — Resume and advance 4s before playing
        viewModel.resume();
        expect(viewModel.state.isPaused, isFalse);
        clock.advance(const Duration(seconds: 4));
        final afterMove = await viewModel.submitMove(
          const FakeMove.place(Coord(0, 0), 'A'),
        );

        // Then — Only post-resume 4s accrued
        expect(afterMove.moveCount, 1);
        expect(afterMove.elapsed, const Duration(seconds: 4));
      },
    );
  });
}

final class _GatedProgressRepository implements IProgressRepository {
  final Completer<void> readGate;

  _GatedProgressRepository(this.readGate);

  @override
  Future<Progress?> get(String gameId) async {
    await readGate.future;
    return null;
  }

  @override
  Future<Map<String, Progress>> getAll() async => const <String, Progress>{};

  @override
  Future<void> save(Progress progress) async {}
}

final class _ProjectedFakeBoardView {
  final Map<Coord, FakeCell> cells;
  final List<IDomainEvent> lastEvents;

  _ProjectedFakeBoardView({
    required Map<Coord, FakeCell> cells,
    required List<IDomainEvent> lastEvents,
  }) : cells = Map<Coord, FakeCell>.unmodifiable(cells),
       lastEvents = List<IDomainEvent>.unmodifiable(lastEvents);
}

final class _ProjectedFakePresenter
    extends IVariantPresenter<FakeState, _ProjectedFakeBoardView> {
  final bool resolveOnEvent;

  const _ProjectedFakePresenter({this.resolveOnEvent = false});

  @override
  _ProjectedFakeBoardView present(
    FakeState state, {
    List<IDomainEvent> lastEvents = const <IDomainEvent>[],
  }) => _ProjectedFakeBoardView(
    cells: state.board.cells,
    lastEvents: lastEvents,
  );

  @override
  bool hasResolutionFeedback(List<IDomainEvent> events) =>
      resolveOnEvent && events.isNotEmpty;
}
