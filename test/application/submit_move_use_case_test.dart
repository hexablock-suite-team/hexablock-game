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

    test(
      'should_not_record_game_result_when_accepted_move_is_non_terminal',
      () async {
        // Given
        final runningGame = await _startFakeGame(pointsPerTurn: 30);
        final progressRepo = FakeProgressRepository();
        final useCase = SubmitMoveUseCase<FakeCell, FakeMove, FakeState>(
          recordGameResultUseCase: RecordGameResultUseCase(
            progressRepository: progressRepo,
          ),
        );

        // When
        final output = await useCase(
          SubmitMoveInput<FakeCell, FakeMove, FakeState>(
            runningGame: runningGame,
            move: const FakeMove.place(Coord(0, 0), 'A'),
          ),
        );

        // Then
        expect(output.turnResult.accepted, isTrue);
        expect(output.turnResult.session.status, GameStatus.playing);
        expect(output.updatedBestScore, isNull);
        expect(output.isNewBest, isFalse);
        expect(output.progressSaveFailed, isFalse);
        expect(progressRepo.saveCount, 0);
      },
    );

    test(
      'should_delegate_to_record_game_result_and_return_updated_best_when_move_ends_in_loss_or_victory',
      () async {
        // Given — Losing terminal move beats prior best (10 -> 40)
        final losingGame = await _startFakeGame(pointsPerTurn: 40);
        final lossRepo = FakeProgressRepository(
          initial: <String, Progress>{
            'fake_variant': Progress.highScore('fake_variant', 10),
          },
        );
        final lossUseCase = SubmitMoveUseCase<FakeCell, FakeMove, FakeState>(
          recordGameResultUseCase: RecordGameResultUseCase(
            progressRepository: lossRepo,
          ),
        );

        // When
        final lossOutput = await lossUseCase(
          SubmitMoveInput<FakeCell, FakeMove, FakeState>(
            runningGame: losingGame,
            move: const FakeMove.lose(),
          ),
        );

        // Then
        expect(lossOutput.turnResult.accepted, isTrue);
        expect(lossOutput.turnResult.session.status, GameStatus.lost);
        expect(lossOutput.updatedBestScore, 40);
        expect(lossOutput.isNewBest, isTrue);
        expect(lossOutput.progressSaveFailed, isFalse);
        expect(lossRepo.saveCount, 1);
        expect(lossRepo.snapshot['fake_variant']!.bestScore, 40);

        // Given — Winning terminal move scores below prior best (100 stays 100)
        final winningGame = await _startFakeGame(pointsPerTurn: 25);
        final winRepo = FakeProgressRepository(
          initial: <String, Progress>{
            'fake_variant': Progress.highScore('fake_variant', 100),
          },
        );
        final winUseCase = SubmitMoveUseCase<FakeCell, FakeMove, FakeState>(
          recordGameResultUseCase: RecordGameResultUseCase(
            progressRepository: winRepo,
          ),
        );

        // When
        final winOutput = await winUseCase(
          SubmitMoveInput<FakeCell, FakeMove, FakeState>(
            runningGame: winningGame,
            move: const FakeMove.win(),
          ),
        );

        // Then
        expect(winOutput.turnResult.accepted, isTrue);
        expect(winOutput.turnResult.session.status, GameStatus.won);
        expect(winOutput.updatedBestScore, 100);
        expect(winOutput.isNewBest, isFalse);
        expect(winOutput.progressSaveFailed, isFalse);
        expect(winRepo.saveCount, 1);
        expect(winRepo.snapshot['fake_variant']!.bestScore, 100);
      },
    );

    test(
      'should_preserve_accepted_terminal_turn_and_flag_progress_save_failed_when_record_result_throws',
      () async {
        // Given
        final runningGame = await _startFakeGame(pointsPerTurn: 60);
        final progressRepo = FakeProgressRepository(
          initial: <String, Progress>{
            'fake_variant': Progress.highScore('fake_variant', 20),
          },
          writeError: StateError('storage unavailable'),
        );
        final useCase = SubmitMoveUseCase<FakeCell, FakeMove, FakeState>(
          recordGameResultUseCase: RecordGameResultUseCase(
            progressRepository: progressRepo,
          ),
        );

        // When
        final output = await useCase(
          SubmitMoveInput<FakeCell, FakeMove, FakeState>(
            runningGame: runningGame,
            move: const FakeMove.lose(),
          ),
        );

        // Then — Accepted terminal turn is preserved and synchronized with engine
        expect(output.turnResult.accepted, isTrue);
        expect(output.turnResult.session.status, GameStatus.lost);
        expect(output.turnResult.session.score, const Score(60));
        expect(output.turnResult.session, runningGame.session);
        expect(output.progressSaveFailed, isTrue);
        expect(output.updatedBestScore, isNull);
        expect(output.isNewBest, isFalse);
        expect(progressRepo.snapshot['fake_variant']!.bestScore, 20);
      },
    );
  });
}
