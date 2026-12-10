import 'package:hexa/domain/domain.dart';
import 'package:test/test.dart';

import '../_support/fakes/fake_move.dart';
import '../_support/fakes/fake_state.dart';
import '../_support/harnesses/application_game_harness.dart';

void main() {
  group('RedoMoveUseCase', () {
    test(
      'should_restore_post_move_session_and_checkpoint_it_when_redo_follows_undo',
      () async {
        // Given — One move, then undo (which discards the checkpoint)
        final harness = ApplicationGameHarness.fake(
          gameId: 'fake_redo_variant',
          undoLimit: 1,
          enableSavedSession: true,
        );
        final game = await harness.startIsolatedGame();
        final savedSessionRepo = harness.savedSessionRepo!;

        await harness.submitMoveTo(game, const FakeMove.spawnRandom());
        final afterMove = game.session;
        await harness.undoOn(game);
        expect(await savedSessionRepo.hasSavedSession(game.gameId), isFalse);

        // When
        final output = await harness.redoOn(game);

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
      },
    );

    test(
      'should_succeed_with_session_save_failed_flag_when_checkpoint_write_throws',
      () async {
        // Given
        final harness = ApplicationGameHarness.fake(
          gameId: 'fake_redo_variant',
          undoLimit: 1,
          enableSavedSession: true,
        );
        final game = await harness.startIsolatedGame();
        await harness.submitMoveTo(game, const FakeMove.place(Coord(0, 0), 'A'));
        await harness.undoOn(game);
        harness.savedSessionRepo!.writeError = StateError('disk write full');

        // When
        final output = await harness.redoOn(game);

        // Then
        expect(output.redone, isTrue);
        expect(output.sessionSaveFailed, isTrue);
        expect(output.session.moveCount, 1);
      },
    );

    test(
      'should_return_not_redone_without_touching_persistence_when_history_disallows_redo_or_game_is_not_undoable',
      () async {
        // Given — A history without redo, and an undoable-less game
        final noRedoHarness = ApplicationGameHarness.fake(
          gameId: 'fake_redo_variant',
          undoLimit: 1,
          allowRedo: false,
          enableSavedSession: true,
        );
        final noRedoGame = await noRedoHarness.startIsolatedGame();
        final notUndoableHarness = ApplicationGameHarness.fake(
          gameId: 'fake_redo_variant',
          savedSessionRepo: noRedoHarness.savedSessionRepo,
        );
        final notUndoableGame = await notUndoableHarness.startIsolatedGame();

        // Play & undo directly via stateless use cases so savedSessionRepo stays at 0
        noRedoGame.engine.submit(const FakeMove.place(Coord(0, 0), 'A'));
        noRedoGame.undoable!.undo();

        // When
        final noRedoOutput = await noRedoHarness.redoOn(noRedoGame);
        final notUndoableOutput = await notUndoableHarness.redoOn(
          notUndoableGame,
        );

        // Then
        expect(noRedoOutput.redone, isFalse);
        expect(noRedoOutput.session.moveCount, 0);
        expect(notUndoableOutput.redone, isFalse);
        expect(noRedoHarness.savedSessionRepo!.saveCount, 0);
        expect(noRedoHarness.savedSessionRepo!.deleteCount, 0);
      },
    );
  });
}
