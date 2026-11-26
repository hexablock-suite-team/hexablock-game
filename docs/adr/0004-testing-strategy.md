# ADR-0004: Hybrid layered testing strategy without real DB

- Status: accepted
- Date: 2026-11-27
- Requirements: RNF-04, RNF-05, RNF-06, RNF-07, RNF-12

## Context

The initial `docs/TESTING_ARCHITECTURE.md` required a uniform 3-level test architecture
(Test -> fluent Testing API -> Object Mother, forbidding direct constructors inside
`test(...)`) and a dedicated test for every function and value object. That pattern came
from a backend DDD CRUD context and chafes against HexaBlock Suite's actual architecture:

- `lib/domain/` is a pure, immutable hexagonal-grid engine (`Coord`, `HexTopology`,
  `Board<TCell>`, `Piece<TCell>`, `GameEngine`, strategy rules) with no external ports or
  mocks to hide ([ADR-0002](0002-domain-purity.md)).
- `lib/adapters/presentation/` holds pure-Dart ViewModels ([ADR-0003](0003-presentation-mvvm.md))
  that were uncovered by the previous layout, alongside persistence mappers, level loading,
  client-backend contracts, and Flutter UI navigation.
- The written project specification requires AAA, `should_<result>_when_<condition>` naming,
  a fake cell test double for engine independence, deterministic RNG, and automated unit,
  integration, and widget suites — it does not mandate the 3-level wrapper everywhere.

## Decision

Adopt a **hybrid, layered testing strategy** tailored to each Clean Architecture layer:

- **`domain/` (primitives, engine, variants):** behavior-focused Classical-school unit tests
  in `package:test` plus deterministic seeded invariant loops (no third-party PBT library).
  Simple value objects (`Coord`, `Score`, `Tile`, moves) may be constructed directly; complex
  grids, pieces, and states use fluent **Builders** (`BoardBuilder`, `PieceBuilder`,
  `LevelConfigBuilder`); multi-turn engine/undo/event flows use a generic
  **`EngineScenario<TCell, TMove, TState>`** helper. Engine tests use `FakeCell` + stub rules.
  Zero `mocktail` in `domain/`.
- **`application/` & `adapters/presentation/` (use cases & ViewModels):** **sociable** tests
  in `package:test` running against real `domain/` (and real use cases for ViewModels) with
  hand-written **in-memory fake repositories**. Introduce a lightweight **Test Harness /
  Testing API** only when multi-port setup or scenarios repeat. Use `mocktail` strictly at
  unmanaged boundaries and AOP decorators (`IApiClient`, `ILogger`, `IAudioService`,
  `IGameObserver`).
- **`integration/` (persistence & level loading — no real DB):** run real use cases and real
  mappers/DTOs against **in-memory repository fakes** (plus serialization round-trip tests)
  and validate the actual bundled JSON files for all >= 15 Hexa Fit levels. Do not boot a
  real SQLite engine in automated tests.
- **`contracts/`:** validate client-backend HTTP DTOs, error shapes, and `gameId` filtering
  using **lightweight JSON/OpenAPI contract fixtures** in `package:test` rather than native
  `pact_dart` / `libpact_ffi`.
- **`widget/`:** test screen rendering, user actions, and navigation flows in `flutter_test`
  with Riverpod `ProviderScope` overrides (in-memory fakes) and thin **Widget Robots**. Skip
  pixel-golden tests.
- **CI & coverage:** CI runs all suites plus `lib/domain/**` and `lib/adapters/**` import
  checks; line coverage is reported as informational with no hard percentage gate.

## Considered Options

- **Keep strict 3-level architecture everywhere** — rejected: adds heavy wrapper boilerplate
  to pure geometry/rules without improving refactor resistance, obscures 2D hex setups, and
  omits outer layers.
- **Drop Testing API / Harnesses completely (pure builders only)** — rejected: multi-port use
  cases and ViewModels benefit from a reusable Harness when wiring repeats.
- **In-memory SQLite (`sqflite_common_ffi`) for integration tests** — rejected: introduces
  native `libsqlite3`/FFI setup friction across Windows, WSL, and Linux CI; persistence sits
  behind repository ports and is covered via in-memory fakes plus mapper round-trips.
- **Full Pact consumer tests (`pact_dart`)** — rejected for v1: wraps native `libpact_ffi`
  binaries and adds CI overhead unless the backend actively verifies Pact files.
- **Hard coverage % gate in CI** — rejected: encourages cosmetic tests for trivial getters
  instead of testing meaningful behaviors and edge cases.

## Consequences

- Domain, application, adapter, integration, and contract tests all run under `package:test`
  in milliseconds with zero Flutter engine and zero native SQLite/FFI dependencies.
- Refactoring or splitting use cases does not break ViewModel tests because ViewModels are
  tested sociably through real use cases.
- SQLite-specific SQL syntax or schema migration bugs are not caught by unit/integration
  suites; they rely on thin SQLite adapter code, mapper round-trip tests, and manual Android
  smoke checks.
- Client-backend contract drift is caught only if shared JSON fixtures stay synced with the
  backend OpenAPI specification.
- Enforcement: `docs/TESTING_ARCHITECTURE.md` and `AGENTS.md` §4 govern PR reviews, and CI
  enforces all test suites plus the `lib/domain/**` and `lib/adapters/**` import checks.
