import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:test/test.dart';

import '../_support/builders/board_builder.dart';
import '../_support/fakes/fake_cell.dart';
import '../_support/fakes/fake_move.dart';
import '../_support/fakes/fake_progress_repository.dart';
import '../_support/fakes/fake_saved_session_repository.dart';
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

    test(
      'should_delegate_checkpoint_to_persist_session_use_case_when_move_accepted_and_skip_when_rejected',
      () async {
        // Given
        final runningGame = await _startFakeGame(pointsPerTurn: 20);
        final savedSessionRepo = FakeSavedSessionRepository();
        final useCase = SubmitMoveUseCase<FakeCell, FakeMove, FakeState>(
          persistSessionUseCase: PersistSessionUseCase(
            savedSessionRepository: savedSessionRepo,
          ),
        );

        // When — Rejected move
        final rejected = await useCase(
          SubmitMoveInput<FakeCell, FakeMove, FakeState>(
            runningGame: runningGame,
            move: const FakeMove.invalid(),
          ),
        );

        // Then — Rejected move does not checkpoint
        expect(rejected.turnResult.accepted, isFalse);
        expect(rejected.sessionSaveFailed, isFalse);
        expect(savedSessionRepo.saveCount, 0);
        expect(await savedSessionRepo.hasSavedSession('fake_variant'), isFalse);

        // When — Accepted non-terminal move
        final accepted = await useCase(
          SubmitMoveInput<FakeCell, FakeMove, FakeState>(
            runningGame: runningGame,
            move: const FakeMove.place(Coord(0, 0), 'A'),
          ),
        );

        // Then — SavedSession checkpointed with moveCount 1
        expect(accepted.turnResult.accepted, isTrue);
        expect(accepted.sessionSaveFailed, isFalse);
        expect(savedSessionRepo.saveCount, 1);
        final saved = await savedSessionRepo.load<FakeState>('fake_variant');
        expect(saved, isNotNull);
        expect(saved!.snapshot.session.moveCount, 1);
        expect(saved.snapshot.session.score, const Score(20));
      },
    );

    test(
      'should_delete_saved_session_and_record_progress_when_terminal_move_accepted',
      () async {
        // Given
        final runningGame = await _startFakeGame(pointsPerTurn: 50);
        final progressRepo = FakeProgressRepository();
        final savedSessionRepo = FakeSavedSessionRepository();
        final useCase = SubmitMoveUseCase<FakeCell, FakeMove, FakeState>(
          recordGameResultUseCase: RecordGameResultUseCase(
            progressRepository: progressRepo,
          ),
          persistSessionUseCase: PersistSessionUseCase(
            savedSessionRepository: savedSessionRepo,
          ),
        );

        // Non-terminal move creates saved session
        await useCase(
          SubmitMoveInput<FakeCell, FakeMove, FakeState>(
            runningGame: runningGame,
            move: const FakeMove.place(Coord(0, 0), 'A'),
          ),
        );
        expect(await savedSessionRepo.hasSavedSession('fake_variant'), isTrue);

        // When — Terminal defeat move
        final terminal = await useCase(
          SubmitMoveInput<FakeCell, FakeMove, FakeState>(
            runningGame: runningGame,
            move: const FakeMove.lose(),
          ),
        );

        // Then — Saved session deleted AND progress recorded
        expect(terminal.turnResult.accepted, isTrue);
        expect(terminal.turnResult.session.status, GameStatus.lost);
        expect(terminal.sessionSaveFailed, isFalse);
        expect(terminal.progressSaveFailed, isFalse);
        expect(terminal.updatedBestScore, 100);
        expect(terminal.isNewBest, isTrue);
        expect(await savedSessionRepo.hasSavedSession('fake_variant'), isFalse);
        expect(savedSessionRepo.deleteCount, 1);
      },
    );

    test(
      'should_preserve_accepted_turn_and_flag_session_save_failed_when_checkpoint_throws',
      () async {
        // Given
        final runningGame = await _startFakeGame(pointsPerTurn: 35);
        final savedSessionRepo = FakeSavedSessionRepository(
          writeError: StateError('session storage full'),
        );
        final useCase = SubmitMoveUseCase<FakeCell, FakeMove, FakeState>(
          persistSessionUseCase: PersistSessionUseCase(
            savedSessionRepository: savedSessionRepo,
          ),
        );

        // When
        final output = await useCase(
          SubmitMoveInput<FakeCell, FakeMove, FakeState>(
            runningGame: runningGame,
            move: const FakeMove.place(Coord(0, 0), 'Z'),
          ),
        );

        // Then — Accepted turn preserved and synced with engine, warning flagged
        expect(output.turnResult.accepted, isTrue);
        expect(output.turnResult.session.score, const Score(35));
        expect(output.turnResult.session.moveCount, 1);
        expect(output.turnResult.session, runningGame.session);
        expect(output.sessionSaveFailed, isTrue);
        expect(output.progressSaveFailed, isFalse);
      },
    );

    test(
      'should_not_flag_session_save_failed_when_terminal_saved_session_delete_throws',
      () async {
        // Given — Losing and winning sessions where deleting saved session fails
        final losingGame = await _startFakeGame(pointsPerTurn: 45);
        final progressRepo = FakeProgressRepository();
        final savedSessionRepo = FakeSavedSessionRepository(
          deleteError: StateError('delete failed'),
        );
        final useCase = SubmitMoveUseCase<FakeCell, FakeMove, FakeState>(
          recordGameResultUseCase: RecordGameResultUseCase(
            progressRepository: progressRepo,
          ),
          persistSessionUseCase: PersistSessionUseCase(
            savedSessionRepository: savedSessionRepo,
          ),
        );

        // When — Terminal defeat move triggers SavedSession.delete failure
        final lossOutput = await useCase(
          SubmitMoveInput<FakeCell, FakeMove, FakeState>(
            runningGame: losingGame,
            move: const FakeMove.lose(),
          ),
        );

        // Then — Terminal turn & progress recording succeed without sessionSaveFailed warning
        expect(lossOutput.turnResult.accepted, isTrue);
        expect(lossOutput.turnResult.session.status, GameStatus.lost);
        expect(lossOutput.sessionSaveFailed, isFalse);
        expect(lossOutput.progressSaveFailed, isFalse);
        expect(lossOutput.updatedBestScore, 45);
        expect(lossOutput.isNewBest, isTrue);

        // Given — Winning session with same deleteError
        final winningGame = await _startFakeGame(pointsPerTurn: 80);

        // When
        final winOutput = await useCase(
          SubmitMoveInput<FakeCell, FakeMove, FakeState>(
            runningGame: winningGame,
            move: const FakeMove.win(),
          ),
        );

        // Then
        expect(winOutput.turnResult.accepted, isTrue);
        expect(winOutput.turnResult.session.status, GameStatus.won);
        expect(winOutput.sessionSaveFailed, isFalse);
        expect(winOutput.progressSaveFailed, isFalse);
        expect(winOutput.updatedBestScore, 80);
      },
    );
  });
}
