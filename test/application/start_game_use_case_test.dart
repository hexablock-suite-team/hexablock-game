import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_lines/hexa_lines.dart';
import 'package:test/test.dart';

import '../_support/builders/board_builder.dart';
import '../_support/fakes/fake_audio_service.dart';
import '../_support/fakes/fake_cell.dart';
import '../_support/fakes/fake_clock.dart';
import '../_support/fakes/fake_move.dart';
import '../_support/fakes/fake_progress_repository.dart';
import '../_support/fakes/fake_saved_session_repository.dart';
import '../_support/fakes/fake_seed_generator.dart';
import '../_support/fakes/fake_state.dart';
import '../_support/fakes/stub_rules.dart';
import '../_support/scenarios/engine_scenario.dart';

StubVariantFactory<FakeCell, FakeMove, FakeState> _makeFakeVariantFactory({
  String gameId = 'fake_endless',
  bool isTimed = false,
  IUndoHistory<FakeState>? Function()? historyBuilder,
}) {
  return StubVariantFactory<FakeCell, FakeMove, FakeState>(
    gameId: gameId,
    mode: GameMode.endless,
    isTimed: isTimed,
    rulesBuilder: (rng) => StubRules(rng: rng),
    scoring: const FixedScoringPolicy(10),
    initialStateWithContextBuilder: (cfg, rng, _) {
      final firstRoll = rng?.nextInt(10000);
      return FakeState(
        board: BoardBuilder.hex<FakeCell>(radius: 1).build(),
        lastSpawnedRoll: firstRoll,
      );
    },
    historyBuilder: historyBuilder,
  );
}

