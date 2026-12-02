import 'package:hexa/application/application.dart';
import 'package:test/test.dart';

import '../_support/fakes/fake_level_catalog_repository.dart';

void main() {
  group('LocateLevelUseCase', () {
    test(
      'should_return_order_and_following_level_when_level_is_not_the_last',
      () async {
        // Given — levels listed out of order are sorted by the catalog
        final useCase = LocateLevelUseCase(
          catalogRepository: FakeLevelCatalogRepository(
            levels: {
              'hexa_fit': const [
                LevelSummary(levelId: 'c', order: 7),
                LevelSummary(levelId: 'a', order: 2),
                LevelSummary(levelId: 'b', order: 5),
              ],
            },
          ),
        );

        // When
        final position = await useCase((gameId: 'hexa_fit', levelId: 'b'));

        // Then
        expect(
          position,
          const LevelPosition(levelId: 'b', order: 5, nextLevelId: 'c'),
        );
      },
    );

    test('should_have_no_next_level_when_level_is_the_last', () async {
      // Given
      final useCase = LocateLevelUseCase(
        catalogRepository: FakeLevelCatalogRepository.numbered('hexa_fit', 3),
      );

      // When
      final position = await useCase((
        gameId: 'hexa_fit',
        levelId: 'hexa_fit_3',
      ));

      // Then
      expect(position, const LevelPosition(levelId: 'hexa_fit_3', order: 3));
    });

    test('should_return_null_when_level_is_not_listed', () async {
      // Given
      final useCase = LocateLevelUseCase(
        catalogRepository: FakeLevelCatalogRepository.numbered('hexa_fit', 3),
      );

      // When
      final position = await useCase((gameId: 'hexa_fit', levelId: 'ghost'));

      // Then
      expect(position, isNull);
    });

    test('should_return_null_when_catalog_cannot_be_read', () async {
      // Given
      final useCase = LocateLevelUseCase(
        catalogRepository: FakeLevelCatalogRepository.numbered(
          'hexa_fit',
          3,
        )..readError = StateError('unreadable'),
      );

      // When
      final position = await useCase((
        gameId: 'hexa_fit',
        levelId: 'hexa_fit_1',
      ));

      // Then
      expect(position, isNull);
    });
  });
}
