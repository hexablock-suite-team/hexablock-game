import 'package:hexa/adapters/presentation/home_view_model.dart';
import 'package:hexa/adapters/presentation/home_view_state.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_lines/hexa_lines.dart';
import 'package:test/test.dart';

import '../../_support/fakes/fake_progress_repository.dart';
import '../../_support/fakes/fake_saved_session_repository.dart';

final class _StubVariant implements IGameVariant {
  @override
  final String gameId;

  @override
  final GameMode mode;

  const _StubVariant({required this.gameId, required this.mode});
}

void main() {
  group('HomeViewModel', () {
    test(
      'should_load_registered_variants_with_no_record_when_first_run_is_empty',
      () async {
        // Given
        final registry = GameVariantRegistry()..register(HexaLinesFactory());
        final progressRepo = FakeProgressRepository();
        final useCase = LoadHomeUseCase(
          registry: registry,
          progressRepository: progressRepo,
        );
        final viewModel = HomeViewModel(loadHomeUseCase: useCase);

        // When
        final state = await viewModel.load();

        // Then
        expect(state.isLoading, isFalse);
        expect(state.progressLoadFailed, isFalse);
        expect(state.variants, const <VariantSummaryView>[
          VariantSummaryView(
            gameId: 'hexa_lines',
            mode: GameMode.endless,
            bestScore: 0,
            hasRecord: false,
            hasSavedSession: false,
          ),
        ]);
      },
    );

    test(
      'should_populate_best_score_and_record_flag_when_progress_exists',
      () async {
        // Given
        final registry = GameVariantRegistry()..register(HexaLinesFactory());
        final progressRepo = FakeProgressRepository(
          initial: <String, Progress>{
            'hexa_lines': Progress.highScore('hexa_lines', 1840),
          },
        );
        final viewModel = HomeViewModel(
          loadHomeUseCase: LoadHomeUseCase(
            registry: registry,
            progressRepository: progressRepo,
          ),
        );

        // When
        final state = await viewModel.load();

        // Then
        expect(state.progressLoadFailed, isFalse);
        expect(state.variants, const <VariantSummaryView>[
          VariantSummaryView(
            gameId: 'hexa_lines',
            mode: GameMode.endless,
            bestScore: 1840,
            hasRecord: true,
            hasSavedSession: false,
          ),
        ]);
      },
    );

    test(
      'should_treat_zero_empty_progress_as_no_record_when_stored_progress_is_empty',
      () async {
        // Given
        final registry = GameVariantRegistry()..register(HexaLinesFactory());
        final progressRepo = FakeProgressRepository(
          initial: <String, Progress>{
            'hexa_lines': Progress.empty('hexa_lines'),
          },
        );
        final viewModel = HomeViewModel(
          loadHomeUseCase: LoadHomeUseCase(
            registry: registry,
            progressRepository: progressRepo,
          ),
        );

        // When
        final state = await viewModel.load();

        // Then
        expect(state.variants.single.bestScore, 0);
        expect(state.variants.single.hasRecord, isFalse);
      },
    );

    test(
      'should_expose_registered_variants_and_warning_flag_when_progress_read_fails',
      () async {
        // Given
        final registry = GameVariantRegistry()..register(HexaLinesFactory());
        final progressRepo = FakeProgressRepository(
          readError: StateError('disk read failed'),
        );
        final viewModel = HomeViewModel(
          loadHomeUseCase: LoadHomeUseCase(
            registry: registry,
            progressRepository: progressRepo,
          ),
        );

        // When
        final state = await viewModel.load();

        // Then
        expect(state.isLoading, isFalse);
        expect(state.progressLoadFailed, isTrue);
        expect(state.variants, const <VariantSummaryView>[
          VariantSummaryView(
            gameId: 'hexa_lines',
            mode: GameMode.endless,
            bestScore: 0,
            hasRecord: false,
            hasSavedSession: false,
          ),
        ]);
      },
    );

    test(
      'should_dynamically_reflect_all_registered_variants_in_order_when_multiple_variants_registered',
      () async {
        // Given
        final registry = GameVariantRegistry()
          ..register(HexaLinesFactory())
          ..register(
            const _StubVariant(gameId: 'custom_levels', mode: GameMode.levels),
          );
        final progressRepo = FakeProgressRepository(
          initial: <String, Progress>{
            'custom_levels': Progress(
              gameId: 'custom_levels',
              bestScore: 0,
              levelRecords: const <String, LevelRecord>{
                'lvl_1': LevelRecord(
                  stars: 2,
                  bestScore: 250,
                  bestMoves: 5,
                  bestElapsed: Duration(seconds: 15),
                ),
              },
            ),
          },
        );
        final viewModel = HomeViewModel(
          loadHomeUseCase: LoadHomeUseCase(
            registry: registry,
            progressRepository: progressRepo,
          ),
        );

        // When
        final state = await viewModel.load();

        // Then
        expect(state.variants, const <VariantSummaryView>[
          VariantSummaryView(
            gameId: 'hexa_lines',
            mode: GameMode.endless,
            bestScore: 0,
            hasRecord: false,
            hasSavedSession: false,
          ),
          VariantSummaryView(
            gameId: 'custom_levels',
            mode: GameMode.levels,
            bestScore: 0,
            hasRecord: true,
            hasSavedSession: false,
            levelProgress: LevelProgressSummary(
              completedCount: 0,
              levelCount: 0,
              earnedStars: 0,
            ),
          ),
        ]);
      },
    );

    test(
      'should_not_mutate_stored_progress_when_variant_is_selected',
      () async {
        // Given
        final existingProgress = Progress.highScore('hexa_lines', 750);
        final registry = GameVariantRegistry()..register(HexaLinesFactory());
        final progressRepo = FakeProgressRepository(
          initial: <String, Progress>{'hexa_lines': existingProgress},
        );
        final viewModel = HomeViewModel(
          loadHomeUseCase: LoadHomeUseCase(
            registry: registry,
            progressRepository: progressRepo,
          ),
        );
        await viewModel.load();

        // When
        final selected = viewModel.selectVariant('hexa_lines');
        final unknown = viewModel.selectVariant('unknown_variant');

        // Then
        expect(selected?.gameId, 'hexa_lines');
        expect(selected?.bestScore, 750);
        expect(unknown, isNull);
        expect(progressRepo.saveCount, 0);
        expect(progressRepo.snapshot, <String, Progress>{
          'hexa_lines': existingProgress,
        });
      },
    );

    test(
      'should_notify_listeners_on_state_transitions_when_load_runs',
      () async {
        // Given
        final registry = GameVariantRegistry()..register(HexaLinesFactory());
        final progressRepo = FakeProgressRepository();
        final viewModel = HomeViewModel(
          loadHomeUseCase: LoadHomeUseCase(
            registry: registry,
            progressRepository: progressRepo,
          ),
        );
        final observed = <HomeViewState>[];
        viewModel.addListener(observed.add);

        // When
        await viewModel.load();
        viewModel.dispose();

        // Then
        expect(observed, isNotEmpty);
        expect(observed.last.isLoading, isFalse);
        expect(observed.last.variants.single.gameId, 'hexa_lines');
      },
    );

    test(
      'should_expose_has_saved_session_true_when_saved_session_exists_for_variant',
      () async {
        // Given
        final factory = HexaLinesFactory();
        final registry = GameVariantRegistry()..register(factory);
        final savedSessionRepo = FakeSavedSessionRepository(
          initial: <String, SavedSession<Object?>>{
            'hexa_lines': SavedSession<LinesState>(
              gameId: 'hexa_lines',
              seed: 123,
              snapshot: GameSnapshot<LinesState>(
                session: GameSession<LinesState>(
                  state: LinesState(
                    board: HexBoard<HexColor>.hexagon(radius: 4),
                    tray: const <Piece<HexColor>?>[null, null, null],
                  ),
                  score: const Score(15),
                  status: GameStatus.playing,
                  moveCount: 1,
                ),
              ),
            ),
          },
        );
        final viewModel = HomeViewModel(
          loadHomeUseCase: LoadHomeUseCase(
            registry: registry,
            progressRepository: FakeProgressRepository(),
            savedSessionRepository: savedSessionRepo,
          ),
        );

        // When
        final state = await viewModel.load();

        // Then
        expect(state.variants.single.hasSavedSession, isTrue);
        expect(viewModel.selectVariant('hexa_lines')?.hasSavedSession, isTrue);
      },
    );
  });
}
