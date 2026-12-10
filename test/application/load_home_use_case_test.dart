import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:test/test.dart';

import '../_support/builders/board_builder.dart';
import '../_support/fakes/fake_cell.dart';
import '../_support/fakes/fake_level_catalog_repository.dart';
import '../_support/fakes/fake_progress_repository.dart';
import '../_support/fakes/fake_saved_session_repository.dart';
import '../_support/fakes/fake_state.dart';
import '../_support/mothers/progress_mother.dart';
import '../_support/mothers/session_mother.dart';

final class _FakeVariant implements IGameVariant {
  @override
  final String gameId;

  @override
  final GameMode mode;

  const _FakeVariant({required this.gameId, required this.mode});
}

void main() {
  group('LoadHomeUseCase', () {
    test(
      'should_return_all_registered_variants_via_use_case_contract_when_invoked',
      () async {
        // Given
        final registry = GameVariantRegistry()
          ..register(
            const _FakeVariant(gameId: 'fake_endless', mode: GameMode.endless),
          );
        final progressRepo = FakeProgressRepository(
          initial: <String, Progress>{
            'fake_endless': ProgressMother.highScore(
              gameId: 'fake_endless',
              bestScore: 300,
            ),
          },
        );
        final IUseCase<NoParams, HomeSummary> useCase = LoadHomeUseCase(
          registry: registry,
          progressRepository: progressRepo,
        );

        // When
        final summary = await useCase(const NoParams());

        // Then
        expect(summary.progressLoadFailed, isFalse);
        expect(summary.variants, const <VariantHomeItem>[
          VariantHomeItem(
            gameId: 'fake_endless',
            mode: GameMode.endless,
            bestScore: 300,
            hasRecord: true,
            hasSavedSession: false,
          ),
        ]);
      },
    );

    test(
      'should_expose_has_saved_session_flag_per_variant_when_saved_session_repository_provided',
      () async {
        // Given
        final registry = GameVariantRegistry()
          ..register(
            const _FakeVariant(gameId: 'variant_saved', mode: GameMode.endless),
          )
          ..register(
            const _FakeVariant(gameId: 'variant_fresh', mode: GameMode.endless),
          );
        final savedSession = SessionMother.savedSession<FakeState>(
          gameId: 'variant_saved',
          state: FakeState(
            board: BoardBuilder.hex<FakeCell>(radius: 1).build(),
          ),
          seed: 42,
          score: const Score(10),
          moveCount: 1,
          includeRng: false,
        );
        final savedSessionRepo = FakeSavedSessionRepository(
          initial: <String, SavedSession<Object?>>{
            'variant_saved': savedSession,
          },
        );
        final useCase = LoadHomeUseCase(
          registry: registry,
          progressRepository: FakeProgressRepository(),
          savedSessionRepository: savedSessionRepo,
        );

        // When
        final summary = await useCase(const NoParams());

        // Then
        expect(summary.progressLoadFailed, isFalse);
        expect(summary.variants, const <VariantHomeItem>[
          VariantHomeItem(
            gameId: 'variant_saved',
            mode: GameMode.endless,
            bestScore: 0,
            hasRecord: false,
            hasSavedSession: true,
          ),
          VariantHomeItem(
            gameId: 'variant_fresh',
            mode: GameMode.endless,
            bestScore: 0,
            hasRecord: false,
            hasSavedSession: false,
          ),
        ]);
      },
    );

    test(
      'should_default_has_saved_session_to_false_non_blockingly_when_saved_session_read_fails',
      () async {
        // Given
        final registry = GameVariantRegistry()
          ..register(
            const _FakeVariant(gameId: 'fake_endless', mode: GameMode.endless),
          );
        final savedSessionRepo = FakeSavedSessionRepository(
          readError: StateError('session store unavailable'),
        );
        final useCase = LoadHomeUseCase(
          registry: registry,
          progressRepository: FakeProgressRepository(),
          savedSessionRepository: savedSessionRepo,
        );

        // When
        final summary = await useCase(const NoParams());

        // Then
        expect(summary.progressLoadFailed, isFalse);
        expect(summary.variants.single.hasSavedSession, isFalse);
      },
    );

    test('should_summarize_completed_levels_and_stars_and_skip_resume_when_variant_is_level_based', () async {
      // Given
      final registry = GameVariantRegistry()
        ..register(
          const _FakeVariant(gameId: 'fake_endless', mode: GameMode.endless),
        )
        ..register(
          const _FakeVariant(gameId: 'fake_levels', mode: GameMode.levels),
        );
      LevelRecord record(int stars) => ProgressMother.levelRecord(
        stars: stars,
        bestScore: 50,
        bestMoves: 4,
        bestElapsed: const Duration(seconds: 12),
      );
      final useCase = LoadHomeUseCase(
        registry: registry,
        progressRepository: FakeProgressRepository(
          initial: <String, Progress>{
            'fake_levels': ProgressMother.withLevels(
              gameId: 'fake_levels',
              bestScore: 50,
              levelRecords: {
                'fake_levels_1': record(3),
                'fake_levels_2': record(2),
              },
            ),
          },
        ),
        levelCatalogRepository: FakeLevelCatalogRepository.numbered(
          'fake_levels',
          15,
        ),
      );

      // When
      final summary = await useCase(const NoParams());

      // Then
      final endless = summary.variants.first;
      final levels = summary.variants.last;
      expect(endless.levelProgress, isNull);
      expect(
        levels.levelProgress,
        const LevelProgressSummary(
          completedCount: 2,
          levelCount: 15,
          earnedStars: 5,
        ),
      );
      expect(levels.levelProgress!.maxStars, 45);
      expect(levels.hasSavedSession, isFalse);
    });

    test(
      'should_flag_load_failure_and_omit_level_summary_when_level_catalog_cannot_be_read',
      () async {
        // Given
        final registry = GameVariantRegistry()
          ..register(
            const _FakeVariant(gameId: 'fake_levels', mode: GameMode.levels),
          );
        final useCase = LoadHomeUseCase(
          registry: registry,
          progressRepository: FakeProgressRepository(),
          levelCatalogRepository: FakeLevelCatalogRepository(
            readError: StateError('asset missing'),
          ),
        );

        // When
        final summary = await useCase(const NoParams());

        // Then
        expect(summary.progressLoadFailed, isTrue);
        expect(summary.variants.single.gameId, 'fake_levels');
        expect(summary.variants.single.levelProgress, isNull);
      },
    );
  });
}
