import 'dart:convert';

import 'package:hexa/adapters/levels/catalog_fit_level_catalog.dart';
import 'package:hexa/adapters/levels/catalog_level_repository.dart';
import 'package:hexa/adapters/levels/hexa_fit_level_mapper.dart';
import 'package:hexa/application/ports/level_catalog_repository.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_fit/hexa_fit.dart';
import 'package:test/test.dart';

import '../../_support/fakes/in_memory_level_document_source.dart';

const _fit = 'hexa_fit';

/// Valid 3-cell level: shape (0,0) (1,0) (0,1), a domino and a monomino.
Map<String, Object?> _level(
  String id,
  int order, {
  Object? shape,
  Object? pieces,
  Object? par,
}) => {
  'levelId': id,
  'order': order,
  'shape':
      shape ??
      [
        [0, 0],
        [1, 0],
        [0, 1],
      ],
  'pieces':
      pieces ??
      [
        [
          [0, 0],
          [1, 0],
        ],
        [
          [0, 0],
        ],
      ],
  'par': par ?? {'moves': 3, 'seconds': 30},
  'solution': <Object?>[],
};

String _document(List<Object?> fitLevels, {Object? schemaVersion = 1}) =>
    jsonEncode({
      'schemaVersion': schemaVersion,
      'games': {_fit: fitLevels},
    });

CatalogLevelRepository _repository(String document, {Object? readError}) =>
    CatalogLevelRepository(
      source: InMemoryLevelDocumentSource(document, readError: readError),
      mappers: [const HexaFitLevelMapper()],
    );

