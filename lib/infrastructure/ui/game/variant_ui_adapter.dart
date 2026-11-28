import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hexa/adapters/adapters.dart';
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

  /// Releases the transient resolution lock (`isResolving`) after a variant UI
  /// completes its post-turn feedback window (`UC-004 A2`).
  void completeResolution();

  void dispose();
}

/// Infrastructure UI adapter binding a concrete variant's typed
/// [GameViewModel] and board/control widgets to the shared [GameScreen] shell
/// (`ADR-0008`).
abstract interface class IVariantUiAdapter {
  /// Canonical `gameId` matching the registered domain [IGameVariant].
  String get gameId;

  /// Creates a fresh variant-typed [IGameSessionController] wired from root
  /// Riverpod providers.
  IGameSessionController createController(WidgetRef ref);

  /// Builds the variant's interactive play area (board canvas + controls) for
  /// the current [state].
  Widget buildPlayArea(
    BuildContext context,
    IGameSessionController controller,
    GameViewState<Object?> state,
  );
}
