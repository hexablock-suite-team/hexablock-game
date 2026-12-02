import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/infrastructure/di/providers.dart';
import 'package:hexa/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Listener callback invoked whenever a running session's [GameViewState]
/// changes.
typedef GameSessionStateListener = void Function(GameViewState<Object?> state);

/// Variant-agnostic session controller contract consumed by the shared
/// [GameScreen] shell (`ADR-0008`).
abstract interface class IGameSessionController {
  GameViewState<Object?> get state;

  void addListener(GameSessionStateListener listener);

  void removeListener(GameSessionStateListener listener);

  /// Starts a fresh [GameSession] or resumes a [SavedSession] when [resume] is
  /// `true` (`UC-003`, `UC-003 A1`).
  Future<void> start({bool resume = false});

  /// Restarts a fresh clean [GameSession] with refreshed [Progress] (`UC-004`).
  Future<void> playAgain();

  /// Reverts the most recent accepted move when supported by the active
  /// variant (`UC-005`).
  Future<void> undo();

  /// Pauses the active [GameSession], freezing any active timers (`UC-018`).
  void pause();

  /// Resumes a paused [GameSession], restarting any active timers (`UC-018`).
  void resume();

  /// Releases the transient resolution lock (`isResolving`) after a variant UI
  /// completes its post-turn feedback window (`UC-004 A2`).
  void completeResolution();

  void dispose();
}

/// Infrastructure UI adapter binding a concrete variant's typed
/// [GameViewModel], localized copy, optional HUD accessory, and board/control
/// widgets to the shared [HomeScreen] and [GameScreen] shells (`ADR-0008`).
abstract class IVariantUiAdapter {
  const IVariantUiAdapter();

  /// Canonical `gameId` matching the registered domain [IGameVariant].
  String get gameId;

  /// Localized display title for this variant (`BR-G2`).
  String localizedTitle(AppLocalizations l10n);

  /// Localized short description for this variant (`BR-G2`).
  String localizedDescription(AppLocalizations l10n);

  /// Creates a fresh variant-typed [IGameSessionController] wired from root
  /// Riverpod providers.
  IGameSessionController createController(WidgetRef ref);

  /// Builds a variant-typed [StartGameUseCase] wired with shared persistence
  /// ports and an [AudioGameObserver] (`ADR-0008`, `ADR-0010`).
  @protected
  StartGameUseCase<TCell, TMove, TState> createStartGameUseCase<
    TCell,
    TMove extends IMove,
    TState extends IGameState<TCell>
  >(WidgetRef ref) {
    final audioService = ref.read(audioServiceProvider);
    final mapperRegistry = ref.read(soundEventMapperRegistryProvider);
    return StartGameUseCase<TCell, TMove, TState>(
      progressRepository: ref.read(progressRepositoryProvider),
      seedGenerator: ref.read(seedGeneratorProvider),
      savedSessionRepository: ref.read(savedSessionRepositoryProvider),
      persistSessionUseCase: ref.read(persistSessionUseCaseProvider),
      observerFactory: (gameId) => AudioGameObserver(
        gameId: gameId,
        audioService: audioService,
        mapperRegistry: mapperRegistry,
      ),
    );
  }

  /// Optional variant-specific localization for domain [Rejection]s.
  ///
  /// Returning `null` falls back to the variant-neutral copy in [GameScreen].
  String? localizeRejection(AppLocalizations l10n, Rejection rejection) => null;

  /// Optional variant-specific HUD accessory widget rendered inside the shared
  /// [GameScreen] HUD bar (e.g., active streak badge for Hexa Lines).
  Widget? buildHudAccessory(
    BuildContext context,
    IGameSessionController controller,
  ) => null;

  /// Builds the variant's interactive play area (board canvas + controls) for
  /// the current [state].
  Widget buildPlayArea(
    BuildContext context,
    IGameSessionController controller,
    GameViewState<Object?> state,
  );
}
