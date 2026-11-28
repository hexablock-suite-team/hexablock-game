import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:test/test.dart';

import '../_support/builders/board_builder.dart';
import '../_support/fakes/fake_cell.dart';
import '../_support/fakes/fake_move.dart';
import '../_support/fakes/fake_progress_repository.dart';
import '../_support/fakes/fake_seed_generator.dart';
import '../_support/fakes/fake_state.dart';
import '../_support/fakes/stub_rules.dart';
import '../_support/scenarios/engine_scenario.dart';

Future<RunningGame<FakeCell, FakeMove, FakeState>> _startFakeGame({
  int pointsPerTurn = 15,
}) async {
  final factory = StubVariantFactory<FakeCell, FakeMove, FakeState>(
    gameId: 'fake_variant',
    mode: GameMode.endless,
    rulesBuilder: (rng) => StubRules(rng: rng),
    scoring: FixedScoringPolicy(pointsPerTurn),
    initialStateBuilder: (_) =>
        FakeState(board: BoardBuilder.hex<FakeCell>(radius: 1).build()),
  );
  final startUseCase = StartGameUseCase<FakeCell, FakeMove, FakeState>(
    progressRepository: FakeProgressRepository(),
    seedGenerator: FakeSeedGenerator(const [42]),
  );
  final started = await startUseCase(StartGameInput(factory: factory));
  return started.runningGame;
}

void main() {
  group('SubmitMoveUseCase', () {
    test(
      'should_return_accepted_turn_result_and_updated_session_when_valid_move_submitted',
      () async {
        // Given
        final runningGame = await _startFakeGame(pointsPerTurn: 25);
        const IUseCase<
          SubmitMoveInput<FakeCell, FakeMove, FakeState>,
          SubmitMoveOutput<FakeCell, FakeState>
        >
        useCase = SubmitMoveUseCase<FakeCell, FakeMove, FakeState>();

        // When
        final output = await useCase(
          SubmitMoveInput<FakeCell, FakeMove, FakeState>(
            runningGame: runningGame,
            move: const FakeMove.place(Coord(0, 0), 'A'),
          ),
        );

        // Then
        expect(output.turnResult.accepted, isTrue);
        expect(output.turnResult.rejection, isNull);
        expect(output.turnResult.session.moveCount, 1);
        expect(output.turnResult.session.score, const Score(25));
        expect(
          output.turnResult.session.state.board.get(const Coord(0, 0)),
          const FakeCell('A'),
        );
        expect(
          output.turnResult.events,
          containsAll(<Object>[
            const FakeStepEvent('placed:A'),
          ]),
        );
      },
    );

    test(
      'should_return_rejected_turn_result_without_mutating_session_when_invalid_move_submitted',
      () async {
        // Given
        final runningGame = await _startFakeGame(pointsPerTurn: 25);
        final beforeSession = runningGame.session;
        const useCase = SubmitMoveUseCase<FakeCell, FakeMove, FakeState>();

        // When
        final output = await useCase(
          SubmitMoveInput<FakeCell, FakeMove, FakeState>(
            runningGame: runningGame,
            move: const FakeMove.invalid(),
          ),
        );

        // Then
        expect(output.turnResult.accepted, isFalse);
        expect(output.turnResult.rejection, isNotNull);
        expect(output.turnResult.rejection!.code, 'stub.invalid_move');
        expect(output.turnResult.session, beforeSession);
        expect(runningGame.session.moveCount, 0);
        expect(runningGame.session.score, Score.zero);
        expect(runningGame.session.state.board.occupiedCount, 0);
      },
    );

    test(
      'should_rethrow_unexpected_exception_and_preserve_engine_session_when_turn_execution_fails',
      () async {
        // Given
        final runningGame = await _startFakeGame(pointsPerTurn: 10);
        const useCase = SubmitMoveUseCase<FakeCell, FakeMove, FakeState>();
        await useCase(
          SubmitMoveInput<FakeCell, FakeMove, FakeState>(
            runningGame: runningGame,
            move: const FakeMove.place(Coord(0, 0), 'A'),
          ),
        );
        final sessionBeforeFailure = runningGame.session;

        // When / Then
        await expectLater(
          () => useCase(
            SubmitMoveInput<FakeCell, FakeMove, FakeState>(
              runningGame: runningGame,
              move: const FakeMove.throwInApply(),
            ),
          ),
          throwsA(isA<StateError>()),
        );
        expect(runningGame.session, sessionBeforeFailure);
        expect(runningGame.engine.phase.isActivePlay, isTrue);
      },
    );
  });
}
