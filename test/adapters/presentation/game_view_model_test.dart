import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_lines/hexa_lines.dart';
import 'package:test/test.dart';

import '../../_support/fakes/fake_progress_repository.dart';
import '../../_support/fakes/fake_seed_generator.dart';

GameViewModel<HexColor, PlacePiece, LinesState, HexaLinesBoardView>
_createHexaLinesViewModel({
  required FakeProgressRepository progressRepo,
  required FakeSeedGenerator seedGenerator,
}) {
  final factory = HexaLinesFactory();
  return GameViewModel<HexColor, PlacePiece, LinesState, HexaLinesBoardView>(
    gameId: factory.gameId,
    factory: factory,
    startGameUseCase: StartGameUseCase<HexColor, PlacePiece, LinesState>(
      progressRepository: progressRepo,
      seedGenerator: seedGenerator,
    ),
    presenter: const HexaLinesPresenter(),
  );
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
        expect(viewModel.runningGame, isNotNull);
        expect(viewModel.engine, isNotNull);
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
  });

  group('HexaLinesPresenter', () {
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
}
