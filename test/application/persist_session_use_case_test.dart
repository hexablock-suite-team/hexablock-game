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
  String gameId = 'fake_variant',
  int seed = 42,
}) async {
  final factory = StubVariantFactory<FakeCell, FakeMove, FakeState>(
    gameId: gameId,
    mode: GameMode.endless,
    rulesBuilder: (rng) => StubRules(rng: rng),
    scoring: const FixedScoringPolicy(15),
    initialStateBuilder: (_) =>
        FakeState(board: BoardBuilder.hex<FakeCell>(radius: 1).build()),
  );
  final startUseCase = StartGameUseCase<FakeCell, FakeMove, FakeState>(
    progressRepository: FakeProgressRepository(),
    seedGenerator: FakeSeedGenerator(<int>[seed]),
  );
  final started = await startUseCase(StartGameInput(factory: factory));
  return started.runningGame;
}

void main() {
  group('PersistSessionUseCase', () {
    test(
      'should_skip_saving_when_session_is_playing_with_zero_moves',
      () async {
        // Given
        final runningGame = await _startFakeGame();
        final repo = FakeSavedSessionRepository();
        final IUseCase<PersistSessionInput, void> useCase =
            PersistSessionUseCase(savedSessionRepository: repo);

        // When
        await useCase(PersistSessionInput.checkpoint(runningGame));

        // Then
        expect(repo.saveCount, 0);
        expect(repo.deleteCount, 0);
        expect(await repo.hasSavedSession('fake_variant'), isFalse);
      },
    );

    test(
      'should_save_session_with_seed_and_random_snapshot_when_playing_with_positive_move_count',
      () async {
        // Given
        final runningGame = await _startFakeGame(seed: 777);
        runningGame.engine.submit(const FakeMove.spawnRandom());
        final expectedRngSnapshot = runningGame.rng.snapshot();
        final repo = FakeSavedSessionRepository();
        final useCase = PersistSessionUseCase(savedSessionRepository: repo);

        // When
        await useCase(PersistSessionInput.checkpoint(runningGame));

        // Then
        expect(repo.saveCount, 1);
        expect(repo.deleteCount, 0);
        expect(await repo.hasSavedSession('fake_variant'), isTrue);
        final saved = await repo.load<FakeState>('fake_variant');
        expect(saved, isNotNull);
        expect(saved!.gameId, 'fake_variant');
        expect(saved.seed, 777);
        expect(saved.snapshot.session, runningGame.session);
        expect(saved.snapshot.session.moveCount, 1);
        expect(saved.snapshot.rng, expectedRngSnapshot);
      },
    );

    test(
      'should_delete_saved_session_when_checkpointed_after_victory_or_defeat',
      () async {
        // Given — Losing terminal game with an existing checkpoint
        final losingGame = await _startFakeGame(gameId: 'loss_game');
        final repo = FakeSavedSessionRepository();
        final useCase = PersistSessionUseCase(savedSessionRepository: repo);
        losingGame.engine.submit(const FakeMove.place(Coord(0, 0), 'A'));
        await useCase(PersistSessionInput.checkpoint(losingGame));
        expect(await repo.hasSavedSession('loss_game'), isTrue);

        // When — Game reaches lost status
        losingGame.engine.submit(const FakeMove.lose());
        await useCase(PersistSessionInput.checkpoint(losingGame));

        // Then
        expect(await repo.hasSavedSession('loss_game'), isFalse);
        expect(repo.deleteCount, 1);

        // Given — Winning terminal game with an existing checkpoint
        final winningGame = await _startFakeGame(gameId: 'win_game');
        winningGame.engine.submit(const FakeMove.place(Coord(0, 0), 'B'));
        await useCase(PersistSessionInput.checkpoint(winningGame));
        expect(await repo.hasSavedSession('win_game'), isTrue);

        // When — Game reaches won status
        winningGame.engine.submit(const FakeMove.win());
        await useCase(PersistSessionInput.checkpoint(winningGame));

        // Then
        expect(await repo.hasSavedSession('win_game'), isFalse);
        expect(repo.deleteCount, 2);
      },
    );

    test(
      'should_delete_saved_session_when_explicit_discard_invoked',
      () async {
        // Given
        final runningGame = await _startFakeGame(gameId: 'discard_game');
        final repo = FakeSavedSessionRepository();
        final useCase = PersistSessionUseCase(savedSessionRepository: repo);
        runningGame.engine.submit(const FakeMove.place(Coord(0, 0), 'A'));
        await useCase(PersistSessionInput.checkpoint(runningGame));
        expect(await repo.hasSavedSession('discard_game'), isTrue);

        // When
        await useCase(const PersistSessionInput.discard('discard_game'));

        // Then
        expect(await repo.hasSavedSession('discard_game'), isFalse);
        expect(repo.deleteCount, 1);
      },
    );
  });
}
