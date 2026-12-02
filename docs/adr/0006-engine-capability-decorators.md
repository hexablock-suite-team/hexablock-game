# ADR-0006: Engine capability decorators, snapshot restore, and `AssembledGame` facets

- Status: accepted
- Date: 2026-11-27
- Requirements: RF-017, RF-019, RF-031, RF-033, RF-034, RF-048

## Context

`docs/domain-engine-class-diagram.puml` models optional engine capabilities (`IUndoable`,
`ITimed`, `IRandomSeeded`) via decorators around `IGameEngine` and `IGameRules`, while
`ADR-0002` forbids `DateTime.now()` and unseeded `Random()` in `domain/`. Translating
the diagram into concrete pure-Dart contracts exposed four structural gaps:

1. `UndoableEngine` wraps `IGameEngine`, yet `IGameEngine` had no operation to restore a
   prior `GameSession<TState>` (and resynchronize `IGamePhase`), nor did `UndoableEngine`
   hold an `IRandomSource` reference to snapshot/restore `RandomSnapshot`.
2. `hexa_fit` requires unlimited undo **and** redo, whereas `hexa_merge` requires 1-step
   undo **without** redo (`UC-006 BR-006-1`).
3. `TimedRulesDecorator` decorated `IGameRules`, which receives neither `pause()` nor
   `resume()`, making pause-aware elapsed time (`UC-007`) impossible inside rules.
4. Stacking two engine decorators (`TimedEngine(UndoableEngine(GameEngine))`) hides the
   inner decorator's optional interface behind `IGameEngine` (`engine is IUndoable`
   evaluates to `false`).

## Decision

Refine the generic engine capability contracts without introducing variant checks:

- **Snapshot restore & Command+Memento undo:** Add `restore(GameSession<TState> session)`
  to `IGameEngine` (which restores the session and syncs `IGamePhase` from
  `session.status`). Give `UndoableEngine` an optional `IRandomSource?` to capture and
  restore `RandomSnapshot` alongside `GameSession`, recording `MoveCommand` entries
  (with `before` and `after` `GameSnapshot`s) in `IUndoHistory<TState>` and publishing
  `MoveUndone`/`MoveRedone` events. Reject undo/redo while paused, resolving, or in
  terminal phases (`VictoryPhase`, `GameOverPhase`).
- **Configurable redo policy:** Parameterize `BoundedUndoHistory<TState>` with both
  `limit: int?` (`null` = unlimited) and `allowRedo: bool` (`true` for Hexa Fit, `false`
  for Hexa Merge) so both variants reuse `UndoableEngine` unchanged.
- **Pause-aware time via `IClock` + `TimedEngine`:** Introduce a pure-Dart `IClock` port
  and a `TimedEngine` decorator implementing `ITimed` (starting on `start()`, freezing
  on `pause()`, resuming on `resume()`, stopping on terminal `Won`/`Lost`). Reserve
  `TimedRulesDecorator` strictly for optional rule-level time limits.
- **Explicit capability bundle:** Have `GameEngineAssembler.assemble(...)` return an
  immutable `AssembledGame<TCell, TMove, TState>` exposing `engine` (`IGameEngine`) plus
  nullable capability facets (`undoable: IUndoable?`, `timed: ITimed?`,
  `seeded: IRandomSeeded?`).

## Considered Options

- **Runtime `is IUndoable` / `is ITimed` casts on a single returned `IGameEngine`** —
  rejected: breaks whenever two capability decorators wrap the same engine (e.g., Hexa
  Fit needing both undo and timer), forcing either a monolithic combined decorator or an
  unwrap chain.
- **Keep elapsed-time tracking inside `TimedRulesDecorator`** — rejected: `IGameRules` is
  stateless per turn and does not observe `pause()`/`resume()` lifecycle transitions.
- **Split `IUndoable` into `IUndoable` + `IRedoable`** — rejected: adds a second
  decorator layer and assembler branch for a single boolean policy cleanly owned by
  `BoundedUndoHistory(allowRedo:)`.

## Consequences

- Callers (use cases and ViewModels) receive typed nullable capability facets from
  `AssembledGame` with zero `is` checks against concrete variants or decorator ordering.
- `SeededRandom` must use a pure-Dart 32-bit PRNG (e.g., Mulberry32 / xoshiro128**)
  with an immutable `RandomSnapshot`, because `dart:math.Random` cannot be snapshotted
  and 64-bit bitwise operations break on Dart web (`ADR-0001`).
- `docs/domain-engine-class-diagram.puml` must be updated to reflect `IGameEngine.restore`,
  `IClock`, `TimedEngine`, `AssembledGame`, and `BoundedUndoHistory.allowRedo`.

## Amendment (2026-12-01, Issue #40)

Spec #35 (user story 47) gives Hexa Merge a one-step redo next to its one-step undo, so
`HexaMergeFactory.createHistory()` now uses `BoundedUndoHistory(limit: 1)` with redo
allowed. The decision above is unchanged: redo remains a policy of the history, not a
separate capability, and `allowRedo: false` stays available for any variant that needs
undo without redo. A generic `RedoMoveUseCase` mirrors `UndoMoveUseCase` (`UC-006`).
