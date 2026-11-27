import 'package:hexa/domain/engine/capabilities/timed.dart';
import 'package:hexa/domain/engine/core/game_engine.dart';
import 'package:hexa/domain/engine/core/game_status.dart';
import 'package:hexa/domain/engine/core/score.dart';
import 'package:hexa/domain/engine/events/engine_events.dart';
import 'package:hexa/domain/engine/events/event_publisher.dart';
import 'package:hexa/domain/engine/phases/game_phase.dart';
import 'package:hexa/domain/engine/rules/bonus_multiplier_decorator.dart';
import 'package:hexa/domain/engine/rules/timed_rules_decorator.dart';
import 'package:hexa/domain/topology/coord.dart';
import 'package:test/test.dart';

import '../../../_support/builders/board_builder.dart';
import '../../../_support/fakes/fake_cell.dart';
import '../../../_support/fakes/fake_move.dart';
import '../../../_support/fakes/fake_state.dart';
import '../../../_support/fakes/recording_observer.dart';
import '../../../_support/fakes/stub_rules.dart';

class _StubTimer implements ITimed {
  Duration current;
  _StubTimer(this.current);

  @override
  Duration elapsed() => current;
}

void main() {
  FakeState emptyState() => FakeState(
    board: BoardBuilder.hex<FakeCell>(radius: 2).build(),
  );

  group('GameEngine lifecycle and turn pipeline', () {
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

    test('should_initialize_zero_score_and_playing_phase_when_started', () {
      // Given
      final engine = GameEngine<FakeCell, FakeMove, FakeState>(
        rules: StubRules(),
        scoring: const FixedScoringPolicy(10),
      );
      final initial = emptyState();

      // When
      final session = engine.start(initial);

      // Then
      expect(session.state, equals(initial));
      expect(session.score, equals(Score.zero));
      expect(session.moveCount, equals(0));
      expect(session.status, equals(GameStatus.playing));
      expect(engine.phase, isA<PlayingPhase>());
    });

    test('should_reject_invalid_move_without_mutating_session_or_publishing_events', () {
      // Given
      final observer = RecordingObserver();
      final engine = GameEngine<FakeCell, FakeMove, FakeState>(
        rules: StubRules(),
        scoring: const FixedScoringPolicy(10),
      )..subscribe(observer);
      final initialSession = engine.start(emptyState());

      // When
      final result = engine.submit(const FakeMove.invalid());

      // Then
      expect(result.accepted, isFalse);
      expect(result.rejection?.code, equals('stub.invalid_move'));
      expect(result.events, isEmpty);
      expect(result.session, equals(initialSession));
      expect(engine.session, equals(initialSession));
      expect(observer.events, isEmpty);
    });

    test('should_execute_full_turn_pipeline_and_publish_ordered_events_when_move_is_valid', () {
      // Given
      final observer = RecordingObserver();
      final rules = StubRules(resolutionStepsPerTurn: 2);
      final engine = GameEngine<FakeCell, FakeMove, FakeState>(
        rules: rules,
        scoring: const EventCountScoringPolicy(5),
      )..subscribe(observer);
      engine.start(emptyState());
      const move = FakeMove.place(Coord(0, 0), 'X');

      // When
      final result = engine.submit(move);

      // Then
      expect(result.accepted, isTrue);
      expect(result.rejection, isNull);
      expect(result.session.moveCount, equals(1));
      expect(result.session.state.board.get(const Coord(0, 0)), equals(const FakeCell('X')));
      expect(result.session.state.resolvedCount, equals(2));
      expect(result.session.score, equals(const Score(15))); // 3 FakeStepEvents * 5
      expect(result.events, equals(const [
        FakeStepEvent('placed:X'),
        FakeStepEvent('resolve:1'),
        FakeStepEvent('resolve:2'),
        MovePlayed<FakeMove>(move),
      ]));
      expect(observer.events, equals(result.events));
    });

    test('should_terminate_resolution_loop_at_max_steps_and_commit_state_when_resolver_never_stabilizes', () {
      // Given
      final rules = StubRules.withInfiniteResolution();
      final engine = GameEngine<FakeCell, FakeMove, FakeState>(
        rules: rules,
        scoring: const FixedScoringPolicy(1),
      );
      engine.start(emptyState());

      // When
      final result = engine.submit(const FakeMove.noop());

      // Then
      expect(result.accepted, isTrue);
      expect(rules.resolutionStepsExecuted, equals(GameEngine.maxResolutionSteps));
      expect(result.session.state.resolvedCount, equals(GameEngine.maxResolutionSteps));
      expect(result.session.moveCount, equals(1));
      expect(engine.phase, isA<PlayingPhase>());
    });

    test('should_transition_to_victory_phase_and_reject_subsequent_moves_when_outcome_is_won', () {
      // Given
      final observer = RecordingObserver();
      final engine = GameEngine<FakeCell, FakeMove, FakeState>(
        rules: StubRules(),
        scoring: const FixedScoringPolicy(25),
      )..subscribe(observer);
      engine.start(emptyState());

      // When
      final winResult = engine.submit(const FakeMove.win());
      final afterWin = engine.submit(const FakeMove.noop());

      // Then
      expect(winResult.session.status, equals(GameStatus.won));
      expect(engine.phase, isA<VictoryPhase>());
      expect(observer.events.last, isA<Victory>());
      expect(afterWin.accepted, isFalse);
      expect(afterWin.rejection?.code, equals('engine.victory'));
      expect(afterWin.session.moveCount, equals(1));
    });

    test('should_transition_to_game_over_phase_and_reject_subsequent_moves_when_outcome_is_lost', () {
      // Given
      final observer = RecordingObserver();
      final engine = GameEngine<FakeCell, FakeMove, FakeState>(
        rules: StubRules(),
        scoring: const FixedScoringPolicy(0),
      )..subscribe(observer);
      engine.start(emptyState());

      // When
      final lossResult = engine.submit(const FakeMove.lose());
      final afterLoss = engine.submit(const FakeMove.noop());

      // Then
      expect(lossResult.session.status, equals(GameStatus.lost));
      expect(engine.phase, isA<GameOverPhase>());
      expect(observer.events.last, isA<GameOver>());
      expect(afterLoss.accepted, isFalse);
      expect(afterLoss.rejection?.code, equals('engine.game_over'));
    });

    test('should_reject_moves_while_paused_and_accept_moves_after_resume', () {
      // Given
      final engine = GameEngine<FakeCell, FakeMove, FakeState>(
        rules: StubRules(),
        scoring: const FixedScoringPolicy(10),
      );
      engine.start(emptyState());

      // When
      engine.pause();
      final whilePaused = engine.submit(const FakeMove.noop());
      engine.resume();
      final afterResume = engine.submit(const FakeMove.noop());

      // Then
      expect(whilePaused.accepted, isFalse);
      expect(whilePaused.rejection?.code, equals('engine.paused'));
      expect(afterResume.accepted, isTrue);
      expect(afterResume.session.moveCount, equals(1));
      expect(engine.phase, isA<PlayingPhase>());
    });

    test('should_defer_pause_until_turn_completes_when_pause_arrives_during_resolution', () {
      // Given (UC-007 A1)
      late GameEngine<FakeCell, FakeMove, FakeState> engine;
      var moveRejectedDuringResolution = false;
      final rules = StubRules(
        resolutionStepsPerTurn: 1,
        onResolveStep: (_) {
          final midTurn = engine.submit(const FakeMove.noop());
          moveRejectedDuringResolution =
              !midTurn.accepted && midTurn.rejection?.code == 'engine.resolving';
          engine.pause();
        },
      );
      engine = GameEngine<FakeCell, FakeMove, FakeState>(
        rules: rules,
        scoring: const FixedScoringPolicy(5),
      );
      engine.start(emptyState());

      // When
      final result = engine.submit(const FakeMove.noop());

      // Then
      expect(moveRejectedDuringResolution, isTrue);
      expect(result.accepted, isTrue);
      expect(result.session.moveCount, equals(1));
      expect(engine.phase, isA<PausedPhase>());
    });

    test('should_rollback_atomically_to_playing_phase_when_rule_or_scoring_throws', () {
      // Given (UC-004 E1)
      final observer = RecordingObserver();
      final engineApplyFail = GameEngine<FakeCell, FakeMove, FakeState>(
        rules: StubRules(),
        scoring: const FixedScoringPolicy(10),
      )..subscribe(observer);
      final beforeApply = engineApplyFail.start(emptyState());

      final engineScoreFail = GameEngine<FakeCell, FakeMove, FakeState>(
        rules: StubRules(resolutionStepsPerTurn: 1),
        scoring: const ThrowingScoringPolicy(),
      )..subscribe(observer);
      final beforeScore = engineScoreFail.start(emptyState());

      final engineResolveFail = GameEngine<FakeCell, FakeMove, FakeState>(
        rules: StubRules(resolutionStepsPerTurn: 1, throwInResolve: true),
        scoring: const FixedScoringPolicy(10),
      )..subscribe(observer);
      final beforeResolve = engineResolveFail.start(emptyState());

      final engineEvalFail = GameEngine<FakeCell, FakeMove, FakeState>(
        rules: StubRules(throwInEvaluate: true),
        scoring: const FixedScoringPolicy(10),
      )..subscribe(observer);
      final beforeEval = engineEvalFail.start(emptyState());

      // When / Then
      expect(
        () => engineApplyFail.submit(const FakeMove.throwInApply()),
        throwsStateError,
      );
      expect(engineApplyFail.session, equals(beforeApply));
      expect(engineApplyFail.phase, isA<PlayingPhase>());

      expect(
        () => engineScoreFail.submit(const FakeMove.place(Coord(0, 0), 'A')),
        throwsStateError,
      );
      expect(engineScoreFail.session, equals(beforeScore));
      expect(engineScoreFail.phase, isA<PlayingPhase>());

      expect(
        () => engineResolveFail.submit(const FakeMove.place(Coord(0, 0), 'A')),
        throwsStateError,
      );
      expect(engineResolveFail.session, equals(beforeResolve));
      expect(engineResolveFail.phase, isA<PlayingPhase>());

      expect(
        () => engineEvalFail.submit(const FakeMove.place(Coord(0, 0), 'A')),
        throwsStateError,
      );
      expect(engineEvalFail.session, equals(beforeEval));
      expect(engineEvalFail.phase, isA<PlayingPhase>());
      expect(observer.events, isEmpty);
    });

    test('should_resynchronize_phase_when_restoring_prior_session', () {
      // Given
      final engine = GameEngine<FakeCell, FakeMove, FakeState>(
        rules: StubRules(),
        scoring: const FixedScoringPolicy(10),
      );
      final initial = engine.start(emptyState());
      engine.submit(const FakeMove.win());
      expect(engine.phase, isA<VictoryPhase>());

      // When
      engine.restore(initial);

      // Then
      expect(engine.session, equals(initial));
      expect(engine.phase, isA<PlayingPhase>());
      expect(engine.submit(const FakeMove.noop()).accepted, isTrue);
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
      expect(second.events, equals(const [FakeStepEvent('e1'), FakeStepEvent('e2')]));
    });
  });

  group('Scoring and Rules decorators', () {
    test('should_apply_constant_and_dynamic_multipliers_when_decorating_scoring_policy', () {
      // Given
      const base = FixedScoringPolicy(10);
      final constantTriple = BonusMultiplierDecorator<FakeState>(
        inner: base,
        multiplier: 3,
      );
      final dynamicCombo = BonusMultiplierDecorator<FakeState>.dynamic(
        inner: base,
        multiplierOf: (_, events) => events.length,
      );
      final state = emptyState();
      const events = [FakeStepEvent('a'), FakeStepEvent('b')];

      // When / Then
      expect(constantTriple.score(state, events), equals(const Score(30)));
      expect(dynamicCombo.score(state, events), equals(const Score(20)));
      expect(
        () => BonusMultiplierDecorator<FakeState>(inner: base, multiplier: -1),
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
      final engine = GameEngine<FakeCell, FakeMove, FakeState>(
        rules: rules,
        scoring: const FixedScoringPolicy(10),
      );
      engine.start(emptyState());

      // When — within time limit
      final beforeLimit = engine.submit(const FakeMove.noop());

      // When — after time limit expires
      timer.current = const Duration(seconds: 30);
      final afterLimit = engine.submit(const FakeMove.noop());

      // Then
      expect(beforeLimit.accepted, isTrue);
      expect(afterLimit.accepted, isFalse);
      expect(afterLimit.rejection?.code, equals('rules.time_expired'));
      expect(rules.evaluate(emptyState()), equals(GameStatus.lost));
    });
  });
}