void main() {
  group('CatalogLevelRepository — listing', () {
    test('should_list_levels_sorted_by_order_when_document_is_valid', () async {
      // Given
      final repository = _repository(
        _document([_level('b', 2), _level('c', 3), _level('a', 1)]),
      );

      // When
      final levels = await repository.listLevels(_fit);

      // Then
      expect(
        levels,
        equals(const [
          LevelSummary(levelId: 'a', order: 1),
          LevelSummary(levelId: 'b', order: 2),
          LevelSummary(levelId: 'c', order: 3),
        ]),
      );
    });

    test('should_return_empty_list_when_game_has_no_catalog_section', () async {
      // Given
      final repository = _repository(_document([_level('a', 1)]));

      // When
      final levels = await repository.listLevels('hexa_lines');

      // Then
      expect(levels, isEmpty);
    });

    test(
      'should_return_empty_catalog_when_document_is_not_valid_json',
      () async {
        // Given
        final repository = _repository('{ not json');

        // When
        final levels = await repository.listLevels(_fit);

        // Then
        expect(levels, isEmpty);
      },
    );

    test(
      'should_return_empty_catalog_when_schema_version_is_unsupported',
      () async {
        // Given
        final repository = _repository(
          _document([_level('a', 1)], schemaVersion: 2),
        );

        // When
        final levels = await repository.listLevels(_fit);

        // Then
        expect(levels, isEmpty);
      },
    );

    test('should_retry_reading_when_previous_source_read_failed', () async {
      // Given
      final source = InMemoryLevelDocumentSource(
        _document([_level('a', 1)]),
        readError: StateError('asset missing'),
      );
      final repository = CatalogLevelRepository(
        source: source,
        mappers: [const HexaFitLevelMapper()],
      );
      await expectLater(repository.listLevels(_fit), throwsStateError);
      source.readError = null;

      // When
      final levels = await repository.listLevels(_fit);

      // Then
      expect(levels.map((l) => l.levelId), equals(['a']));
    });
  });

  group('CatalogLevelRepository — invalid entries (UC-002 E1)', () {
    final invalidEntries = <String, Object?>{
      'non_integer_cells': _level(
        'bad',
        9,
        shape: [
          ['x', 0],
          [1, 0],
          [0, 1],
        ],
      ),
      'cell_without_two_coordinates': _level(
        'bad',
        9,
        shape: [
          [0],
          [1, 0],
          [0, 1],
        ],
      ),
      'area_mismatch': _level(
        'bad',
        9,
        pieces: [
          [
            [0, 0],
          ],
        ],
      ),
      'empty_shape': _level('bad', 9, shape: <Object?>[]),
      'empty_piece_list': _level('bad', 9, pieces: <Object?>[]),
      'repeated_shape_cell': _level(
        'bad',
        9,
        shape: [
          [0, 0],
          [0, 0],
          [1, 0],
        ],
      ),
      'missing_par': {..._level('bad', 9)}..remove('par'),
      'non_positive_par': _level('bad', 9, par: {'moves': 0, 'seconds': 30}),
      'missing_order': {..._level('bad', 9)}..remove('order'),
      'not_an_object': 'level',
    };

    for (final MapEntry(key: label, value: entry) in invalidEntries.entries) {
      group(label, () {
        test(
          'should_skip_entry_and_keep_valid_levels_when_entry_is_invalid',
          () async {
            // Given
            final repository = _repository(
              _document([_level('a', 1), entry, _level('b', 2)]),
            );

            // When
            final levels = await repository.listLevels(_fit);

            // Then
            expect(levels.map((l) => l.levelId), equals(['a', 'b']));
          },
        );
      });
    }

    test('should_keep_first_entry_when_level_id_is_duplicated', () async {
      // Given
      final repository = _repository(
        _document([_level('a', 1), _level('a', 2), _level('b', 3)]),
      );

      // When
      final levels = await repository.listLevels(_fit);

      // Then
      expect(
        levels,
        equals(const [
          LevelSummary(levelId: 'a', order: 1),
          LevelSummary(levelId: 'b', order: 3),
        ]),
      );
    });

    test('should_keep_first_entry_when_order_is_duplicated', () async {
      // Given
      final repository = _repository(
        _document([_level('a', 1), _level('b', 1), _level('c', 2)]),
      );

      // When
      final levels = await repository.listLevels(_fit);

      // Then
      expect(levels.map((l) => l.levelId), equals(['a', 'c']));
    });
  });

  group('CatalogLevelRepository — level configs', () {
    test('should_return_level_config_with_shape_pieces_and_par_when_level_is_found', () async {
      // Given
      final repository = _repository(_document([_level('a', 1)]));

      // When
      final config = await repository.findLevel(_fit, 'a');

      // Then
      final level = config! as LevelConfig;
      expect(level.levelId, equals('a'));
      expect(
        level.shape,
        equals(CustomShape(const [Coord(0, 0), Coord(1, 0), Coord(0, 1)])),
      );
      expect(level.pieces.map((p) => p.cellCount), equals([2, 1]));
      expect(
        level.goals,
        equals(
          FitLevelGoals(parMoves: 3, parTime: const Duration(seconds: 30)),
        ),
      );
    });

    test('should_return_null_when_level_is_unknown', () async {
      // Given
      final repository = _repository(_document([_level('a', 1)]));

      // When
      final config = await repository.findLevel(_fit, 'zzz');

      // Then
      expect(config, isNull);
    });
  });

  group('CatalogFitLevelCatalog — Par', () {
    test('should_answer_par_when_catalog_is_loaded', () async {
      // Given
      final repository = _repository(_document([_level('a', 1)]));
      final catalog = CatalogFitLevelCatalog(repository: repository);

      // When
      await repository.load();

      // Then
      expect(
        catalog.goalsFor('a'),
        equals(
          FitLevelGoals(parMoves: 3, parTime: const Duration(seconds: 30)),
        ),
      );
      expect(catalog.goalsFor('unknown'), isNull);
    });

    test('should_return_null_when_catalog_is_not_loaded_yet', () {
      // Given
      final repository = _repository(_document([_level('a', 1)]));
      final catalog = CatalogFitLevelCatalog(repository: repository);

      // When
      final goals = catalog.goalsFor('a');

      // Then
      expect(goals, isNull);
    });

    test('should_award_three_stars_when_result_meets_catalog_par', () async {
      // Given
      final repository = _repository(_document([_level('a', 1)]));
      await repository.load();
      final rule = FitParStarRule(
        catalog: CatalogFitLevelCatalog(repository: repository),
      );

      // When
      final stars = rule.calculateStars(
        GameResult(
          levelId: 'a',
          score: const Score(3),
          moveCount: 3,
          elapsed: const Duration(seconds: 30),
          status: GameStatus.won,
        ),
      );

      // Then
      expect(stars, equals(3));
    });
  });
}
