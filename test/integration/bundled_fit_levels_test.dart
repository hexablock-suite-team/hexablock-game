import 'dart:convert';
import 'dart:io';

import 'package:hexa/adapters/levels/catalog_fit_level_catalog.dart';
import 'package:hexa/adapters/levels/catalog_level_repository.dart';
import 'package:hexa/adapters/levels/hexa_fit_level_mapper.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_fit/hexa_fit.dart';
import 'package:test/test.dart';

import '../_support/fakes/fake_clock.dart';
import '../_support/fakes/in_memory_level_document_source.dart';
import '../_support/scenarios/engine_scenario.dart';

const _bundledPath = 'assets/levels/levels.json';
const _fitId = HexaFitFactory.defaultGameId;

String _bundledDocument() => File(_bundledPath).readAsStringSync();

/// Raw `hexa_fit` entries, read directly so the stored `solution` (which the
/// app never parses) can drive the replay.
List<Map<String, Object?>> _rawFitLevels() {
  final doc = jsonDecode(_bundledDocument()) as Map<String, Object?>;
  final games = doc['games']! as Map<String, Object?>;
  return (games[_fitId]! as List<Object?>).cast<Map<String, Object?>>();
}

CatalogLevelRepository _repository() => CatalogLevelRepository(
  source: InMemoryLevelDocumentSource(_bundledDocument()),
  mappers: [const HexaFitLevelMapper()],
);

List<Map<String, Object?>> _solutionSteps(Map<String, Object?> raw) =>
    (raw['solution']! as List<Object?>).cast<Map<String, Object?>>();

List<FitMove> _solutionMoves(Map<String, Object?> raw) => [
  for (final step in _solutionSteps(raw))
    ...() {
      final id = PieceId(step['piece']! as int);
      final rotation = step['rotation']! as int;
      final origin = (step['origin']! as List<Object?>).cast<int>();
      return <FitMove>[
        if (rotation % 6 != 0) FitRotatePiece(pieceId: id, steps: rotation),
        FitPlacePiece(pieceId: id, origin: Coord(origin[0], origin[1])),
      ];
    }(),
];

/// Fewest accepted moves a player needs for the stored solution when every
/// 60° tap is one rotation move: placements plus shortest-way taps.
int _solutionMoveCount(Map<String, Object?> raw) {
  final steps = _solutionSteps(raw);
  return steps.fold<int>(steps.length, (sum, step) {
    final rotation = (step['rotation']! as int) % 6;
    return sum + (rotation > 3 ? 6 - rotation : rotation);
  });
}

void main() {
  group('Bundled level catalog document', () {
    test(
      'should_declare_schema_version_and_games_map_when_document_is_read',
      () {
        // Given
        final raw = _bundledDocument();

        // When
        final doc = jsonDecode(raw) as Map<String, Object?>;

        // Then
        expect(doc['schemaVersion'], equals(1));
        expect(doc['games'], isA<Map<String, Object?>>());
      },
    );

    test('should_load_at_least_fifteen_uniquely_identified_fit_levels_when_bundled_catalog_is_loaded', () async {
      // Given
      final raw = _rawFitLevels();
      final repository = _repository();

      // When
      final levels = await repository.listLevels(_fitId);

      // Then
      expect(raw.length, greaterThanOrEqualTo(15));
      expect(raw.map((l) => l['levelId']).toSet(), hasLength(raw.length));
      expect(raw.map((l) => l['order']).toSet(), hasLength(raw.length));
      expect(levels.length, equals(raw.length));
      expect(
        levels.map((l) => l.order).toList(),
        equals([...levels.map((l) => l.order)]..sort()),
      );
    });
  });

  group('Every bundled Hexa Fit level', () {
    for (final raw in _rawFitLevels()) {
      final levelId = raw['levelId']! as String;

      group(levelId, () {
        test('should_be_won_when_stored_solution_is_replayed', () async {
          // Given
          final repository = _repository();
          final config = await repository.findLevel(_fitId, levelId);
          final catalog = CatalogFitLevelCatalog(repository: repository);
          final scenario = EngineScenario.assemble(
            factory: HexaFitFactory(catalog: catalog),
            config: config!,
            clock: FakeClock(),
          );

          // When
          final results = scenario.playAll(_solutionMoves(raw));

          // Then
          expect(results.every((r) => r.accepted), isTrue);
          expect(scenario.session.status, equals(GameStatus.won));
        });

        test('should_match_shape_area_and_expose_achievable_par_when_level_is_loaded', () async {
          // Given
          final repository = _repository();

          // When
          final config = await repository.findLevel(_fitId, levelId);

          // Then
          final level = config! as LevelConfig;
          final pieceArea = level.pieces.fold<int>(
            0,
            (sum, piece) => sum + piece.cellCount,
          );
          expect(pieceArea, equals(level.shape.cells().length));
          final goals = CatalogFitLevelCatalog(repository: repository)
              .goalsFor(levelId);
          expect(goals, isNotNull);
          expect(
            goals!.parMoves,
            greaterThanOrEqualTo(_solutionMoveCount(raw)),
          );
        });
      });
    }
  });

  group('Bundled level difficulty', () {
    test(
      'should_grow_shape_and_piece_count_when_level_order_increases',
      () async {
        // Given
        final repository = _repository();
        final summaries = await repository.listLevels(_fitId);

        // When
        final levels = [
          for (final summary in summaries)
            (await repository.findLevel(_fitId, summary.levelId))!
                as LevelConfig,
        ];

        // Then
        for (var i = 1; i < levels.length; i++) {
          expect(
            levels[i].shape.cells().length,
            greaterThanOrEqualTo(levels[i - 1].shape.cells().length),
          );
          expect(
            levels[i].pieces.length,
            greaterThanOrEqualTo(levels[i - 1].pieces.length),
          );
        }
        expect(levels.first.pieces.length, lessThanOrEqualTo(3));
        expect(levels.last.pieces.length, greaterThanOrEqualTo(8));
      },
    );
  });
}
