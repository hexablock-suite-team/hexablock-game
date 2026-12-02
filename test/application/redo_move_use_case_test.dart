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

typedef _FakeGame = RunningGame<FakeCell, FakeMove, FakeState>;

Future<_FakeGame> _startFakeGame({
  IUndoHistory<FakeState>? Function()? historyBuilder,
}) async {
  final factory = StubVariantFactory<FakeCell, FakeMove, FakeState>(
    gameId: 'fake_redo_variant',
    mode: GameMode.endless,
    rulesBuilder: (rng) => StubRules(rng: rng),
    scoring: const FixedScoringPolicy(10),
    initialStateBuilder: (_) =>
        FakeState(board: BoardBuilder.hex<FakeCell>(radius: 1).build()),
    historyBuilder: historyBuilder,
  );
  final started = await StartGameUseCase<FakeCell, FakeMove, FakeState>(
    progressRepository: FakeProgressRepository(),
    seedGenerator: FakeSeedGenerator(const [42]),
  )(StartGameInput(factory: factory));
  return started.runningGame;
}

Future<void> _play(
  SubmitMoveUseCase<FakeCell, FakeMove, FakeState> submitMove,
  _FakeGame game,
  FakeMove move,
) => submitMove(
  SubmitMoveInput<FakeCell, FakeMove, FakeState>(runningGame: game, move: move),
);

void main() {
  group('RedoMoveUseCase', () {
    test('should_restore_post_move_session_and_checkpoint_it_when_redo_follows_undo', () async {
      // Given — One move, then undo (which discards the checkpoint)
      final game = await _startFakeGame(
        historyBuilder: () => BoundedUndoHistory<FakeState>(limit: 1),
      );
      final savedSessionRepo = FakeSavedSessionRepository();
      final persist = PersistSessionUseCase(
        savedSessionRepository: savedSessionRepo,
      );
      final submitMove = SubmitMoveUseCase<FakeCell, FakeMove, FakeState>(
        persistSessionUseCase: persist,
      );
      await _play(submitMove, game, const FakeMove.spawnRandom());
      final afterMove = game.session;
      await UndoMoveUseCase<FakeCell, FakeMove, FakeState>(
        persistSessionUseCase: persist,
      )(UndoMoveInput(runningGame: game));
      expect(await savedSessionRepo.hasSavedSession(game.gameId), isFalse);

      // When
      final output = await RedoMoveUseCase<FakeCell, FakeMove, FakeState>(
        persistSessionUseCase: persist,
      )(RedoMoveInput(runningGame: game));

      // Then — Same move count (Par unchanged), score and spawned roll
      expect(output.redone, isTrue);
      expect(output.sessionSaveFailed, isFalse);
      expect(output.session.moveCount, 1);
      expect(output.session.score, const Score(10));
      expect(
        output.session.state.lastSpawnedRoll,
        afterMove.state.lastSpawnedRoll,
      );
      final saved = await savedSessionRepo.load<FakeState>(game.gameId);
      expect(saved!.snapshot.session.moveCount, 1);
      expect(saved.snapshot.session.score, const Score(10));
    });

    test('should_succeed_with_session_save_failed_flag_when_checkpoint_write_throws', () async {
      // Given
      final game = await _startFakeGame(
        historyBuilder: () => BoundedUndoHistory<FakeState>(limit: 1),
      );
      final savedSessionRepo = FakeSavedSessionRepository();
      final persist = PersistSessionUseCase(
        savedSessionRepository: savedSessionRepo,
      );
      await _play(
        SubmitMoveUseCase<FakeCell, FakeMove, FakeState>(
          persistSessionUseCase: persist,
        ),
        game,
        const FakeMove.place(Coord(0, 0), 'A'),
      );
      await UndoMoveUseCase<FakeCell, FakeMove, FakeState>(
        persistSessionUseCase: persist,
      )(UndoMoveInput(runningGame: game));
      savedSessionRepo.writeError = StateError('disk write full');

      // When
      final output = await RedoMoveUseCase<FakeCell, FakeMove, FakeState>(
        persistSessionUseCase: persist,
      )(RedoMoveInput(runningGame: game));

      // Then
      expect(output.redone, isTrue);
      expect(output.sessionSaveFailed, isTrue);
      expect(output.session.moveCount, 1);
    });

    test('should_return_not_redone_without_touching_persistence_when_history_disallows_redo_or_game_is_not_undoable', () async {
      // Given — A history without redo, and an undoable-less game
      final noRedoGame = await _startFakeGame(
        historyBuilder: () =>
            BoundedUndoHistory<FakeState>(limit: 1, allowRedo: false),
      );
      final notUndoableGame = await _startFakeGame(historyBuilder: () => null);
      final savedSessionRepo = FakeSavedSessionRepository();
      final persist = PersistSessionUseCase(
        savedSessionRepository: savedSessionRepo,
      );
      final redo = RedoMoveUseCase<FakeCell, FakeMove, FakeState>(
        persistSessionUseCase: persist,
      );
      await _play(
        const SubmitMoveUseCase<FakeCell, FakeMove, FakeState>(),
        noRedoGame,
        const FakeMove.place(Coord(0, 0), 'A'),
      );
      await const UndoMoveUseCase<FakeCell, FakeMove, FakeState>()(
        UndoMoveInput(runningGame: noRedoGame),
      );

      // When
      final noRedoOutput = await redo(RedoMoveInput(runningGame: noRedoGame));
      final notUndoableOutput = await redo(
        RedoMoveInput(runningGame: notUndoableGame),
      );

      // Then
      expect(noRedoOutput.redone, isFalse);
      expect(noRedoOutput.session.moveCount, 0);
      expect(notUndoableOutput.redone, isFalse);
      expect(savedSessionRepo.saveCount, 0);
      expect(savedSessionRepo.deleteCount, 0);
    });
  });
}
