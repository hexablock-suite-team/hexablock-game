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
  IUndoHistory<FakeState>? Function()? historyBuilder,
}) async {
  final factory = StubVariantFactory<FakeCell, FakeMove, FakeState>(
    gameId: 'fake_undo_variant',
    mode: GameMode.endless,
    rulesBuilder: (rng) => StubRules(rng: rng),
    scoring: FixedScoringPolicy(pointsPerTurn),
    initialStateBuilder: (_) =>
        FakeState(board: BoardBuilder.hex<FakeCell>(radius: 1).build()),
    historyBuilder: historyBuilder,
  );
  final startUseCase = StartGameUseCase<FakeCell, FakeMove, FakeState>(
    progressRepository: FakeProgressRepository(),
    seedGenerator: FakeSeedGenerator(const [42]),
  );
  final started = await startUseCase(StartGameInput(factory: factory));
  return started.runningGame;
}

void main() {
  group('UndoMoveUseCase', () {
    test('should_restore_prior_session_and_random_snapshot_when_undoable_engine_has_history', () async {
      // Given
      final runningGame = await _startFakeGame(
        pointsPerTurn: 20,
        historyBuilder: () =>
            BoundedUndoHistory<FakeState>(limit: 1, allowRedo: false),
      );
      const submitMove = SubmitMoveUseCase<FakeCell, FakeMove, FakeState>();
      const IUseCase<
        UndoMoveInput<FakeCell, FakeMove, FakeState>,
        UndoMoveOutput<FakeCell, FakeState>
      >
      undoMove = UndoMoveUseCase<FakeCell, FakeMove, FakeState>();

      final firstTurn = await submitMove(
        SubmitMoveInput<FakeCell, FakeMove, FakeState>(
          runningGame: runningGame,
          move: const FakeMove.spawnRandom(),
        ),
      );
      final firstRoll = firstTurn.turnResult.session.state.lastSpawnedRoll;
      expect(firstRoll, isNotNull);

      // When
      final undoneOutput = await undoMove(
        UndoMoveInput<FakeCell, FakeMove, FakeState>(runningGame: runningGame),
      );

      // Then
      expect(undoneOutput.undone, isTrue);
      expect(undoneOutput.sessionSaveFailed, isFalse);
      expect(undoneOutput.session.moveCount, 0);
      expect(undoneOutput.session.score, Score.zero);
      expect(undoneOutput.session.state.lastSpawnedRoll, isNull);
      expect(runningGame.undoable!.canUndo, isFalse);

      final replayedTurn = await submitMove(
        SubmitMoveInput<FakeCell, FakeMove, FakeState>(
          runningGame: runningGame,
          move: const FakeMove.spawnRandom(),
        ),
      );
      expect(replayedTurn.turnResult.session.state.lastSpawnedRoll, firstRoll);
    });

    test('should_recheckpoint_saved_session_when_undo_restores_positive_move_count', () async {
      // Given
      final runningGame = await _startFakeGame(
        pointsPerTurn: 10,
        historyBuilder: () =>
            BoundedUndoHistory<FakeState>(limit: 1, allowRedo: false),
      );
      final savedSessionRepo = FakeSavedSessionRepository();
      final persistUseCase = PersistSessionUseCase(
        savedSessionRepository: savedSessionRepo,
      );
      final submitMove = SubmitMoveUseCase<FakeCell, FakeMove, FakeState>(
        persistSessionUseCase: persistUseCase,
      );
      final undoMove = UndoMoveUseCase<FakeCell, FakeMove, FakeState>(
        persistSessionUseCase: persistUseCase,
      );

      await submitMove(
        SubmitMoveInput<FakeCell, FakeMove, FakeState>(
          runningGame: runningGame,
          move: const FakeMove.place(Coord(0, 0), 'A'),
        ),
      );
      final snapshotAfterMove1 = runningGame.rng.snapshot();
      await submitMove(
        SubmitMoveInput<FakeCell, FakeMove, FakeState>(
          runningGame: runningGame,
          move: const FakeMove.place(Coord(1, 0), 'B'),
        ),
      );
      expect(savedSessionRepo.saveCount, 2);

      // When
      final output = await undoMove(
        UndoMoveInput<FakeCell, FakeMove, FakeState>(runningGame: runningGame),
      );

      // Then
      expect(output.undone, isTrue);
      expect(output.sessionSaveFailed, isFalse);
      expect(output.session.moveCount, 1);
      expect(output.session.score, const Score(10));
      expect(savedSessionRepo.saveCount, 3);
      expect(savedSessionRepo.deleteCount, 0);

      final saved = await savedSessionRepo.load<FakeState>(runningGame.gameId);
      expect(saved, isNotNull);
      expect(saved!.snapshot.session.moveCount, 1);
      expect(saved.snapshot.session.score, const Score(10));
      expect(
        saved.snapshot.session.state.board.get(const Coord(0, 0)),
        const FakeCell('A'),
      );
      expect(saved.snapshot.session.state.board.get(const Coord(1, 0)), isNull);
      expect(saved.snapshot.rng, snapshotAfterMove1);
    });

    test(
      'should_discard_saved_session_when_undo_restores_zero_move_count',
      () async {
        // Given
        final runningGame = await _startFakeGame(
          pointsPerTurn: 10,
          historyBuilder: () =>
              BoundedUndoHistory<FakeState>(limit: 1, allowRedo: false),
        );
        final savedSessionRepo = FakeSavedSessionRepository();
        final persistUseCase = PersistSessionUseCase(
          savedSessionRepository: savedSessionRepo,
        );
        final submitMove = SubmitMoveUseCase<FakeCell, FakeMove, FakeState>(
          persistSessionUseCase: persistUseCase,
        );
        final undoMove = UndoMoveUseCase<FakeCell, FakeMove, FakeState>(
          persistSessionUseCase: persistUseCase,
        );

        await submitMove(
          SubmitMoveInput<FakeCell, FakeMove, FakeState>(
            runningGame: runningGame,
            move: const FakeMove.place(Coord(0, 0), 'A'),
          ),
        );
        expect(
          await savedSessionRepo.hasSavedSession(runningGame.gameId),
          isTrue,
        );

        // When
        final output = await undoMove(
          UndoMoveInput<FakeCell, FakeMove, FakeState>(
            runningGame: runningGame,
          ),
        );

        // Then
        expect(output.undone, isTrue);
        expect(output.sessionSaveFailed, isFalse);
        expect(output.session.moveCount, 0);
        expect(savedSessionRepo.deleteCount, 1);
        expect(
          await savedSessionRepo.hasSavedSession(runningGame.gameId),
          isFalse,
        );
      },
    );

    test('should_succeed_non_blockingly_with_session_save_failed_flag_when_checkpoint_resync_throws', () async {
      // Given
      final runningGame = await _startFakeGame(
        pointsPerTurn: 10,
        historyBuilder: () =>
            BoundedUndoHistory<FakeState>(limit: 2, allowRedo: false),
      );
      final savedSessionRepo = FakeSavedSessionRepository();
      final persistUseCase = PersistSessionUseCase(
        savedSessionRepository: savedSessionRepo,
      );
      final submitMove = SubmitMoveUseCase<FakeCell, FakeMove, FakeState>(
        persistSessionUseCase: persistUseCase,
      );
      final undoMove = UndoMoveUseCase<FakeCell, FakeMove, FakeState>(
        persistSessionUseCase: persistUseCase,
      );

      await submitMove(
        SubmitMoveInput<FakeCell, FakeMove, FakeState>(
          runningGame: runningGame,
          move: const FakeMove.place(Coord(0, 0), 'A'),
        ),
      );
      await submitMove(
        SubmitMoveInput<FakeCell, FakeMove, FakeState>(
          runningGame: runningGame,
          move: const FakeMove.place(Coord(1, 0), 'B'),
        ),
      );

      // When — First undo fails on checkpoint write (moveCount == 1)
      savedSessionRepo.writeError = StateError('disk write full');
      final writeFailOutput = await undoMove(
        UndoMoveInput<FakeCell, FakeMove, FakeState>(runningGame: runningGame),
      );

      // Then
      expect(writeFailOutput.undone, isTrue);
      expect(writeFailOutput.sessionSaveFailed, isTrue);
      expect(writeFailOutput.session.moveCount, 1);

      // When — Second undo fails on discard delete (moveCount == 0)
      savedSessionRepo.writeError = null;
      savedSessionRepo.deleteError = StateError('disk delete failed');
      final deleteFailOutput = await undoMove(
        UndoMoveInput<FakeCell, FakeMove, FakeState>(runningGame: runningGame),
      );

      // Then
      expect(deleteFailOutput.undone, isTrue);
      expect(deleteFailOutput.sessionSaveFailed, isTrue);
      expect(deleteFailOutput.session.moveCount, 0);
    });

    test('should_return_not_undone_without_touching_persistence_when_variant_has_no_undoable_capability', () async {
      // Given
      final runningGame = await _startFakeGame(
        pointsPerTurn: 10,
        historyBuilder: () => null,
      );
      final savedSessionRepo = FakeSavedSessionRepository();
      final persistUseCase = PersistSessionUseCase(
        savedSessionRepository: savedSessionRepo,
      );
      final submitMove = SubmitMoveUseCase<FakeCell, FakeMove, FakeState>(
        persistSessionUseCase: persistUseCase,
      );
      final undoMove = UndoMoveUseCase<FakeCell, FakeMove, FakeState>(
        persistSessionUseCase: persistUseCase,
      );

      await submitMove(
        SubmitMoveInput<FakeCell, FakeMove, FakeState>(
          runningGame: runningGame,
          move: const FakeMove.place(Coord(0, 0), 'A'),
        ),
      );
      final sessionBefore = runningGame.session;
      expect(runningGame.undoable, isNull);

      // When
      final output = await undoMove(
        UndoMoveInput<FakeCell, FakeMove, FakeState>(runningGame: runningGame),
      );

      // Then
      expect(output.undone, isFalse);
      expect(output.sessionSaveFailed, isFalse);
      expect(output.session, sessionBefore);
      expect(savedSessionRepo.saveCount, 1);
      expect(savedSessionRepo.deleteCount, 0);
    });

    test('should_return_not_undone_without_touching_persistence_when_history_is_empty_or_exhausted', () async {
      // Given
      final runningGame = await _startFakeGame(
        pointsPerTurn: 10,
        historyBuilder: () =>
            BoundedUndoHistory<FakeState>(limit: 1, allowRedo: false),
      );
      final savedSessionRepo = FakeSavedSessionRepository();
      final persistUseCase = PersistSessionUseCase(
        savedSessionRepository: savedSessionRepo,
      );
      final submitMove = SubmitMoveUseCase<FakeCell, FakeMove, FakeState>(
        persistSessionUseCase: persistUseCase,
      );
      final undoMove = UndoMoveUseCase<FakeCell, FakeMove, FakeState>(
        persistSessionUseCase: persistUseCase,
      );

      // When — Undo before any move
      final emptyOutput = await undoMove(
        UndoMoveInput<FakeCell, FakeMove, FakeState>(runningGame: runningGame),
      );

      // Then
      expect(emptyOutput.undone, isFalse);
      expect(emptyOutput.sessionSaveFailed, isFalse);
      expect(savedSessionRepo.saveCount, 0);
      expect(savedSessionRepo.deleteCount, 0);

      // Given — 1 move followed by 1 undo exhausts limit=1 history
      await submitMove(
        SubmitMoveInput<FakeCell, FakeMove, FakeState>(
          runningGame: runningGame,
          move: const FakeMove.place(Coord(0, 0), 'A'),
        ),
      );
      final firstUndo = await undoMove(
        UndoMoveInput<FakeCell, FakeMove, FakeState>(runningGame: runningGame),
      );
      expect(firstUndo.undone, isTrue);

      // When — Second consecutive undo with exhausted history
      final secondUndo = await undoMove(
        UndoMoveInput<FakeCell, FakeMove, FakeState>(runningGame: runningGame),
      );

      // Then
      expect(secondUndo.undone, isFalse);
      expect(secondUndo.sessionSaveFailed, isFalse);
      expect(savedSessionRepo.deleteCount, 1);
    });
  });
}
