import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:test/test.dart';

import '../../_support/fakes/fake_level_catalog_repository.dart';
import '../../_support/fakes/fake_progress_repository.dart';
import '../../_support/fakes/in_memory_level_document_source.dart';
import '../../_support/fixtures/fit_level_document.dart';
import '../../_support/mothers/progress_mother.dart';

const _game = 'level_game';

LevelListViewModel _viewModel({
  required ILevelCatalogRepository catalog,
  FakeProgressRepository? progress,
}) => LevelListViewModel(
  gameId: _game,
  loadLevelList: LoadLevelListUseCase(
    catalogRepository: catalog,
    progressRepository: progress ?? FakeProgressRepository(),
  ),
  findLevel: FindLevelUseCase(catalogRepository: catalog),
);

LevelRecord _record(int stars) => ProgressMother.levelRecord(stars: stars);

void main() {
  group('LevelListViewModel', () {
    test(
      'should_make_only_the_first_level_available_when_progress_is_empty',
      () async {
        // Given
        final viewModel = _viewModel(
          catalog: FakeLevelCatalogRepository.numbered(_game, 3),
        );

        // When
        final state = await viewModel.load();

        // Then
        expect(state.isLoading, isFalse);
        expect(
          [for (final level in state.levels) level.status],
          [LevelStatus.available, LevelStatus.locked, LevelStatus.locked],
        );
        expect([for (final level in state.levels) level.stars], [0, 0, 0]);
        expect(state.completedCount, 0);
        expect(state.levelCount, 3);
        expect(state.earnedStars, 0);
        expect(state.maxStars, 9);
      },
    );

    test('should_show_completed_stars_and_unlock_only_the_next_level_when_first_level_is_completed', () async {
      // Given
      final viewModel = _viewModel(
        catalog: FakeLevelCatalogRepository.numbered(_game, 3),
        progress: FakeProgressRepository(
          initial: {
            _game: ProgressMother.withLevels(
              gameId: _game,
              bestScore: 100,
              levelRecords: {'${_game}_1': _record(2)},
            ),
          },
        ),
      );

      // When
      final state = await viewModel.load();

      // Then
      expect(state.levels, const [
        LevelListItem(
          levelId: '${_game}_1',
          order: 1,
          status: LevelStatus.completed,
          stars: 2,
        ),
        LevelListItem(
          levelId: '${_game}_2',
          order: 2,
          status: LevelStatus.available,
        ),
        LevelListItem(
          levelId: '${_game}_3',
          order: 3,
          status: LevelStatus.locked,
        ),
      ]);
      expect(state.completedCount, 1);
      expect(state.earnedStars, 2);
      expect(state.maxStars, 9);
    });

    test('should_ask_to_complete_the_previous_level_and_start_nothing_when_locked_level_is_selected', () async {
      // Given
      final viewModel = _viewModel(
        catalog: FakeLevelCatalogRepository.numbered(_game, 3),
      );
      await viewModel.load();

      // When
      final selection = await viewModel.selectLevel('${_game}_3');

      // Then
      expect(selection, isA<LockedLevel>());
      expect((selection as LockedLevel).requiredOrder, 2);
    });

    test(
      'should_hand_over_the_level_config_when_available_level_is_selected',
      () async {
        // Given
        final viewModel = _viewModel(
          catalog: FakeLevelCatalogRepository.numbered(_game, 3),
        );
        await viewModel.load();

        // When
        final selection = await viewModel.selectLevel('${_game}_1');

        // Then
        expect(selection, isA<PlayableLevel>());
        final config = (selection as PlayableLevel).config;
        expect(config, isA<LevelConfig<Object?>>());
        expect((config as LevelConfig<Object?>).levelId, '${_game}_1');
      },
    );

    test(
      'should_list_only_valid_levels_when_catalog_contains_an_invalid_entry',
      () async {
        // Given — the second Hexa Fit entry has no shape
        final catalog = CatalogLevelRepository(
          source: InMemoryLevelDocumentSource(
            fitLevelDocument([
              fitLevelEntry('fit_1', 1),
              {...fitLevelEntry('fit_2', 2)}..remove('shape'),
              fitLevelEntry('fit_3', 3),
            ]),
          ),
          mappers: const [HexaFitLevelMapper()],
        );
        final viewModel = LevelListViewModel(
          gameId: 'hexa_fit',
          loadLevelList: LoadLevelListUseCase(
            catalogRepository: catalog,
            progressRepository: FakeProgressRepository(),
          ),
          findLevel: FindLevelUseCase(catalogRepository: catalog),
        );

        // When
        final state = await viewModel.load();

        // Then
        expect(
          [for (final level in state.levels) level.levelId],
          ['fit_1', 'fit_3'],
        );
        expect(state.levels.first.status, LevelStatus.available);
        expect(state.levelCount, 2);
        expect(state.catalogLoadFailed, isFalse);
      },
    );

    test(
      'should_keep_listing_levels_as_uncompleted_when_progress_cannot_be_read',
      () async {
        // Given
        final viewModel = _viewModel(
          catalog: FakeLevelCatalogRepository.numbered(_game, 2),
          progress: FakeProgressRepository(readError: StateError('disk')),
        );

        // When
        final state = await viewModel.load();

        // Then
        expect(state.progressLoadFailed, isTrue);
        expect(
          [for (final level in state.levels) level.status],
          [LevelStatus.available, LevelStatus.locked],
        );
      },
    );

    test('should_keep_a_completed_level_completed_when_its_predecessor_is_not_completed', () async {
      // Given — a record for level 2 only (e.g. level 1 was replaced)
      final viewModel = _viewModel(
        catalog: FakeLevelCatalogRepository.numbered(_game, 3),
        progress: FakeProgressRepository(
          initial: {
            _game: ProgressMother.withLevels(
              gameId: _game,
              bestScore: 100,
              levelRecords: {'${_game}_2': _record(3)},
            ),
          },
        ),
      );

      // When
      final state = await viewModel.load();

      // Then
      expect(
        [for (final level in state.levels) level.status],
        [LevelStatus.available, LevelStatus.completed, LevelStatus.available],
      );
    });

    test(
      'should_flag_the_failure_and_list_no_levels_when_catalog_cannot_be_read',
      () async {
        // Given
        final viewModel = _viewModel(
          catalog: FakeLevelCatalogRepository.numbered(_game, 3)
            ..readError = StateError('asset missing'),
        );

        // When
        final state = await viewModel.load();

        // Then
        expect(state.catalogLoadFailed, isTrue);
        expect(state.levels, isEmpty);
        expect(state.levelCount, 0);
      },
    );

    test(
      'should_report_unavailable_when_selected_level_is_not_listed',
      () async {
        // Given
        final viewModel = _viewModel(
          catalog: FakeLevelCatalogRepository.numbered(_game, 2),
        );
        await viewModel.load();

        // When
        final selection = await viewModel.selectLevel('unknown_level');

        // Then
        expect(selection, isA<UnavailableLevel>());
      },
    );

    test(
      'should_report_unavailable_when_level_config_cannot_be_read_on_selection',
      () async {
        // Given
        final catalog = FakeLevelCatalogRepository.numbered(_game, 2);
        final viewModel = _viewModel(catalog: catalog);
        await viewModel.load();
        catalog.readError = StateError('asset missing');

        // When
        final selection = await viewModel.selectLevel('${_game}_1');

        // Then
        expect(selection, isA<UnavailableLevel>());
      },
    );
  });
}
