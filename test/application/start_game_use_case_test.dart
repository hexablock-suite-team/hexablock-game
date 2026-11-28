import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:test/test.dart';

import '../_support/builders/board_builder.dart';
import '../_support/fakes/fake_cell.dart';
import '../_support/fakes/fake_clock.dart';
import '../_support/fakes/fake_move.dart';
import '../_support/fakes/fake_progress_repository.dart';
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
  });
}
