# Extensibility Guide — Adding a New Game Variant

HexaBlock Suite is built around **one generic hexagonal engine** (`lib/domain/engine/`), **one set of generic use cases** (`lib/application/`), **one generic gameplay ViewModel** (`GameViewModel`), and **one shared screen shell** (`HomeScreen` / `GameScreen`).

Adding a new game variant (such as `hexa_fit` or a future fourth variant, alongside existing `hexa_lines` and `hexa_merge`) is strictly additive across layers (`ADR-0002`, `ADR-0003`, `ADR-0007`, `ADR-0008`). You **never edit**:

- `lib/domain/engine/**` (`GameEngine`, `Board`, `IGameRules`, `GameEngineAssembler`, `GameVariantRegistry`)
- `lib/application/**` (`LoadHomeUseCase`, `StartGameUseCase`, `SubmitMoveUseCase`, `UndoMoveUseCase`, `PersistSessionUseCase`, `RecordGameResultUseCase`, `SoundCue`, `AudioGameObserver`, `EngineSoundMapper`, `SoundEventMapperRegistry`)
- `lib/adapters/presentation/home_view_model.dart` or `game_view_model.dart`
- `lib/adapters/persistence/progress_row_mapper.dart`, `saved_session_mapper.dart`, or `session_state_codec_registry.dart`
- `lib/infrastructure/persistence/app_database.dart`, `sqlite_progress_repository.dart`, or `sqlite_saved_session_repository.dart`
- `lib/infrastructure/ui/home/home_screen.dart`, `lib/infrastructure/ui/game/game_screen.dart`, or `lib/infrastructure/ui/l10n/variant_l10n.dart`

---

## Step-by-Step Checklist

### 1. Domain Layer (`lib/domain/variants/<variant>/`) — Pure Dart only

Create a self-contained folder under `lib/domain/variants/<variant>/` with zero Flutter, DB, or third-party imports (`ADR-0002`):

1. **Cell & Move types:** Define your immutable cell payload `TCell` (implementing `IMergeable<TCell>` only if the variant needs merge semantics) and `TMove extends IMove`.
2. **State & Events:** Define an immutable `TState implements IGameState<TCell>` and variant-specific `IDomainEvent`s (for example `LineCleared`, `TrayRefilled` in `hexa_lines`).
3. **Strategies (`IGameRules`, `IScoringPolicy`, optional `IPieceSource`):**
   - Implement `IGameRules<TCell, TMove, TState>` (`validate`, `apply`, `resolveStep`, `evaluateOutcome`).
   - Implement `IScoringPolicy<TState>` (`computeTurnDelta`).
   - Reuse `SeededRandom` (`IRandomSource`) and `IPieceSource` injected by the assembler (`ADR-0007`); never call `Random()` or `DateTime.now()`.
4. **Abstract Factory (`IGameVariantFactory<TCell, TMove, TState>`):**
   - Expose canonical `gameId` and `GameMode` (`endless` or `levels`).
   - Implement `createRules`, `createScoring`, `createInitialState`, `createProgressModel`, optional `createPieceSource`, and optional capability factories (`undoLimit`, `allowRedo`, `timeLimit`) (`ADR-0006`, `ADR-0007`).
   - Add a barrel export file `lib/domain/variants/<variant>/<variant>.dart`.
   - If the variant uses levels (e.g., Hexa Fit), load and validate level JSON assets via a builder without hardcoding level definitions in the engine.

### 2. Presentation & Persistence Adapters (`lib/adapters/`) — Pure Dart only

Isolate variant-specific state projection and pure-Dart interaction helpers behind `IVariantPresenter<TState, TBoardView>` (`ADR-0003`, `ADR-0008`), and isolate mid-session state serialization behind `ISessionStateCodec<TState>` (`ADR-0009`):

1. **Immutable Board View (`<Variant>BoardView`):**
   - Expose immutable snapshots of everything the variant UI needs (board coordinates, cell payloads, trays/pools/targets, and any event-derived UI cues such as `lastClearedCoords` in `HexaLinesBoardView` or `lastMovements` / `lastMergedCoords` / `lastSpawnedCoord` in `HexaMergeBoardView`).
   - Put pure-Dart preview/hit validation helpers (delegating directly to domain `Board` / `Piece` contracts) on `<Variant>BoardView` so Flutter widgets never duplicate game rules.
2. **Presenter (`<Variant>Presenter extends IVariantPresenter<TState, <Variant>BoardView>`):**
   - Implement `present(TState state, {List<IDomainEvent> lastEvents = const []})` to map domain state and turn events into `<Variant>BoardView`.
   - Override `hasResolutionFeedback(List<IDomainEvent> events)` when a turn's visual feedback window must lock `GameViewState.isResolving` until `completeResolution()` is called (`UC-004 A2`).
   - `GameViewModel` automatically derives `supportsUndo` / `canUndo` from the assembled engine and executes `undo()` generically via `UndoMoveUseCase` whenever the domain factory enables `undoLimit` (`UC-005`).
   - Export the presenter and board view from `lib/adapters/adapters.dart`.
3. **Optional Session State Codec (`lib/adapters/persistence/<variant>_session_state_codec.dart`):**
   - If the variant supports resuming mid-game `SavedSession`s, implement `ISessionStateCodec<TState>` (validating decoded fields and throwing `SavedSessionFormatException` on corrupt payloads) and export it from `lib/adapters/adapters.dart`.
   - `Progress` and per-level `LevelRecord` SQLite persistence work automatically via `ProgressRowMapper` even if no session state codec is registered yet (`SqliteSavedSessionRepository` safely no-ops for unregistered `gameId`s).
