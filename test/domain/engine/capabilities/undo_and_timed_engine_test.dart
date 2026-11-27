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

  StubVariantFactory<FakeCell, FakeMove, FakeState> unlimitedUndoFactory({
    bool isTimed = false,
  }) => StubVariantFactory<FakeCell, FakeMove, FakeState>(
    isTimed: isTimed,
    rulesBuilder: (rng) => StubRules(rng: rng),
    scoring: const FixedScoringPolicy(10),
    initialStateBuilder: emptyState,
    historyBuilder: () => BoundedUndoHistory<FakeState>(
      limit: null,
      allowRedo: true,
    ),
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
      final scenario = EngineScenario.assemble(
        factory: unlimitedUndoFactory(),
        config: const EndlessConfig(seed: 7),
      );

      // When / Then
      expect(scenario.undoable!.canUndo, isFalse);
      expect(scenario.undoable!.canRedo, isFalse);
      expect(scenario.undo(), isFalse);
      expect(scenario.redo(), isFalse);
      expect(scenario.events, isEmpty);
    });

    test('should_support_unlimited_undo_redo_and_clear_redo_when_new_move_is_played', () {
      // Given (Hexa Fit-style: unlimited undo + redo)
      final scenario = EngineScenario.assemble(
        factory: unlimitedUndoFactory(),
        config: const EndlessConfig(seed: 11),
      );
      scenario.playAll(const [
        FakeMove.place(Coord(0, 0), 'A'),
        FakeMove.place(Coord(1, 0), 'B'),
        FakeMove.place(Coord(0, 1), 'C'),
      ]);

      // When — undo twice, redo once, then submit a new move
      final undoneFirst = scenario.undo();
      final undoneSecond = scenario.undo();
      final afterTwoUndos = scenario.session;
      final redone = scenario.redo();
      final afterRedo = scenario.session;
      scenario.play(const FakeMove.place(Coord(-1, 0), 'D'));

      // Then
      expect(undoneFirst, isTrue);
      expect(undoneSecond, isTrue);
      expect(afterTwoUndos.moveCount, equals(1));
      expect(afterTwoUndos.score, equals(const Score(10)));
      expect(afterTwoUndos.state.board.get(const Coord(1, 0)), isNull);
      expect(
        afterTwoUndos.state.board.get(const Coord(0, 0)),
        equals(const FakeCell('A')),
      );
      expect(redone, isTrue);
      expect(afterRedo.moveCount, equals(2));
      expect(
        afterRedo.state.board.get(const Coord(1, 0)),
        equals(const FakeCell('B')),
      );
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
      expect(
        scenario.session.state.board.get(const Coord(0, 0)),
        equals(const FakeCell('A')),
      );
      expect(scenario.session.state.board.get(const Coord(1, 0)), isNull);
    });

    test('should_restore_random_snapshot_and_replay_spawn_when_turn_is_undone', () {
      // Given
      final scenario = EngineScenario.assemble(
        factory: unlimitedUndoFactory(),
        config: const EndlessConfig(seed: 999),
      );

      // When — play random spawn, undo, and play random spawn again
      final firstRoll =
          scenario.play(const FakeMove.spawnRandom()).session.state.lastSpawnedRoll;
      final undone = scenario.undo();
      final rollAfterUndo = scenario.session.state.lastSpawnedRoll;
      final replayedRoll =
          scenario.play(const FakeMove.spawnRandom()).session.state.lastSpawnedRoll;

      // Then
      expect(undone, isTrue);
      expect(rollAfterUndo, isNull);
      expect(firstRoll, isNotNull);
      expect(replayedRoll, equals(firstRoll));
    });

    test('should_refuse_undo_and_redo_when_engine_is_paused', () {
      // Given
      final scenario = EngineScenario.assemble(
        factory: unlimitedUndoFactory(),
        config: const EndlessConfig(seed: 1),
      );
      scenario.play(const FakeMove.place(Coord(0, 0), 'A'));
      scenario.play(const FakeMove.place(Coord(1, 0), 'B'));
      scenario.undo(); // populates both undo and redo stacks

      // When
      scenario.pause();
      final undoWhilePaused = scenario.undo();
      final redoWhilePaused = scenario.redo();
      final canUndoWhilePaused = scenario.undoable!.canUndo;
      final canRedoWhilePaused = scenario.undoable!.canRedo;
      scenario.resume();

      // Then
      expect(canUndoWhilePaused, isFalse);
      expect(canRedoWhilePaused, isFalse);
      expect(undoWhilePaused, isFalse);
      expect(redoWhilePaused, isFalse);
      expect(scenario.undoable!.canUndo, isTrue);
      expect(scenario.undoable!.canRedo, isTrue);
    });

    test('should_refuse_undo_when_game_ends_in_victory', () {
      // Given (UC-005 / ADR-0006: terminal phases strictly forbid undo)
      final scenario = EngineScenario.assemble(
        factory: unlimitedUndoFactory(),
        config: const EndlessConfig(seed: 2),
      );

      // When
      scenario.play(const FakeMove.win());
      final undone = scenario.undo();

      // Then
      expect(scenario.engine.phase, isA<VictoryPhase>());
      expect(scenario.undoable!.canUndo, isFalse);
      expect(undone, isFalse);
      expect(scenario.session.status, equals(GameStatus.won));
    });

    test('should_refuse_undo_when_game_ends_in_game_over', () {
      // Given (UC-005 / ADR-0006: terminal phases strictly forbid undo)
      final scenario = EngineScenario.assemble(
        factory: unlimitedUndoFactory(),
        config: const EndlessConfig(seed: 3),
      );

      // When
      scenario.play(const FakeMove.lose());
      final undone = scenario.undo();

      // Then
      expect(scenario.engine.phase, isA<GameOverPhase>());
      expect(scenario.undoable!.canUndo, isFalse);
      expect(undone, isFalse);
      expect(scenario.session.status, equals(GameStatus.lost));
    });
  });

  group('TimedEngine and stacked capabilities via GameEngineAssembler', () {
    test('should_freeze_elapsed_time_when_paused_and_when_victory_is_reached', () {
      // Given (Hexa Fit-style: BOTH undoable AND timed stacked!)
      final clock = FakeClock();
      final scenario = EngineScenario.assemble(
        factory: unlimitedUndoFactory(isTimed: true),
        config: const EndlessConfig(seed: 55),
        clock: clock,
      );

      // When — play 5s, pause for 20s, resume for 3s, then win and wait 10s
      clock.advance(const Duration(seconds: 5));
      final beforePause = scenario.timed!.elapsed();

      scenario.pause();
      clock.advance(const Duration(seconds: 20));
      final duringPause = scenario.timed!.elapsed();

      scenario.resume();
      clock.advance(const Duration(seconds: 3));
      final beforeVictory = scenario.timed!.elapsed();

      scenario.play(const FakeMove.win());
      clock.advance(const Duration(seconds: 10));
      final afterVictory = scenario.timed!.elapsed();

      // Then
      expect(scenario.undoable, isNotNull);
      expect(scenario.timed, isNotNull);
      expect(beforePause, equals(const Duration(seconds: 5)));
      expect(duringPause, equals(const Duration(seconds: 5)));
      expect(beforeVictory, equals(const Duration(seconds: 8)));
      expect(afterVictory, equals(const Duration(seconds: 8)));
      expect(scenario.undo(), isFalse);
    });

    test('should_freeze_elapsed_time_permanently_when_game_over_is_reached', () {
      // Given
      final clock = FakeClock();
      final scenario = EngineScenario.assemble(
        factory: unlimitedUndoFactory(isTimed: true),
        config: const EndlessConfig(seed: 56),
        clock: clock,
      );

      // When
      clock.advance(const Duration(seconds: 12));
      scenario.play(const FakeMove.lose());
      clock.advance(const Duration(seconds: 30));

      // Then
      expect(scenario.engine.phase, isA<GameOverPhase>());
      expect(scenario.timed!.elapsed(), equals(const Duration(seconds: 12)));
    });

    test('should_refuse_undo_and_freeze_timer_when_paused_during_resolution', () {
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
      final factory = unlimitedUndoFactory(isTimed: true);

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
