# ADR-0008: Variant-agnostic application and presentation seam via registered variant adapters

- Status: accepted
- Date: 2026-11-28
- Requirements: RF-016, RF-017, RNF-01, RNF-02

## Context

`lib/domain/` keeps `GameVariantRegistry` non-generic (`IGameVariant`), while
`IGameVariantFactory<TCell, TMove, TState>`, `IGameEngine<TCell, TMove, TState>`, and
`AssembledGame<TCell, TMove, TState>` are strongly typed per variant. Every variant has
distinct cell payloads (`HexColor`, `PieceId`, `Tile`), auxiliary play state
(`LinesState.tray` and `streak`, `FitState.pool`, `MergeState.targetValue`), and input
gestures (drag-and-drop placement, rotation/removal, 6-way axial swipe).

At the same time, `AGENTS.md` §1 & §3 and `ADR-0003` forbid `if (variant == ...)` or
runtime type checks (`is HexaLinesFactory`) inside use cases and ViewModels, and require
one generic ViewModel per screen (`HomeScreen`, `GameScreen`) with zero Flutter or
Riverpod imports in `lib/application/` and `lib/adapters/`.

## Decision

Keep `lib/application/` and `lib/adapters/presentation/` strictly generic, and isolate
variant-specific projection and UI controls behind registered adapters keyed by `gameId`:

- **Application (`lib/application/`):**
  - Use cases implement `IUseCase<TInput, TOutput>` (`Future<TOutput> call(TInput input)`),
    preparing a uniform seam for future library-free AOP decorators and async storage.
  - Gameplay use cases (`StartGameUseCase<TCell, TMove, TState>`,
    `SubmitMoveUseCase<TCell, TMove, TState>`) remain generic over `<TCell, TMove, TState>`.
  - Post-turn persistence is delegated out of `SubmitMoveUseCase` to single-responsibility
    collaborators (`PersistSessionUseCase` over `ISavedSessionRepository` and
    `RecordGameResultUseCase` over `IProgressRepository` + `IProgressModel`).
- **Presentation (`lib/adapters/presentation/`, pure Dart):**
  - One `HomeViewModel` consumes `LoadHomeUseCase` (driven dynamically by
    `GameVariantRegistry`).
  - One generic `GameViewModel<TCell, TMove, TState, TBoardView>` owns the shared HUD,
    `isResolving` input lock (`UC-004 A2`), exception/warning handling (`UC-004 E1`), and
    optional capability facets (`canUndo`, `canRedo`, `elapsed`).
  - Variant-specific state projection and pure-Dart interaction helpers (e.g., placement
    preview validation) live behind `IVariantPresenter<TState, TBoardView>` (such as
    `HexaLinesPresenter` producing immutable `HexaLinesBoardView`).
- **UI & DI (`lib/infrastructure/`):**
  - One shared `GameScreen` shell renders the HUD, feedback banners, and terminal result
    overlay, and resolves a registered `IVariantUiAdapter` from `VariantUiRegistry` by
    `gameId` to mount the variant's board canvas and input controls.
  - Shared pointy-top hexagonal geometry (`ADR-0005`) lives in a reusable Flutter hex
    board widget consumed by every variant UI adapter.

## Considered Options

- **Type-erase runtime state into a single non-generic controller/DTO in `application/`** —
  rejected: forces unsafe casts or lowest-common-denominator DTOs to represent trays,
  rotatable pools, and numeric merge tiles, eroding compile-time safety.
- **Concrete ViewModel and Screen subclasses per variant (`HexaLinesViewModel`,
  `HexaLinesScreen`)** — rejected: duplicates turn-lifecycle, locking, error handling,
  and HUD orchestration across variants and conflicts with `ADR-0003`.

## Consequences

- Adding `hexa_fit` or `hexa_merge` later adds only new domain variant classes, a pure-Dart
  `IVariantPresenter`, a Flutter `IVariantUiAdapter`, and composition-root registration —
  zero edits to `GameEngine`, use cases, `HomeViewModel`, `GameViewModel`, or `GameScreen`.
- `GameViewModel` carries four type parameters (`<TCell, TMove, TState, TBoardView>`),
  which are bound once per variant inside its `IVariantUiAdapter` / Riverpod provider.
- Both `lib/application/` and `lib/adapters/` remain 100% pure Dart and unit-testable
  with `package:test` (`ADR-0003`, `ADR-0004`, `tool/check_architecture.py`).
