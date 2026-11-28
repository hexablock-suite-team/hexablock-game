import 'package:hexa/domain/domain.dart';

import '../ports/progress_repository.dart';
import '../ports/seed_generator.dart';
import 'running_game.dart';
import 'use_case.dart';

/// Input parameters for [StartGameUseCase].
final class StartGameInput<
  TCell,
  TMove extends IMove,
  TState extends IGameState<TCell>
> {
  final IGameVariantFactory<TCell, TMove, TState> factory;
  final IGameConfig? config;
  final int? seedOverride;
  final IClock? clock;

  const StartGameInput({
    required this.factory,
    this.config,
    this.seedOverride,
    this.clock,
  });
}

/// Result returned by [StartGameUseCase] with the assembled [RunningGame] and
/// read-only [Progress] snapshot for the variant.
final class StartGameOutput<
  TCell,
  TMove extends IMove,
  TState extends IGameState<TCell>
> {
  final RunningGame<TCell, TMove, TState> runningGame;
  final Progress progress;
  final bool progressLoadFailed;

  const StartGameOutput({
    required this.runningGame,
    required this.progress,
    this.progressLoadFailed = false,
  });
}

/// Generic use case starting a clean, deterministically seeded [GameSession]
/// for any [IGameVariantFactory] (`UC-003`, `ADR-0008`).
///
/// Reads existing [Progress] without mutating storage (`BR-001-2`). Progress
/// read failures are non-blocking and surfaced via
/// [StartGameOutput.progressLoadFailed].
final class StartGameUseCase<
  TCell,
  TMove extends IMove,
  TState extends IGameState<TCell>
>
    implements
        IUseCase<
          StartGameInput<TCell, TMove, TState>,
          StartGameOutput<TCell, TMove, TState>
        > {
  final IProgressRepository _progressRepository;
  final ISeedGenerator _seedGenerator;
  final GameEngineAssembler _assembler;

  const StartGameUseCase({
    required this._progressRepository,
    required this._seedGenerator,
    this._assembler = const GameEngineAssembler(),
  });

  @override
  Future<StartGameOutput<TCell, TMove, TState>> call(
    StartGameInput<TCell, TMove, TState> input,
  ) async {
    final IGameConfig effectiveConfig;
    final int seed;

    if (input.config != null) {
      effectiveConfig = input.config!;
      seed =
          input.seedOverride ??
          (effectiveConfig is EndlessConfig ? effectiveConfig.seed : 0);
    } else {
      seed = input.seedOverride ?? _seedGenerator.nextSeed();
      effectiveConfig = EndlessConfig(seed: seed);
    }

    final rng = SeededRandom(seed);
    final assembled = _assembler.assemble(
      input.factory,
      effectiveConfig,
      rng: rng,
      clock: input.clock,
    );

    var progressLoadFailed = false;
    Progress? stored;
    try {
      stored = await _progressRepository.get(input.factory.gameId);
    } catch (_) {
      progressLoadFailed = true;
    }

    final progress = stored ?? Progress.empty(input.factory.gameId);
    final runningGame = RunningGame<TCell, TMove, TState>(
      gameId: input.factory.gameId,
      seed: seed,
      assembled: assembled,
      rng: rng,
      progressModel: input.factory.createProgressModel(),
      levelId: effectiveConfig is LevelConfig ? effectiveConfig.levelId : null,
    );

    return StartGameOutput<TCell, TMove, TState>(
      runningGame: runningGame,
      progress: progress,
      progressLoadFailed: progressLoadFailed,
    );
  }
}