void main() {
  group('StartGameUseCase', () {
    test(
      'should_assemble_generic_variant_with_injected_seed_when_config_omitted',
      () async {
        // Given
        final factory = _makeFakeVariantFactory(gameId: 'stub_variant');
        final progressRepo = FakeProgressRepository(
          initial: <String, Progress>{
            'stub_variant': Progress.highScore('stub_variant', 640),
          },
        );
        final seedGenerator = FakeSeedGenerator(const [1337]);
        final IUseCase<
          StartGameInput<FakeCell, FakeMove, FakeState>,
          StartGameOutput<FakeCell, FakeMove, FakeState>
        >
        useCase = StartGameUseCase<FakeCell, FakeMove, FakeState>(
          progressRepository: progressRepo,
          seedGenerator: seedGenerator,
        );

        // When
        final output = await useCase(StartGameInput(factory: factory));

        // Then
        expect(seedGenerator.callCount, 1);
        expect(output.runningGame.gameId, 'stub_variant');
        expect(output.runningGame.seed, 1337);
        expect(output.runningGame.rng.seed, 1337);
        expect(output.runningGame.session.score, Score.zero);
        expect(output.runningGame.session.moveCount, 0);
        expect(output.runningGame.session.status, GameStatus.playing);
        expect(output.progress.bestScore, 640);
        expect(output.progressLoadFailed, isFalse);
        expect(progressRepo.saveCount, 0);
      },
    );

    test(
      'should_produce_identical_initial_state_when_started_with_same_seed',
      () async {
        // Given
        final factory = _makeFakeVariantFactory();
        final progressRepo = FakeProgressRepository();
        final firstUseCase = StartGameUseCase<FakeCell, FakeMove, FakeState>(
          progressRepository: progressRepo,
          seedGenerator: FakeSeedGenerator(const [999]),
        );
        final secondUseCase = StartGameUseCase<FakeCell, FakeMove, FakeState>(
          progressRepository: progressRepo,
          seedGenerator: FakeSeedGenerator(const [999]),
        );

        // When
        final first = await firstUseCase(StartGameInput(factory: factory));
        final second = await secondUseCase(StartGameInput(factory: factory));

        // Then
        expect(first.runningGame.seed, 999);
        expect(second.runningGame.seed, 999);
        expect(
          first.runningGame.session.state.lastSpawnedRoll,
          second.runningGame.session.state.lastSpawnedRoll,
        );
        expect(first.runningGame.rng.nextInt(10000), second.runningGame.rng.nextInt(10000));
      },
    );

    test(
      'should_use_explicit_endless_config_seed_without_calling_seed_generator_when_config_provided',
      () async {
        // Given
        final factory = _makeFakeVariantFactory();
        final progressRepo = FakeProgressRepository();
        final seedGenerator = FakeSeedGenerator(const [1]);
        final useCase = StartGameUseCase<FakeCell, FakeMove, FakeState>(
          progressRepository: progressRepo,
          seedGenerator: seedGenerator,
        );

        // When
        final output = await useCase(
          StartGameInput(
            factory: factory,
            config: const EndlessConfig(seed: 2026),
          ),
        );

        // Then
        expect(seedGenerator.callCount, 0);
        expect(output.runningGame.seed, 2026);
        expect(output.runningGame.rng.seed, 2026);
      },
    );

    test(
      'should_return_empty_progress_and_warning_flag_when_progress_read_fails',
      () async {
        // Given
        final factory = _makeFakeVariantFactory(gameId: 'fault_variant');
        final progressRepo = FakeProgressRepository(
          readError: StateError('disk failure'),
        );
        final useCase = StartGameUseCase<FakeCell, FakeMove, FakeState>(
          progressRepository: progressRepo,
          seedGenerator: FakeSeedGenerator(const [77]),
        );

        // When
        final output = await useCase(StartGameInput(factory: factory));

        // Then
        expect(output.progressLoadFailed, isTrue);
        expect(output.progress, Progress.empty('fault_variant'));
        expect(output.runningGame.session.status, GameStatus.playing);
        expect(progressRepo.saveCount, 0);
      },
    );

    test(
      'should_wire_optional_undo_and_timed_capabilities_when_variant_supports_them',
      () async {
        // Given
        final clock = FakeClock(const Duration(seconds: 5));
        final factory = _makeFakeVariantFactory(
          gameId: 'capable_variant',
          isTimed: true,
          historyBuilder: () => BoundedUndoHistory<FakeState>(limit: 3),
        );
        final useCase = StartGameUseCase<FakeCell, FakeMove, FakeState>(
          progressRepository: FakeProgressRepository(),
          seedGenerator: FakeSeedGenerator(const [12]),
        );

        // When
        final output = await useCase(
          StartGameInput(factory: factory, clock: clock),
        );

        // Then
        expect(output.runningGame.undoable, isNotNull);
        expect(output.runningGame.undoable!.canUndo, isFalse);
        expect(output.runningGame.timed, isNotNull);
        expect(output.runningGame.timed!.elapsed(), Duration.zero);
      },
    );

    test(
      'should_restore_saved_hexa_lines_session_and_refill_identical_tray_when_resume_true',
      () async {
        // Given — Two identical Hexa Lines games started with seed 202611
        final factory = HexaLinesFactory();
        final savedSessionRepo = FakeSavedSessionRepository();
        final persistUseCase = PersistSessionUseCase(
          savedSessionRepository: savedSessionRepo,
        );
        final startUseCase =
            StartGameUseCase<HexColor, PlacePiece, LinesState>(
              progressRepository: FakeProgressRepository(),
              seedGenerator: FakeSeedGenerator(const [202611, 202611, 999999]),
              savedSessionRepository: savedSessionRepo,
              persistSessionUseCase: persistUseCase,
            );
        final submitUseCase =
            SubmitMoveUseCase<HexColor, PlacePiece, LinesState>(
              persistSessionUseCase: persistUseCase,
            );

        // Reference uninterrupted session
        final uninterrupted = (await startUseCase(
          StartGameInput(
            factory: factory,
            config: const EndlessConfig(seed: 202611),
          ),
        )).runningGame;

        // Session to interrupt after 2 moves (leaving 1 tray piece before refill)
        final original = (await startUseCase(
          StartGameInput(
            factory: factory,
            config: const EndlessConfig(seed: 202611),
          ),
        )).runningGame;

        Coord findValidOrigin(LinesState state, int slot) {
          final piece = state.tray[slot]!;
          for (final coord in state.board.shape.cells()) {
            if (state.board.canPlace(piece, coord)) {
              return coord;
            }
          }
          throw StateError('Expected valid origin for slot $slot');
        }

        // Play moves 0 and 1 on both sessions (and trigger a first refill + 1 more move
        // so RNG has definitely advanced past the initial deal!).
        for (var turn = 0; turn < 4; turn++) {
          final slot = turn % 3;
          final origin = findValidOrigin(original.session.state, slot);
          final move = PlacePiece(slotIndex: slot, origin: origin);
          final uninterruptedOut = uninterrupted.engine.submit(move);
          final originalOut = await submitUseCase(
            SubmitMoveInput(runningGame: original, move: move),
          );
          expect(uninterruptedOut.accepted, isTrue);
          expect(originalOut.turnResult.accepted, isTrue);
        }

        expect(original.session.moveCount, 4);
        expect(await savedSessionRepo.hasSavedSession('hexa_lines'), isTrue);

        // When — Resume saved session via StartGameUseCase(resume: true)
        final resumedOut = await startUseCase(
          StartGameInput(factory: factory, resume: true),
        );
        final resumed = resumedOut.runningGame;

        // Then — Restored state matches exact board, tray, streak, score, moveCount
        expect(resumed.seed, 202611);
        expect(resumed.session.moveCount, original.session.moveCount);
        expect(resumed.session.score, original.session.score);
        expect(resumed.session.status, GameStatus.playing);
        expect(
          resumed.session.state.board.cells,
          original.session.state.board.cells,
        );
        expect(resumed.session.state.tray, original.session.state.tray);
        expect(resumed.session.state.streak, original.session.state.streak);

        // When — Finish the remaining 2 tray pieces to trigger a full Tray refill
        for (final slot in const <int>[1, 2]) {
          final origin = findValidOrigin(resumed.session.state, slot);
          final move = PlacePiece(slotIndex: slot, origin: origin);
          final refTurn = uninterrupted.engine.submit(move);
          final resumedTurn = (await submitUseCase(
            SubmitMoveInput(runningGame: resumed, move: move),
          )).turnResult;
          expect(refTurn.accepted, isTrue);
          expect(resumedTurn.accepted, isTrue);
        }

        // Then — Subsequent refilled Tray pieces match uninterrupted session bit-for-bit!
        expect(
          resumed.session.state.tray,
          uninterrupted.session.state.tray,
        );
        expect(resumed.session.score, uninterrupted.session.score);
        expect(resumed.session.moveCount, uninterrupted.session.moveCount);
      },
    );

    test(
      'should_start_fresh_game_when_resume_true_and_no_saved_session_exists',
      () async {
        // Given
        final factory = _makeFakeVariantFactory(gameId: 'empty_resume');
        final savedSessionRepo = FakeSavedSessionRepository();
        final useCase = StartGameUseCase<FakeCell, FakeMove, FakeState>(
          progressRepository: FakeProgressRepository(),
          seedGenerator: FakeSeedGenerator(const [808]),
          savedSessionRepository: savedSessionRepo,
          persistSessionUseCase: PersistSessionUseCase(
            savedSessionRepository: savedSessionRepo,
          ),
        );

        // When
        final output = await useCase(
          StartGameInput(factory: factory, resume: true),
        );

        // Then
        expect(output.runningGame.seed, 808);
        expect(output.runningGame.session.moveCount, 0);
        expect(output.runningGame.session.status, GameStatus.playing);
      },
    );

    test(
      'should_discard_saved_session_and_start_fresh_when_resume_false',
      () async {
        // Given
        final factory = _makeFakeVariantFactory(gameId: 'discard_on_start');
        final savedSessionRepo = FakeSavedSessionRepository();
        final persistUseCase = PersistSessionUseCase(
          savedSessionRepository: savedSessionRepo,
        );
        final useCase = StartGameUseCase<FakeCell, FakeMove, FakeState>(
          progressRepository: FakeProgressRepository(),
          seedGenerator: FakeSeedGenerator(const [100, 200]),
          savedSessionRepository: savedSessionRepo,
          persistSessionUseCase: persistUseCase,
        );
        final first = (await useCase(StartGameInput(factory: factory)))
            .runningGame;
        first.engine.submit(const FakeMove.place(Coord(0, 0), 'A'));
        await persistUseCase(PersistSessionInput.checkpoint(first));
        expect(
          await savedSessionRepo.hasSavedSession('discard_on_start'),
          isTrue,
        );

        // When — Start a fresh game (resume: false)
        final second = await useCase(
          StartGameInput(factory: factory, resume: false),
        );

        // Then — Previous saved session deleted and fresh seed used
        expect(
          await savedSessionRepo.hasSavedSession('discard_on_start'),
          isFalse,
        );
        expect(second.runningGame.seed, 200);
        expect(second.runningGame.session.moveCount, 0);
        expect(second.runningGame.session.score, Score.zero);
        expect(second.runningGame.session.state.board.occupiedCount, 0);
      },
    );

    test(
      'should_start_fresh_game_non_blockingly_when_discarding_saved_session_fails',
      () async {
        // Given
        final factory = _makeFakeVariantFactory(gameId: 'faulty_discard');
        final savedSessionRepo = FakeSavedSessionRepository(
          deleteError: StateError('cannot delete'),
        );
        final useCase = StartGameUseCase<FakeCell, FakeMove, FakeState>(
          progressRepository: FakeProgressRepository(),
          seedGenerator: FakeSeedGenerator(const [333]),
          savedSessionRepository: savedSessionRepo,
          persistSessionUseCase: PersistSessionUseCase(
            savedSessionRepository: savedSessionRepo,
          ),
        );

        // When
        final output = await useCase(
          StartGameInput(factory: factory, resume: false),
        );

        // Then
        expect(output.runningGame.seed, 333);
        expect(output.runningGame.session.status, GameStatus.playing);
      },
    );

    test(
      'should_subscribe_audio_observer_on_start_and_unsubscribe_and_dispose_on_running_game_dispose',
      () async {
        // Given
        final factory = _makeFakeVariantFactory(
          gameId: 'observed_variant',
          historyBuilder: () => BoundedUndoHistory<FakeState>(limit: 1),
        );
        final audioService = FakeAudioService();
        final createdObservers = <AudioGameObserver>[];
        final useCase = StartGameUseCase<FakeCell, FakeMove, FakeState>(
          progressRepository: FakeProgressRepository(),
          seedGenerator: FakeSeedGenerator(const [404]),
          observerFactory: (gameId) {
            final observer = AudioGameObserver(
              gameId: gameId,
              audioService: audioService,
            );
            createdObservers.add(observer);
            return observer;
          },
        );

        // When — Start game and submit a move + undo
        final output = await useCase(StartGameInput(factory: factory));
        output.runningGame.engine.submit(
          const FakeMove.place(Coord(0, 0), 'A'),
        );
        expect(output.runningGame.undoable!.undo(), isTrue);
        await Future<void>.delayed(Duration.zero);

        // Then — Observer subscribed and emitted undo cue
        expect(createdObservers, hasLength(1));
        expect(createdObservers.single.isDisposed, isFalse);
        expect(audioService.playedCues, const <SoundCue>[SoundCue.undo]);

        // When — Dispose RunningGame (idempotently) and emit another event
        output.runningGame.dispose();
        output.runningGame.dispose();
        output.runningGame.engine.submit(const FakeMove.win());
        await Future<void>.delayed(Duration.zero);

        // Then — Observer disposed and unsubscribed; no further cues played
        expect(createdObservers.single.isDisposed, isTrue);
        expect(audioService.playedCues, const <SoundCue>[SoundCue.undo]);
      },
    );

    test(
      'should_subscribe_and_clean_up_observer_when_resuming_saved_session',
      () async {
        // Given
        final factory = _makeFakeVariantFactory(
          gameId: 'resumed_observed',
          historyBuilder: () => BoundedUndoHistory<FakeState>(limit: 1),
        );
        final savedSessionRepo = FakeSavedSessionRepository();
        final persistUseCase = PersistSessionUseCase(
          savedSessionRepository: savedSessionRepo,
        );
        final audioService = FakeAudioService();
        final createdObservers = <AudioGameObserver>[];
        final useCase = StartGameUseCase<FakeCell, FakeMove, FakeState>(
          progressRepository: FakeProgressRepository(),
          seedGenerator: FakeSeedGenerator(const [505]),
          savedSessionRepository: savedSessionRepo,
          persistSessionUseCase: persistUseCase,
          observerFactory: (gameId) {
            final observer = AudioGameObserver(
              gameId: gameId,
              audioService: audioService,
            );
            createdObservers.add(observer);
            return observer;
          },
        );

        final first = (await useCase(StartGameInput(factory: factory))).runningGame;
        first.engine.submit(const FakeMove.place(Coord(0, 0), 'A'));
        await persistUseCase(PersistSessionInput.checkpoint(first));
        first.dispose();
        audioService.clear();

        // When — Resume session and reach GameOver
        final resumed = (await useCase(
          StartGameInput(factory: factory, resume: true),
        )).runningGame;
        resumed.engine.submit(const FakeMove.lose());
        await Future<void>.delayed(Duration.zero);

        // Then — Resumed engine subscribed a fresh observer and plays gameOver
        expect(createdObservers, hasLength(2));
        expect(createdObservers[0].isDisposed, isTrue);
        expect(createdObservers[1].isDisposed, isFalse);
        expect(audioService.playedCues, const <SoundCue>[SoundCue.gameOver]);

        // When — Dispose resumed session
        resumed.dispose();

        // Then
        expect(createdObservers[1].isDisposed, isTrue);
      },
    );
  });
}
