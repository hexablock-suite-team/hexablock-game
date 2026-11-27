import 'package:hexa/domain/domain.dart';
import 'package:test/test.dart';

import '../../../_support/builders/board_builder.dart';
import '../../../_support/fakes/fake_cell.dart';
import '../../../_support/fakes/fake_clock.dart';
import '../../../_support/fakes/fake_move.dart';
import '../../../_support/fakes/fake_state.dart';
import '../../../_support/fakes/stub_rules.dart';
import '../../../_support/scenarios/engine_scenario.dart';

void main() {
  FakeState emptyState(IGameConfig _) => FakeState(
    board: BoardBuilder.hex<FakeCell>(radius: 2).build(),
  );

  group('UndoableEngine via GameEngineAssembler', () {
    test('should_omit_undoable_and_timed_facets_when_variant_has_neither_capability', () {
      // Given (Hexa Lines-style: no undo, no timer)
      final factory = StubVariantFactory<FakeCell, FakeMove, FakeState>(
        rulesBuilder: (rng) => StubRules(rng: rng),
        scoring: const FixedScoringPolicy(10),
        initialStateBuilder: emptyState,
      );

      // When
      final scenario = EngineScenario.assemble(
        factory: factory,
        config: const EndlessConfig(seed: 123),
      );

      // Then
      expect(scenario.undoable, isNull);
      expect(scenario.timed, isNull);
      expect(scenario.seeded?.seed, equals(123));
      expect(scenario.session.moveCount, equals(0));
    });

    test('should_return_false_when_undo_or_redo_is_called_with_empty_history', () {
      // Given
      final factory = StubVariantFactory<FakeCell, FakeMove, FakeState>(
        rulesBuilder: (rng) => StubRules(rng: rng),
        scoring: const FixedScoringPolicy(10),
        initialStateBuilder: emptyState,
        historyBuilder: () => BoundedUndoHistory<FakeState>(
          limit: null,
          allowRedo: true,
        ),
      );
      final scenario = EngineScenario.assemble(
        factory: factory,
        config: const EndlessConfig(seed: 7),
      );

      // When / Then
      expect(scenario.undoable!.canUndo, isFalse);
      expect(scenario.undoable!.canRedo, isFalse);
      expect(scenario.undo(), isFalse);
      expect(scenario.redo(), isFalse);
      expect(scenario.events, isEmpty);
    });

    test('should_support_unlimited_undo_and_redo_and_clear_redo_on_new_move', () {
      // Given (Hexa Fit-style: unlimited undo + redo)
      final factory = StubVariantFactory<FakeCell, FakeMove, FakeState>(
        rulesBuilder: (rng) => StubRules(rng: rng),
        scoring: const FixedScoringPolicy(10),
        initialStateBuilder: emptyState,
        historyBuilder: () => BoundedUndoHistory<FakeState>(
          limit: null,
          allowRedo: true,
        ),
      );
      final scenario = EngineScenario.assemble(
        factory: factory,
        config: const EndlessConfig(seed: 11),
      );

      scenario.playAll(const [
        FakeMove.place(Coord(0, 0), 'A'),
        FakeMove.place(Coord(1, 0), 'B'),
        FakeMove.place(Coord(0, 1), 'C'),
      ]);
      expect(scenario.session.moveCount, equals(3));
      expect(scenario.session.score, equals(const Score(30)));

      // When — undo twice, redo once
      expect(scenario.undo(), isTrue);
      expect(scenario.undo(), isTrue);
      expect(scenario.session.moveCount, equals(1));
      expect(scenario.session.score, equals(const Score(10)));
      expect(scenario.session.state.board.get(const Coord(1, 0)), isNull);
      expect(scenario.session.state.board.get(const Coord(0, 0)), equals(const FakeCell('A')));
      expect(scenario.undoable!.canRedo, isTrue);

      expect(scenario.redo(), isTrue);
      expect(scenario.session.moveCount, equals(2));
      expect(scenario.session.state.board.get(const Coord(1, 0)), equals(const FakeCell('B')));

      // When — playing a new move clears remaining redo history
      scenario.play(const FakeMove.place(Coord(-1, 0), 'D'));

      // Then
      expect(scenario.undoable!.canRedo, isFalse);
      expect(scenario.redo(), isFalse);
      expect(scenario.events.whereType<MoveUndone>().length, equals(2));
      expect(scenario.events.whereType<MoveRedone>().length, equals(1));
    });

    test('should_enforce_limit_one_and_disable_redo_when_configured_for_merge_policy', () {
      // Given (Hexa Merge-style: limit 1, allowRedo: false)
      final factory = StubVariantFactory<FakeCell, FakeMove, FakeState>(
        rulesBuilder: (rng) => StubRules(rng: rng),
        scoring: const FixedScoringPolicy(5),
        initialStateBuilder: emptyState,
        historyBuilder: () => BoundedUndoHistory<FakeState>(
          limit: 1,
          allowRedo: false,
        ),
      );
      final scenario = EngineScenario.assemble(
        factory: factory,
        config: const EndlessConfig(seed: 22),
      );
      scenario.playAll(const [
        FakeMove.place(Coord(0, 0), 'A'),
        FakeMove.place(Coord(1, 0), 'B'),
      ]);

      // When
      final firstUndo = scenario.undo();
      final secondUndo = scenario.undo();
      final redoAttempt = scenario.redo();

      // Then
      expect(firstUndo, isTrue);
      expect(secondUndo, isFalse);
      expect(redoAttempt, isFalse);
      expect(scenario.undoable!.canUndo, isFalse);
      expect(scenario.undoable!.canRedo, isFalse);
      expect(scenario.session.moveCount, equals(1));
      expect(scenario.session.state.board.get(const Coord(0, 0)), equals(const FakeCell('A')));
      expect(scenario.session.state.board.get(const Coord(1, 0)), isNull);
    });

    test('should_restore_random_snapshot_so_replayed_turn_produces_identical_spawn', () {
      // Given
      final factory = StubVariantFactory<FakeCell, FakeMove, FakeState>(
        rulesBuilder: (rng) => StubRules(rng: rng),
        scoring: const FixedScoringPolicy(0),
        initialStateBuilder: emptyState,
        historyBuilder: () => BoundedUndoHistory<FakeState>(
          limit: null,
          allowRedo: true,
        ),
      );
      final scenario = EngineScenario.assemble(
        factory: factory,
        config: const EndlessConfig(seed: 999),
      );

      // When — play random spawn, undo, and play random spawn again
      final firstRoll = scenario.play(const FakeMove.spawnRandom()).session.state.lastSpawnedRoll;
      expect(scenario.undo(), isTrue);
      expect(scenario.session.state.lastSpawnedRoll, isNull);
      final replayedRoll = scenario.play(const FakeMove.spawnRandom()).session.state.lastSpawnedRoll;

      // Then
      expect(firstRoll, isNotNull);
      expect(replayedRoll, equals(firstRoll));
    });

    test('should_refuse_undo_and_redo_when_paused_won_or_game_over', () {
      // Given
      StubVariantFactory<FakeCell, FakeMove, FakeState> makeFactory() =>
          StubVariantFactory<FakeCell, FakeMove, FakeState>(
            rulesBuilder: (rng) => StubRules(rng: rng),
            scoring: const FixedScoringPolicy(10),
            initialStateBuilder: emptyState,
            historyBuilder: () => BoundedUndoHistory<FakeState>(
              limit: null,
              allowRedo: true,
            ),
          );

      // Case 1: Paused
      final pausedScenario = EngineScenario.assemble(
        factory: makeFactory(),
        config: const EndlessConfig(seed: 1),
      );
      pausedScenario.play(const FakeMove.place(Coord(0, 0), 'A'));
      pausedScenario.play(const FakeMove.place(Coord(1, 0), 'B'));
      pausedScenario.undo(); // puts one entry on redo stack
      pausedScenario.pause();

      expect(pausedScenario.undoable!.canUndo, isFalse);
      expect(pausedScenario.undoable!.canRedo, isFalse);
      expect(pausedScenario.undo(), isFalse);
      expect(pausedScenario.redo(), isFalse);

      // Resume restores undo/redo ability
      pausedScenario.resume();
      expect(pausedScenario.undoable!.canUndo, isTrue);
      expect(pausedScenario.undoable!.canRedo, isTrue);

      // Case 2: Victory (strictly terminal per UC-005 / ADR-0006)
      final wonScenario = EngineScenario.assemble(
        factory: makeFactory(),
        config: const EndlessConfig(seed: 2),
      );
      wonScenario.play(const FakeMove.win());
      expect(wonScenario.engine.phase, isA<VictoryPhase>());
      expect(wonScenario.undoable!.canUndo, isFalse);
      expect(wonScenario.undo(), isFalse);
      expect(wonScenario.session.status, equals(GameStatus.won));

      // Case 3: GameOver (strictly terminal per UC-005 / ADR-0006)
      final lostScenario = EngineScenario.assemble(
        factory: makeFactory(),
        config: const EndlessConfig(seed: 3),
      );
      lostScenario.play(const FakeMove.lose());
      expect(lostScenario.engine.phase, isA<GameOverPhase>());
      expect(lostScenario.undoable!.canUndo, isFalse);
      expect(lostScenario.undo(), isFalse);
      expect(lostScenario.session.status, equals(GameStatus.lost));
    });
  });

  group('TimedEngine and stacked capabilities via GameEngineAssembler', () {
    test('should_freeze_elapsed_time_during_pause_and_permanently_on_terminal_outcome', () {
      // Given (Hexa Fit-style: BOTH undoable AND timed stacked!)
      final clock = FakeClock();
      final factory = StubVariantFactory<FakeCell, FakeMove, FakeState>(
        isTimed: true,
        rulesBuilder: (rng) => StubRules(rng: rng),
        scoring: const FixedScoringPolicy(10),
        initialStateBuilder: emptyState,
        historyBuilder: () => BoundedUndoHistory<FakeState>(
          limit: null,
          allowRedo: true,
        ),
      );
      final scenario = EngineScenario.assemble(
        factory: factory,
        config: const EndlessConfig(seed: 55),
        clock: clock,
      );

      // Both facets are directly exposed despite decorator stacking (ADR-0006)
      expect(scenario.undoable, isNotNull);
      expect(scenario.timed, isNotNull);

      // When — play 5s, pause for 20s, resume for 3s, then win and wait 10s
      clock.advance(const Duration(seconds: 5));
      expect(scenario.timed!.elapsed(), equals(const Duration(seconds: 5)));

      scenario.pause();
      clock.advance(const Duration(seconds: 20));
      expect(scenario.timed!.elapsed(), equals(const Duration(seconds: 5)));

      scenario.resume();
      clock.advance(const Duration(seconds: 3));
      expect(scenario.timed!.elapsed(), equals(const Duration(seconds: 8)));

      scenario.play(const FakeMove.win());
      clock.advance(const Duration(seconds: 10));

      // Then — timer remains frozen at 8s after terminal victory
      expect(scenario.timed!.elapsed(), equals(const Duration(seconds: 8)));
      expect(scenario.undo(), isFalse);
    });

    test('should_refuse_undo_during_resolution_and_freeze_timer_on_deferred_pause', () {
      // Given
      final clock = FakeClock();
      late EngineScenario<FakeCell, FakeMove, FakeState> scenario;
      var undoAttemptDuringResolution = true;

      final factory = StubVariantFactory<FakeCell, FakeMove, FakeState>(
        isTimed: true,
        rulesBuilder: (rng) => StubRules(
          resolutionStepsPerTurn: 1,
          rng: rng,
          onResolveStep: (_) {
            undoAttemptDuringResolution = scenario.undo();
            scenario.pause();
          },
        ),
        scoring: const FixedScoringPolicy(10),
        initialStateBuilder: emptyState,
        historyBuilder: () => BoundedUndoHistory<FakeState>(
          limit: null,
          allowRedo: true,
        ),
      );

      scenario = EngineScenario.assemble(
        factory: factory,
        config: const EndlessConfig(seed: 10),
        clock: clock,
      );

      // When
      clock.advance(const Duration(seconds: 4));
      scenario.play(const FakeMove.noop());
      clock.advance(const Duration(seconds: 15));

      // Then
      expect(undoAttemptDuringResolution, isFalse);
      expect(scenario.engine.phase, isA<PausedPhase>());
      expect(scenario.timed!.elapsed(), equals(const Duration(seconds: 4)));
    });

    test('should_throw_argument_error_when_history_limit_is_non_positive', () {
      // Given / When / Then
      expect(() => BoundedUndoHistory<FakeState>(limit: 0), throwsArgumentError);
      expect(() => BoundedUndoHistory<FakeState>(limit: -2), throwsArgumentError);
    });

    test('should_throw_argument_error_when_assembling_timed_variant_without_clock', () {
      // Given
      final factory = StubVariantFactory<FakeCell, FakeMove, FakeState>(
        isTimed: true,
        rulesBuilder: (rng) => StubRules(rng: rng),
        scoring: const FixedScoringPolicy(10),
        initialStateBuilder: emptyState,
      );

      // When / Then
      expect(
        () => const GameEngineAssembler().assemble(
          factory,
          const EndlessConfig(seed: 1),
        ),
        throwsArgumentError,
      );
    });
  });
}
