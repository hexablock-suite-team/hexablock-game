import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_fit/hexa_fit.dart';
import 'package:hexa/domain/variants/hexa_merge/hexa_merge.dart';
import 'package:test/test.dart';

import '../../_support/builders/saved_merge_session_builder.dart';
import '../../_support/fakes/fake_clock.dart';
import '../../_support/fakes/fake_progress_repository.dart';
import '../../_support/fakes/fake_saved_session_repository.dart';
import '../../_support/fakes/fake_seed_generator.dart';
import '../../_support/fakes/in_memory_level_document_source.dart';
import '../../_support/fixtures/fit_level_document.dart';

typedef _FitViewModel = GameViewModel<PieceId, FitMove, FitState, FitBoardView>;

/// Sociable wiring for pause (`UC-007`): real timed Hexa Fit, real use cases
/// and the real catalog over fixture levels (solution: domino #0 at (0,0),
/// monomino #1 at (0,1)), timed by a [FakeClock].
final class _PausablePlay {
  final FakeProgressRepository progress = FakeProgressRepository();
  final FakeClock clock = FakeClock();
  late final CatalogLevelRepository catalog = CatalogLevelRepository(
    source: InMemoryLevelDocumentSource(numberedFitLevelDocument(2)),
    mappers: const [HexaFitLevelMapper()],
  );
  late final _FitViewModel viewModel = _buildViewModel();

