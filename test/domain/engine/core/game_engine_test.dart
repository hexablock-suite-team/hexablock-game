import 'package:hexa/domain/domain.dart';
import 'package:test/test.dart';

import '../../../_support/builders/board_builder.dart';
import '../../../_support/fakes/fake_cell.dart';
import '../../../_support/fakes/fake_move.dart';
import '../../../_support/fakes/fake_state.dart';
import '../../../_support/fakes/recording_observer.dart';
import '../../../_support/fakes/stub_rules.dart';
import '../../../_support/scenarios/engine_scenario.dart';

class _StubTimer implements ITimed {
  Duration current;
  _StubTimer(this.current);

  @override
  Duration elapsed() => current;
}

void main() {
  FakeState emptyState([IGameConfig? _]) => FakeState(
    board: BoardBuilder.hex<FakeCell>(radius: 2).build(),
  );

  EngineScenario<FakeCell, FakeMove, FakeState> assembleScenario({
    required IGameRules<FakeCell, FakeMove, FakeState> Function(IRandomSource)
    rulesBuilder,
    IScoringPolicy<FakeState> scoring = const FixedScoringPolicy(10),
  }) => EngineScenario.assemble(
    factory: StubVariantFactory<FakeCell, FakeMove, FakeState>(
      rulesBuilder: rulesBuilder,
      scoring: scoring,
      initialStateBuilder: emptyState,
    ),
    config: const EndlessConfig(seed: 42),
  );

  group('GameEngine pre-start guard', () {
    test('should_throw_state_error_when_operated_before_start', () {
      // Given
      final engine = GameEngine<FakeCell, FakeMove, FakeState>(
        rules: StubRules(),
        scoring: const FixedScoringPolicy(10),
      );

      // When / Then
      expect(() => engine.session, throwsStateError);
      expect(() => engine.submit(const FakeMove.noop()), throwsStateError);
      expect(() => engine.pause(), throwsStateError);
      expect(() => engine.resume(), throwsStateError);
    });
  });

  group('GameEngine turn pipeline via GameEngineAssembler', () {
    test('should_initialize_zero_score_and_playing_phase_when_assembled', () {
      // Given / When
      final scenario = assembleScenario(rulesBuilder: (_) => StubRules());

      // Then
      expect(scenario.session.state, equals(emptyState()));
      expect(scenario.session.score, equals(Score.zero));
      expect(scenario.session.moveCount, equals(0));
      expect(scenario.session.status, equals(GameStatus.playing));
      expect(scenario.engine.phase, isA<PlayingPhase>());
    });

    test('should_leave_session_untouched_and_publish_no_events_when_move_is_invalid', () {
      // Given
      final scenario = assembleScenario(rulesBuilder: (_) => StubRules());
      final initialSession = scenario.session;

      // When
      final result = scenario.play(const FakeMove.invalid());

      // Then
      expect(result.accepted, isFalse);
      expect(result.rejection?.code, equals('stub.invalid_move'));
      expect(result.events, isEmpty);
      expect(result.session, equals(initialSession));
      expect(scenario.session, equals(initialSession));
      expect(scenario.events, isEmpty);
    });

    test('should_execute_full_turn_pipeline_and_publish_ordered_events_when_move_is_valid', () {
      // Given
      final rules = StubRules(resolutionStepsPerTurn: 2);
      final scenario = assembleScenario(
        rulesBuilder: (_) => rules,
        scoring: const EventCountScoringPolicy(5),
      );
      const move = FakeMove.place(Coord(0, 0), 'X');

      // When
      final result = scenario.play(move);

      // Then
      expect(result.accepted, isTrue);
      expect(result.rejection, isNull);
      expect(result.session.moveCount, equals(1));
      expect(
        result.session.state.board.get(const Coord(0, 0)),
        equals(const FakeCell('X')),
      );
      expect(result.session.state.resolvedCount, equals(2));
      expect(result.session.score, equals(const Score(15)));
      expect(
        result.events,
        equals(const [
          FakeStepEvent('placed:X'),
          FakeStepEvent('resolve:1'),
          FakeStepEvent('resolve:2'),
          MovePlayed<FakeMove>(move),
        ]),
      );
      expect(scenario.events, equals(result.events));
    });

    test('should_terminate_resolution_loop_at_max_steps_and_commit_state_when_resolver_never_stabilizes', () {
      // Given
      final rules = StubRules.withInfiniteResolution();
      final scenario = assembleScenario(
        rulesBuilder: (_) => rules,
        scoring: const FixedScoringPolicy(1),
      );

      // When
      final result = scenario.play(const FakeMove.noop());

      // Then
      expect(result.accepted, isTrue);
      expect(rules.resolutionStepsExecuted, equals(GameEngine.maxResolutionSteps));
      expect(
        result.session.state.resolvedCount,
        equals(GameEngine.maxResolutionSteps),
      );
      expect(result.session.moveCount, equals(1));
      expect(scenario.engine.phase, isA<PlayingPhase>());
    });

    test('should_transition_to_victory_phase_and_reject_subsequent_moves_when_outcome_is_won', () {
      // Given
      final scenario = assembleScenario(
        rulesBuilder: (_) => StubRules(),
        scoring: const FixedScoringPolicy(25),
      );

      // When
      final winResult = scenario.play(const FakeMove.win());
      final afterWin = scenario.play(const FakeMove.noop());

      // Then
      expect(winResult.session.status, equals(GameStatus.won));
      expect(scenario.engine.phase, isA<VictoryPhase>());
      expect(scenario.events.last, isA<Victory>());
      expect(afterWin.accepted, isFalse);
      expect(afterWin.rejection, equals(Rejection.engineVictory));
      expect(afterWin.session.moveCount, equals(1));
    });

    test('should_transition_to_game_over_phase_and_reject_subsequent_moves_when_outcome_is_lost', () {
      // Given
      final scenario = assembleScenario(
        rulesBuilder: (_) => StubRules(),
        scoring: const FixedScoringPolicy(0),
      );

      // When
      final lossResult = scenario.play(const FakeMove.lose());
      final afterLoss = scenario.play(const FakeMove.noop());

      // Then
      expect(lossResult.session.status, equals(GameStatus.lost));
      expect(scenario.engine.phase, isA<GameOverPhase>());
      expect(scenario.events.last, isA<GameOver>());
      expect(afterLoss.accepted, isFalse);
      expect(afterLoss.rejection, equals(Rejection.engineGameOver));
    });

    test('should_reject_moves_and_resume_play_when_engine_is_paused_and_resumed', () {
      // Given
      final scenario = assembleScenario(rulesBuilder: (_) => StubRules());

      // When
      scenario.pause();
      final whilePaused = scenario.play(const FakeMove.noop());
      scenario.resume();
      final afterResume = scenario.play(const FakeMove.noop());

      // Then
      expect(whilePaused.accepted, isFalse);
      expect(whilePaused.rejection, equals(Rejection.enginePaused));
      expect(afterResume.accepted, isTrue);
      expect(afterResume.session.moveCount, equals(1));
      expect(scenario.engine.phase, isA<PlayingPhase>());
    });

    test('should_defer_pause_until_turn_completes_when_pause_arrives_during_resolution', () {
      // Given (UC-007 A1)
      late EngineScenario<FakeCell, FakeMove, FakeState> scenario;
      var moveRejectedDuringResolution = false;
      scenario = assembleScenario(
        rulesBuilder: (_) => StubRules(
          resolutionStepsPerTurn: 1,
          onResolveStep: (_) {
            final midTurn = scenario.play(const FakeMove.noop());
            moveRejectedDuringResolution =
                !midTurn.accepted &&
                midTurn.rejection == Rejection.engineResolving;
            scenario.pause();
          },
        ),
        scoring: const FixedScoringPolicy(5),
      );

      // When
      final result = scenario.play(const FakeMove.noop());

      // Then
      expect(moveRejectedDuringResolution, isTrue);
      expect(result.accepted, isTrue);
      expect(result.session.moveCount, equals(1));
      expect(scenario.engine.phase, isA<PausedPhase>());
    });

    test('should_keep_terminal_phase_over_deferred_pause_when_resolving_turn_ends_in_victory_or_defeat', () {
      // Given
      late EngineScenario<FakeCell, FakeMove, FakeState> winScenario;
      winScenario = assembleScenario(
        rulesBuilder: (_) => StubRules(
          resolutionStepsPerTurn: 1,
          onResolveStep: (_) => winScenario.pause(),
        ),
      );
      late EngineScenario<FakeCell, FakeMove, FakeState> lossScenario;
      lossScenario = assembleScenario(
        rulesBuilder: (_) => StubRules(
          resolutionStepsPerTurn: 1,
          onResolveStep: (_) => lossScenario.pause(),
        ),
      );

      // When
      winScenario.play(const FakeMove.win());
      lossScenario.play(const FakeMove.lose());

      // Then
      expect(winScenario.engine.phase, isA<VictoryPhase>());
      expect(lossScenario.engine.phase, isA<GameOverPhase>());
    });

    test('should_rollback_atomically_to_playing_phase_when_rule_or_scoring_throws', () {
      // Given (UC-004 E1)
      final applyFail = assembleScenario(rulesBuilder: (_) => StubRules());
      final beforeApply = applyFail.session;

      final scoreFail = assembleScenario(
        rulesBuilder: (_) => StubRules(resolutionStepsPerTurn: 1),
        scoring: const ThrowingScoringPolicy(),
      );
      final beforeScore = scoreFail.session;

      final resolveFail = assembleScenario(
        rulesBuilder: (_) => StubRules(
          resolutionStepsPerTurn: 1,
          throwInResolve: true,
        ),
      );
      final beforeResolve = resolveFail.session;

      final evalFail = assembleScenario(
        rulesBuilder: (_) => StubRules(throwInEvaluate: true),
      );
      final beforeEval = evalFail.session;

      // When / Then
      expect(
        () => applyFail.play(const FakeMove.throwInApply()),
        throwsStateError,
      );
      expect(applyFail.session, equals(beforeApply));
      expect(applyFail.engine.phase, isA<PlayingPhase>());
      expect(applyFail.events, isEmpty);

      expect(
        () => scoreFail.play(const FakeMove.place(Coord(0, 0), 'A')),
        throwsStateError,
      );
      expect(scoreFail.session, equals(beforeScore));
      expect(scoreFail.engine.phase, isA<PlayingPhase>());
      expect(scoreFail.events, isEmpty);

      expect(
        () => resolveFail.play(const FakeMove.place(Coord(0, 0), 'A')),
        throwsStateError,
      );
      expect(resolveFail.session, equals(beforeResolve));
      expect(resolveFail.engine.phase, isA<PlayingPhase>());
      expect(resolveFail.events, isEmpty);

      expect(
        () => evalFail.play(const FakeMove.place(Coord(0, 0), 'A')),
        throwsStateError,
      );
      expect(evalFail.session, equals(beforeEval));
      expect(evalFail.engine.phase, isA<PlayingPhase>());
      expect(evalFail.events, isEmpty);
    });

    test('should_keep_committed_terminal_phase_when_observer_throws_during_publish', () {
      // Given
      final scenario = assembleScenario(rulesBuilder: (_) => StubRules());
      scenario.engine.subscribe(
        RecordingObserver(
          onReceived: (_) => throw StateError('Subscriber failure'),
        ),
      );

      // When / Then
      expect(() => scenario.play(const FakeMove.win()), throwsStateError);
      expect(scenario.session.status, equals(GameStatus.won));
      expect(scenario.engine.phase, isA<VictoryPhase>());
    });

    test('should_resynchronize_phase_when_restoring_prior_session', () {
      // Given
      final scenario = assembleScenario(rulesBuilder: (_) => StubRules());
      final initial = scenario.session;
      scenario.play(const FakeMove.win());
      expect(scenario.engine.phase, isA<VictoryPhase>());

      // When
      scenario.engine.restore(initial);

      // Then
      expect(scenario.session, equals(initial));
      expect(scenario.engine.phase, isA<PlayingPhase>());
      expect(scenario.play(const FakeMove.noop()).accepted, isTrue);
    });
  });

  group('EventPublisher', () {
    test('should_dispatch_safely_when_observer_unsubscribes_during_publish', () {
      // Given
      final publisher = EventPublisher();
      late RecordingObserver first;
      final second = RecordingObserver();
      first = RecordingObserver(
        onReceived: (_) => publisher.unsubscribe(first),
      );
      publisher.subscribe(first);
      publisher.subscribe(second);

      // When
      publisher.publish(const [FakeStepEvent('e1'), FakeStepEvent('e2')]);

      // Then
      expect(first.events, equals(const [FakeStepEvent('e1')]));
      expect(
        second.events,
        equals(const [FakeStepEvent('e1'), FakeStepEvent('e2')]),
      );
    });
  });

  group('Scoring and Rules decorators via GameEngineAssembler', () {
    test('should_apply_constant_and_dynamic_multipliers_when_decorating_scoring_policy', () {
      // Given
      final constantScenario = assembleScenario(
        rulesBuilder: (_) => StubRules(),
        scoring: BonusMultiplierDecorator<FakeState>(
          inner: const FixedScoringPolicy(10),
          multiplier: 3,
        ),
      );
      final dynamicScenario = assembleScenario(
        rulesBuilder: (_) => StubRules(resolutionStepsPerTurn: 1),
        scoring: BonusMultiplierDecorator<FakeState>.dynamic(
          inner: const FixedScoringPolicy(10),
          multiplierOf: (_, events) => events.length,
        ),
      );

      // When
      final constantResult = constantScenario.play(const FakeMove.noop());
      // Events for dynamicScenario: resolve:1 + MovePlayed = 2 events -> 10 * 2 = 20
      final dynamicResult = dynamicScenario.play(const FakeMove.noop());

      // Then
      expect(constantResult.session.score, equals(const Score(30)));
      expect(dynamicResult.session.score, equals(const Score(20)));
      expect(
        () => BonusMultiplierDecorator<FakeState>(
          inner: const FixedScoringPolicy(10),
          multiplier: -1,
        ),
        throwsArgumentError,
      );
    });

    test('should_reject_moves_and_evaluate_loss_when_timed_rules_limit_is_exceeded', () {
      // Given
      final timer = _StubTimer(const Duration(seconds: 10));
      final rules = TimedRulesDecorator<FakeCell, FakeMove, FakeState>(
        inner: StubRules(),
        timer: timer,
        timeLimit: const Duration(seconds: 30),
      );
      final scenario = assembleScenario(rulesBuilder: (_) => rules);

      // When — within time limit
      final beforeLimit = scenario.play(const FakeMove.noop());

      // When — after time limit expires
      timer.current = const Duration(seconds: 30);
      final afterLimit = scenario.play(const FakeMove.noop());

      // Then
      expect(beforeLimit.accepted, isTrue);
      expect(afterLimit.accepted, isFalse);
      expect(afterLimit.rejection, equals(Rejection.timeExpired));
      expect(rules.evaluate(emptyState()), equals(GameStatus.lost));
    });
  });
}
