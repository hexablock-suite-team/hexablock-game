import 'package:hexa/adapters/levels/in_memory_fit_level_catalog.dart';
import 'package:hexa/domain/variants/hexa_fit/hexa_fit.dart';
import 'package:test/test.dart';

void main() {
  group('InMemoryFitLevelCatalog', () {
    final goals = FitLevelGoals(
      parMoves: 6,
      parTime: const Duration(seconds: 45),
    );

    test('should_return_configured_goals_when_level_is_known', () {
      // Given
      final catalog = InMemoryFitLevelCatalog({'fit_1': goals});

      // When
      final found = catalog.goalsFor('fit_1');

      // Then
      expect(found, equals(goals));
    });

    test('should_return_null_when_level_is_unknown', () {
      // Given
      final catalog = InMemoryFitLevelCatalog({'fit_1': goals});

      // When
      final found = catalog.goalsFor('fit_99');

      // Then
      expect(found, isNull);
    });

    test('should_keep_goals_when_source_map_is_mutated_after_creation', () {
      // Given
      final source = {'fit_1': goals};
      final catalog = InMemoryFitLevelCatalog(source);

      // When
      source.remove('fit_1');

      // Then
      expect(catalog.goalsFor('fit_1'), equals(goals));
    });
  });
}