  _FitViewModel _buildViewModel() {
    final factory = HexaFitFactory(
      catalog: CatalogFitLevelCatalog(repository: catalog),
    );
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

  Future<IGameConfig?> findFirstLevel() => FindLevelUseCase(
    catalogRepository: catalog,
  )((gameId: 'hexa_fit', levelId: 'fit_1'));

  Future<GameViewState<FitBoardView>> open() async {
    final config = await findFirstLevel();
    return viewModel.start(config: config, clock: clock);
  }

  Future<GameViewState<FitBoardView>> placeDomino() => viewModel.submitMove(
    const FitPlacePiece(pieceId: PieceId(0), origin: Coord(0, 0)),
  );

  Future<GameViewState<FitBoardView>> placeMonomino() => viewModel.submitMove(
    const FitPlacePiece(pieceId: PieceId(1), origin: Coord(0, 1)),
  );
}

typedef _MergeViewModel =
    GameViewModel<Tile, Slide, MergeState<Tile>, HexaMergeBoardView>;

/// Hexa Merge resumed from two 2-tiles in a row, so sliding East merges them
/// and opens a resolution feedback window (`isResolving`).
Future<_MergeViewModel> _startMergeWithPendingMerge() async {
  final saved = FakeSavedSessionRepository();
  await saved.save<MergeState<Tile>>(
    buildSavedMergeSession(
      boardRadius: 2,
      cells: <Coord, Tile>{
        const Coord(-1, 0): Tile(2),
        const Coord(0, 0): Tile(2),
      },
      moveCount: 1,
    ),
  );
  final progress = FakeProgressRepository();
  final persist = PersistSessionUseCase(savedSessionRepository: saved);
  final factory = HexaMergeFactory();
  final viewModel = _MergeViewModel(
    gameId: factory.gameId,
    factory: factory,
    startGameUseCase: StartGameUseCase<Tile, Slide, MergeState<Tile>>(
      progressRepository: progress,
      seedGenerator: FakeSeedGenerator(const [42]),
      savedSessionRepository: saved,
      persistSessionUseCase: persist,
    ),
    submitMoveUseCase: SubmitMoveUseCase<Tile, Slide, MergeState<Tile>>(
      persistSessionUseCase: persist,
    ),
    undoMoveUseCase: UndoMoveUseCase<Tile, Slide, MergeState<Tile>>(
      persistSessionUseCase: persist,
    ),
    presenter: const HexaMergePresenter(),
  );
  await viewModel.start(resume: true);
  return viewModel;
}

void main() {
  group('GameViewModel pause (UC-007)', () {
    test(
      'should_freeze_elapsed_time_when_the_clock_advances_while_paused',
      () async {
        // Given
        final play = _PausablePlay();
        await play.open();
        play.clock.advance(const Duration(seconds: 5));

        // When
        final paused = play.viewModel.pause();
        play.clock.advance(const Duration(seconds: 10));
        final whilePaused = play.viewModel.refreshElapsed();

        // Then (AC-007-1)
        expect(paused.isPaused, isTrue);
        expect(whilePaused.elapsed, const Duration(seconds: 5));
      },
    );

    test('should_refuse_moves_and_keep_the_board_when_paused', () async {
      // Given
      final play = _PausablePlay();
      await play.open();
      final paused = play.viewModel.pause();

      // When
      final afterMove = await play.placeDomino();

      // Then
      expect(afterMove, paused);
      expect(afterMove.moveCount, 0);
      expect(afterMove.boardView, paused.boardView);
    });

    test('should_accept_moves_and_tick_again_when_resumed', () async {
      // Given
      final play = _PausablePlay();
      await play.open();
      play.viewModel.pause();
      play.clock.advance(const Duration(seconds: 10));

      // When
      final resumed = play.viewModel.resume();
      play.clock.advance(const Duration(seconds: 3));
      final afterMove = await play.placeDomino();

      // Then
      expect(resumed.isPaused, isFalse);
      expect(afterMove.moveCount, 1);
      expect(afterMove.elapsed, const Duration(seconds: 3));
    });

    test('should_change_nothing_when_pausing_an_already_paused_game', () async {
      // Given
      final play = _PausablePlay();
      await play.open();
      final paused = play.viewModel.pause();
      play.clock.advance(const Duration(seconds: 4));

      // When
      final pausedAgain = play.viewModel.pause();
      final resumed = play.viewModel.resume();

      // Then (UC-007 A3)
      expect(pausedAgain, paused);
      expect(resumed.isPaused, isFalse);
    });

    test('should_not_pause_when_the_level_is_already_won', () async {
      // Given
      final play = _PausablePlay();
      await play.open();
      await play.placeDomino();
      final victory = await play.placeMonomino();

      // When
      final afterPause = play.viewModel.pause();

      // Then
      expect(victory.status, GameStatus.won);
      expect(afterPause, victory);
    });

    test('should_start_paused_when_pause_is_requested_while_loading', () async {
      // Given
      final play = _PausablePlay();
      final config = await play.findFirstLevel();
      final loading = play.viewModel.start(config: config, clock: play.clock);

      // When
      play.viewModel.pause();
      final started = await loading;
      play.clock.advance(const Duration(seconds: 10));

      // Then
      expect(started.isPaused, isTrue);
      expect(play.viewModel.refreshElapsed().elapsed, Duration.zero);
    });

    test('should_complete_the_resolution_then_pause_when_paused_during_the_feedback_window', () async {
      // Given
      final viewModel = await _startMergeWithPendingMerge();
      final afterSlide = await viewModel.submitMove(
        const Slide(HexDirection.e),
      );

      // When
      final paused = viewModel.pause();

      // Then (UC-007 A1)
      expect(afterSlide.isResolving, isTrue);
      expect(paused.isResolving, isFalse);
      expect(paused.isPaused, isTrue);
      expect(paused.moveCount, afterSlide.moveCount);
      expect(paused.score, afterSlide.score);
    });

    test('should_stay_paused_without_a_pending_resolution_when_a_move_completes_after_pausing', () async {
      // Given
      final viewModel = await _startMergeWithPendingMerge();
      final inFlight = viewModel.submitMove(const Slide(HexDirection.e));

      // When
      viewModel.pause();
      final completed = await inFlight;
      final refused = await viewModel.submitMove(const Slide(HexDirection.w));

      // Then
      expect(completed.moveCount, 2);
      expect(completed.isPaused, isTrue);
      expect(completed.isResolving, isFalse);
      expect(refused.moveCount, 2);
    });

    test('should_show_the_result_instead_of_the_pause_when_a_winning_move_completes_after_pausing', () async {
      // Given
      final play = _PausablePlay();
      await play.open();
      await play.placeDomino();
      final inFlight = play.placeMonomino();

      // When
      play.viewModel.pause();
      final completed = await inFlight;

      // Then
      expect(completed.status, GameStatus.won);
      expect(completed.isPaused, isFalse);
    });

    test(
      'should_allow_undo_only_after_resume_when_undo_is_requested_while_paused',
      () async {
        // Given
        final viewModel = await _startMergeWithPendingMerge();
        await viewModel.submitMove(const Slide(HexDirection.e));
        viewModel.completeResolution();

        // When
        final paused = viewModel.pause();
        final undoWhilePaused = await viewModel.undo();
        viewModel.resume();
        final undoAfterResume = await viewModel.undo();

        // Then
        expect(paused.canUndo, isFalse);
        expect(undoWhilePaused.moveCount, 2);
        expect(undoAfterResume.moveCount, 1);
      },
    );
  });
}
