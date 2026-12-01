/// Centralized pure-Dart metadata for local SQLite persistence (`ADR-0009`).
///
/// Shared between pure-Dart row mappers in `lib/adapters/persistence/` and the
/// thin `sqflite` infrastructure layer in `lib/infrastructure/persistence/`.
abstract final class PersistenceSchema {
  /// Relational SQLite schema version passed to `openDatabase`.
  static const int databaseVersion = 2;

  /// Default SQLite database filename under the platform databases directory.
  static const String databaseFileName = 'hexablock.db';

  /// Serialization format version stored inside `saved_sessions.schema_version`.
  static const int sessionPayloadSchemaVersion = 1;

  /// Default `profile_id` used for local guest play before account sync.
  static const String defaultProfileId = 'guest';
}

/// Table and column constants for the `progress` SQLite table.
abstract final class ProgressTable {
  static const String tableName = 'progress';
  static const String colProfileId = 'profile_id';
  static const String colGameId = 'game_id';
  static const String colBestScore = 'best_score';
  static const String colUpdatedAt = 'updated_at';
}

/// Table and column constants for the `level_records` SQLite table.
abstract final class LevelRecordsTable {
  static const String tableName = 'level_records';
  static const String colProfileId = 'profile_id';
  static const String colGameId = 'game_id';
  static const String colLevelId = 'level_id';
  static const String colStars = 'stars';
  static const String colBestScore = 'best_score';
  static const String colBestMoves = 'best_moves';
  static const String colBestElapsedMs = 'best_elapsed_ms';
}

/// Table and column constants for the `saved_sessions` SQLite table.
abstract final class SavedSessionsTable {
  static const String tableName = 'saved_sessions';
  static const String colProfileId = 'profile_id';
  static const String colGameId = 'game_id';
  static const String colSeed = 'seed';
  static const String colScore = 'score';
  static const String colStatus = 'status';
  static const String colMoveCount = 'move_count';
  static const String colRngState = 'rng_state';
  static const String colStateJson = 'state_json';
  static const String colSchemaVersion = 'schema_version';
  static const String colUpdatedAt = 'updated_at';
}

/// Table and column constants for the device-global `app_preferences` SQLite
/// key-value table (`ADR-0010`).
abstract final class AppPreferencesTable {
  static const String tableName = 'app_preferences';
  static const String colKey = 'pref_key';
  static const String colValue = 'pref_value';

  static const String keyThemeMode = 'theme_mode';
  static const String keyLocale = 'locale';
  static const String keySfxEnabled = 'sfx_enabled';
  static const String keySfxVolume = 'sfx_volume';
}