4. **Optional Sound Cues & Event Mapper (`lib/adapters/audio/`) — (`ADR-0010`):**
   - Declare variant-specific `SoundCue` constants (e.g., `static const SoundCue myCue = SoundCue('<variant>.my_cue')`) in `lib/adapters/audio/<variant>_sound_cues.dart` without modifying `SoundCue` in `lib/application/audio/sound_cue.dart`.
   - Implement `ISoundEventMapper` (`List<SoundCue> map(List<IDomainEvent> events)`) in `lib/adapters/audio/<variant>_sound_mapper.dart` and export it from `lib/adapters/adapters.dart`. `AudioGameObserver` automatically coalesces all domain events emitted synchronously in a single turn tick into one batch before invoking your mapper.
   - `EngineSoundMapper` already handles `MoveUndone` (`SoundCue.undo`), `MoveRedone` (`SoundCue.redo`), `Victory` (`SoundCue.victory`), and `GameOver` (`SoundCue.gameOver`) while keeping `MovePlayed` silent, and `GameViewModel` plays `SoundCue.invalidMove` on any domain `Rejection`. Variants without a registered `ISoundEventMapper` degrade silently.

### 3. Infrastructure UI, Localization & DI (`lib/infrastructure/` & `lib/l10n/`)

Bind the typed domain factory and pure-Dart presenter to the shared Flutter shell (`ADR-0008`):

1. **Localization (`lib/l10n/app_en.arb` & `lib/l10n/app_es.arb`):**
   - Add English and Spanish strings for the variant's title, description, rejection messages, and any variant-specific HUD/control labels.
   - Run `flutter gen-l10n` to regenerate `AppLocalizations`.
2. **UI Adapter (`lib/infrastructure/ui/game/<variant>_ui_adapter.dart`):**
   - Implement an `IGameSessionController` (including `start`, `playAgain`, `undo`, and `completeResolution`) wrapping `GameViewModel<TCell, TMove, TState, <Variant>BoardView>` (reading only immutable `viewModel.state`—never reaching into the underlying engine).
   - Extend `IVariantUiAdapter`:
     - `gameId` — matches the domain factory's canonical `gameId`.
     - `localizedTitle(AppLocalizations l10n)` and `localizedDescription(AppLocalizations l10n)` — consumed automatically by `HomeScreen`, `GameScreen`, and `localizedVariantCopy(...)` with zero `switch (gameId)` statements.
     - `createController(WidgetRef ref)` — wires `StartGameUseCase` (passing `observerFactory` with `AudioGameObserver` using `audioServiceProvider` and `soundEventMapperRegistryProvider`), `SubmitMoveUseCase`, `UndoMoveUseCase`, `GameViewModel` (with `audioService`), and `<Variant>Presenter` from root Riverpod providers.
     - `buildPlayArea(BuildContext context, IGameSessionController controller, GameViewState<Object?> state)` — mounts the shared `HexBoardWidget` (`ADR-0005`, supporting optional `cellLabels` / `cellLabelColors` for numeric/symbolic tile variants like Hexa Merge) and variant-specific controls/gestures.
     - Optional `localizeRejection(AppLocalizations l10n, Rejection rejection)` — returns variant-specific localized copy for domain `Rejection`s (e.g., Hexa Lines piece placement vs. Hexa Merge blocked slide); defaults to `null` so `GameScreen` falls back to variant-neutral copy.
     - Optional `buildHudAccessory(BuildContext context, IGameSessionController controller)` — returns an optional variant HUD badge (e.g., Hexa Lines `Streak` badge or Hexa Merge `Target` tile badge) rendered inside the shared `GameScreen` HUD bar; defaults to `null`.
   - `GameScreen` automatically shows or hides the AppBar Undo control based on `GameViewState.supportsUndo` / `canUndo` and delegates taps to `IGameSessionController.undo()`.
3. **Offline Audio Assets (`assets/audio/` & `tool/generate_audio_assets.py`):**
   - Add deterministic `.wav` asset generators to `tool/generate_audio_assets.py` and run it to write bundled files under `assets/audio/`.
   - Register each new `SoundCue -> 'audio/<file>.wav'` mapping in `soundAssetRegistryProvider` (`SoundAssetRegistry`). Unregistered cues degrade silently without throwing.
4. **Composition-Root Registration (`lib/infrastructure/di/providers.dart`):**
   - Register `<Variant>Factory()` in `gameVariantRegistryProvider`.
   - Register `<Variant>UiAdapter()` in `variantUiRegistryProvider`.
   - If the variant implements `ISessionStateCodec<TState>`, register `const <Variant>SessionStateCodec()` in `sessionStateCodecRegistryProvider`.
   - If the variant implements `ISoundEventMapper`, register `<Variant>SoundMapper()` by `gameId` in `soundEventMapperRegistryProvider` (`SoundEventMapperRegistry`).

Once registered in those providers, the variant automatically appears on `HomeScreen`, persists `Progress` / `LevelRecord`s and resumable `SavedSession`s in SQLite (`ADR-0009`), participates in progress/resume/undo flows (`LoadHomeUseCase`, `PersistSessionUseCase`, `RecordGameResultUseCase`, `UndoMoveUseCase`), and launches into the shared `GameScreen` shell.

---

## Verification Checklist

Before opening a PR for a new variant, verify:

1. `python3 tool/check_architecture.py` passes (pure `domain/`, `application/`, and `adapters/` import boundaries, determinism guards, and test naming conventions).
2. `git diff <base>...HEAD -- lib/domain/engine/ lib/application/` shows **zero edits** to the generic engine and use cases.
3. Domain tests (`test/domain/variants/<variant>/`), presenter/ViewModel tests (`test/adapters/presentation/`), and widget tests (`test/widget/`, using `GameRobot` and in-memory fakes) all pass under `dart test` and `flutter test`.
4. `flutter analyze --fatal-infos` reports zero issues.
