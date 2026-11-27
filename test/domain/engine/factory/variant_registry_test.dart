import 'package:hexa/domain/engine/factory/game_config.dart';
import 'package:hexa/domain/engine/factory/game_variant.dart';
import 'package:hexa/domain/engine/factory/game_variant_registry.dart';
import 'package:test/test.dart';

import '../../../_support/builders/board_builder.dart';
import '../../../_support/builders/level_config_builder.dart';
import '../../../_support/builders/piece_builder.dart';
import '../../../_support/fakes/fake_cell.dart';
import '../../../_support/fakes/fake_move.dart';
import '../../../_support/fakes/fake_state.dart';
import '../../../_support/fakes/stub_rules.dart';
import '../../../_support/scenarios/engine_scenario.dart';

final class _FakeGoals implements ILevelGoals {
  final int targetMoves;
  const _FakeGoals(this.targetMoves);
}

void main() {
  StubVariantFactory<FakeCell, FakeMove, FakeState> makeVariant(
    String id,
    GameMode mode,
  ) => StubVariantFactory<FakeCell, FakeMove, FakeState>(
    gameId: id,
    mode: mode,
    rulesBuilder: (rng) => StubRules(rng: rng),
    scoring: const FixedScoringPolicy(1),
    initialStateBuilder: (_) => FakeState(
      board: BoardBuilder.hex<FakeCell>(radius: 1).build(),
    ),
  );

  group('GameVariantRegistry', () {
    test('should_register_and_retrieve_variants_by_game_id_when_registered', () {
      // Given
      final registry = GameVariantRegistry();
      final endless = makeVariant('fake_endless', GameMode.endless);
      final levels = makeVariant('fake_levels', GameMode.levels);

      // When
      registry.register(endless);
      registry.register(levels);

      // Then
      expect(registry.contains('fake_endless'), isTrue);
      expect(registry.contains('unknown'), isFalse);
      expect(registry.get('fake_endless'), same(endless));
      expect(registry.tryGet('fake_levels'), same(levels));
      expect(registry.tryGet('unknown'), isNull);
      expect(registry.all, equals([endless, levels]));
      expect(() => registry.all.add(endless), throwsUnsupportedError);
    });

    test('should_throw_argument_error_when_registering_duplicate_game_id', () {
      // Given
      final registry = GameVariantRegistry();
      registry.register(makeVariant('dup_id', GameMode.endless));

      // When / Then
      expect(
        () => registry.register(makeVariant('dup_id', GameMode.levels)),
        throwsArgumentError,
      );
    });

    test('should_throw_state_error_when_getting_unregistered_game_id', () {
      // Given
      final registry = GameVariantRegistry();

      // When / Then
      expect(() => registry.get('missing'), throwsStateError);
    });
  });

  group('LevelConfig', () {
    test('should_keep_pieces_unmodifiable_and_preserve_level_goals_when_built', () {
      // Given
      final piece = PieceBuilder<FakeCell>()
          .cell(0, 0, const FakeCell('A'))
          .build();

      // When
      final config = LevelConfigBuilder<FakeCell>()
          .withId('fit_01')
          .withPiece(piece)
          .withGoals(const _FakeGoals(5))
          .build();

      // Then
      expect(config.levelId, equals('fit_01'));
      expect(config.pieces, equals([piece]));
      expect(config.goals, isA<_FakeGoals>());
      expect(() => config.pieces.add(piece), throwsUnsupportedError);
    });
  });
}
