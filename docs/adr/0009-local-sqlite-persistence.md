# ADR-0009: Local SQLite persistence for Progress and SavedSession with codec registry and Web fallback

- Status: accepted
- Date: 2026-11-30
- Requirements: C-002, RF-007, RF-021, RNF-01, RNF-02, RNF-15, UC-003 A1, UC-015

## Context

HexaBlock Suite previously backed `IProgressRepository` and
`ISavedSessionRepository` with volatile in-memory adapters, losing all player
`Progress` (endless high scores and per-level `LevelRecord` entries) and
resumable `SavedSession` checkpoints whenever the Android app closed. Constraint
`C-002` and requirements `RF-007`, `RF-021`, and `RNF-15` require offline-first
local SQLite persistence while preserving three architectural guarantees:

1. **Open/Closed variant extensibility (`RNF-01`, `ADR-0008`):** adding
   `hexa_fit` or a fourth variant must never edit persistence repositories,
   use cases, or the generic engine.
2. **Clean Architecture purity (`RNF-02`, `ADR-0002`, `ADR-0003`) & testability
   (`ADR-0004`):** `lib/domain/` and `lib/adapters/` must have zero `flutter`,
   `sqflite`, or `path` imports, and automated CI tests must verify all
   serialization, row mapping, and corruption recovery in pure Dart without
   `sqflite_common_ffi`.
3. **Web development preview (`ADR-0001`) & future multi-account sync
   (`UC-012`–`UC-016`):** Flutter Web previews must keep running without SQLite
   WASM/worker configuration, and the schema must isolate guest vs. future
   authenticated profiles without a destructive migration.

## Decision

Implement relational local SQLite persistence (`sqflite` + `path`) behind the
unchanged `IProgressRepository` and `ISavedSessionRepository` ports, separating
pure-Dart serialization/mapping in `lib/adapters/persistence/` from a thin
database shell in `lib/infrastructure/persistence/`:

- **Domain randomness seam (`lib/domain/engine/random/seeded_random.dart`):**
  - Promote `SeededRandom`'s snapshot type to a public immutable
    `SeededRandomSnapshot` value object exposing its unsigned 32-bit `state`
    integer so outer persistence adapters can persist and reconstruct exact
    PRNG state without exposing or duplicating Mulberry32 internals.
- **Pure-Dart persistence adapters (`lib/adapters/persistence/`):**
  - Centralize table names, column names, `databaseVersion = 1`,
    `sessionPayloadSchemaVersion = 1`, and `defaultProfileId = 'guest'` in
    `PersistenceSchema` / `ProgressTable` / `LevelRecordsTable` /
    `SavedSessionsTable`.
  - Provide `ProgressRowMapper` to translate `Progress` + `LevelRecord` maps to
    and from normalized `progress` and `level_records` rows scoped by
    `profile_id`.
  - Introduce `ISessionStateCodec<TState>` and `SessionStateCodecRegistry` keyed
    by canonical `gameId`, with concrete codecs `HexaLinesSessionStateCodec` and
    `HexaMergeSessionStateCodec`.
  - Provide `SavedSessionMapper` translating `SavedSession<TState>` (envelope,
    `SeededRandomSnapshot` or `null`, and codec-encoded `state_json`) to and
    from `saved_sessions` rows, enforcing `schema_version` and throwing a
    dedicated `SavedSessionFormatException` on any malformed, missing,
    out-of-range, or type-mismatched payload.
- **Relational SQLite v1 schema (`lib/infrastructure/persistence/`):**
  - `progress(profile_id, game_id, best_score, updated_at)` —
    `PRIMARY KEY (profile_id, game_id)`.
  - `level_records(profile_id, game_id, level_id, stars, best_score, best_moves, best_elapsed_ms)` —
    `PRIMARY KEY (profile_id, game_id, level_id)` with
    `FOREIGN KEY (profile_id, game_id) REFERENCES progress(profile_id, game_id) ON DELETE CASCADE`.
  - `saved_sessions(profile_id, game_id, seed, score, status, move_count, rng_state, state_json, schema_version, updated_at)` —
    `PRIMARY KEY (profile_id, game_id)`.
  - `AppDatabase` opens SQLite lazily with a memoized future (resetting on open
    failure so retries succeed) and enables `PRAGMA foreign_keys = ON` in
    `onConfigure`.
  - `SqliteProgressRepository` saves atomically inside a transaction using
    update-then-insert on `progress` (compatible with all Android SQLite
    versions, including SQLite 3.22 on API 28–29, while avoiding `INSERT OR
    REPLACE` cascading deletes) and reconciles `level_records`.
  - `SqliteSavedSessionRepository` degrades safely for variants without a
    registered codec (`save` is a no-op, `load` returns `null`,
    `hasSavedSession` returns `false`) and self-heals on `FormatException` /
    `SavedSessionFormatException` during `load` by deleting the unreadable row
    and returning `null` (`UC-015 E1`).
- **Composition-root DI & Web fallback (`lib/infrastructure/di/providers.dart`):**
  - Wire `appDatabaseProvider` and `sessionStateCodecRegistryProvider` at the
    composition root.
  - Return `SqliteProgressRepository` and `SqliteSavedSessionRepository` on
    mobile/desktop targets while automatically falling back to
    `InMemoryProgressRepository` and `InMemorySavedSessionRepository` when
    `kIsWeb` is true (`ADR-0001`).

## Considered Options

- **Store all `Progress` and `LevelRecord` entries as a single JSON blob in one
  SQLite column (or Hive key-value box)** — rejected: violates `C-002` (SQLite)
  for Hive and makes relational per-level queries, foreign-key integrity, and
  future per-level sync diffing harder than normalized `progress` +
  `level_records` tables.
- **Hardcode variant serialization switches inside `SqliteSavedSessionRepository`** —
  rejected: violates the Open/Closed Principle (`RNF-01`, `AGENTS.md §3`) and
  would create merge conflicts with parallel variant branches like `hexa_fit`.
- **Add `sqflite_common_ffi` to run automated SQLite engine tests in CI** —
  rejected: explicitly excluded by `ADR-0004`; pure-Dart mapper/codec unit tests
  plus row-backed sociable integration tests verify serialization, RNG
  determinism, and corruption recovery in milliseconds with zero native binary
  setup.
- **Configure SQLite WASM / IndexedDB for Flutter Web** — rejected: Web is a
  development preview target (`ADR-0001`), so automatic `kIsWeb` fallback to
  in-memory repositories keeps Web zero-config and reliable.

## Consequences

- Adding `hexa_fit` or any future variant's session persistence requires only
  implementing `ISessionStateCodec<TState>` in `lib/adapters/persistence/` and
  registering it in `sessionStateCodecRegistryProvider`; `Progress` +
  `LevelRecord` persistence works immediately on day one even before a session
  codec is registered.
- `tool/check_architecture.py` enforces zero `sqflite` or `path` imports in
  `lib/domain/`, `lib/application/`, and `lib/adapters/`.
- Widget test robots (`HomeRobot`, `GameRobot`) must always override both
  `progressRepositoryProvider` and `savedSessionRepositoryProvider` with
  in-memory fakes so headless VM widget tests never touch the `sqflite` platform
  channel.
- Upcoming authentication and cloud sync (`UC-012`–`UC-016`) can inject a
  profile-scoped `profileId` into `SqliteProgressRepository` and
  `SqliteSavedSessionRepository` without rebuilding the v1 schema.
