import 'package:hexa/adapters/persistence/persistence_schema.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Shared lazy-initialized SQLite database lifecycle helper (`C-002`,
/// `UC-015 A1`, `ADR-0009`).
///
/// Concurrent first-time callers share a single memoized `openDatabase` future;
/// failed opens clear the cached future so subsequent operations can retry.
final class AppDatabase {
  final String _databaseName;
  Future<Database>? _opening;

  AppDatabase({this._databaseName = PersistenceSchema.databaseFileName});

  /// Returns the open [Database] instance, opening and initializing the schema
  /// lazily on first access.
  Future<Database> open() {
    final existing = _opening;
    if (existing != null) {
      return existing;
    }
    late final Future<Database> future;
    future = _openInternal().catchError((Object error, StackTrace stackTrace) {
      if (identical(_opening, future)) {
        _opening = null;
      }
      Error.throwWithStackTrace(error, stackTrace);
    });
    _opening = future;
    return future;
  }

  /// Closes the underlying SQLite connection if it has been opened.
  Future<void> close() async {
    final pending = _opening;
    _opening = null;
    if (pending == null) {
      return;
    }
    try {
      final db = await pending;
      await db.close();
    } catch (_) {
      // Ignore close errors when the initial open failed.
    }
  }

  Future<Database> _openInternal() async {
    final databasesPath = await getDatabasesPath();
    final dbPath = p.join(databasesPath, _databaseName);
    return openDatabase(
      dbPath,
      version: PersistenceSchema.databaseVersion,
      onConfigure: _onConfigure,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
    try {
      // rawQuery is required on Android SQLite because PRAGMA journal_mode
      // returns a result row.
      await db.rawQuery('PRAGMA journal_mode = WAL');
      await db.execute('PRAGMA synchronous = NORMAL');
    } catch (_) {
      // Fall back to default journal mode if a platform SQLite build rejects WAL.
    }
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE ${ProgressTable.tableName} (
        ${ProgressTable.colProfileId} TEXT NOT NULL DEFAULT '${PersistenceSchema.defaultProfileId}',
        ${ProgressTable.colGameId} TEXT NOT NULL,
        ${ProgressTable.colBestScore} INTEGER NOT NULL,
        ${ProgressTable.colUpdatedAt} INTEGER NOT NULL,
        PRIMARY KEY (${ProgressTable.colProfileId}, ${ProgressTable.colGameId})
      )
    ''');

    await db.execute('''
      CREATE TABLE ${LevelRecordsTable.tableName} (
        ${LevelRecordsTable.colProfileId} TEXT NOT NULL DEFAULT '${PersistenceSchema.defaultProfileId}',
        ${LevelRecordsTable.colGameId} TEXT NOT NULL,
        ${LevelRecordsTable.colLevelId} TEXT NOT NULL,
        ${LevelRecordsTable.colStars} INTEGER NOT NULL,
        ${LevelRecordsTable.colBestScore} INTEGER NOT NULL,
        ${LevelRecordsTable.colBestMoves} INTEGER NOT NULL,
        ${LevelRecordsTable.colBestElapsedMs} INTEGER NOT NULL,
        PRIMARY KEY (
          ${LevelRecordsTable.colProfileId},
          ${LevelRecordsTable.colGameId},
          ${LevelRecordsTable.colLevelId}
        ),
        FOREIGN KEY (
          ${LevelRecordsTable.colProfileId},
          ${LevelRecordsTable.colGameId}
        ) REFERENCES ${ProgressTable.tableName} (
          ${ProgressTable.colProfileId},
          ${ProgressTable.colGameId}
        ) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE ${SavedSessionsTable.tableName} (
        ${SavedSessionsTable.colProfileId} TEXT NOT NULL DEFAULT '${PersistenceSchema.defaultProfileId}',
        ${SavedSessionsTable.colGameId} TEXT NOT NULL,
        ${SavedSessionsTable.colSeed} INTEGER NOT NULL,
        ${SavedSessionsTable.colScore} INTEGER NOT NULL,
        ${SavedSessionsTable.colStatus} TEXT NOT NULL,
        ${SavedSessionsTable.colMoveCount} INTEGER NOT NULL,
        ${SavedSessionsTable.colRngState} INTEGER,
        ${SavedSessionsTable.colStateJson} TEXT NOT NULL,
        ${SavedSessionsTable.colSchemaVersion} INTEGER NOT NULL,
        ${SavedSessionsTable.colUpdatedAt} INTEGER NOT NULL,
        PRIMARY KEY (${SavedSessionsTable.colProfileId}, ${SavedSessionsTable.colGameId})
      )
    ''');

    await _createAppPreferencesTable(db);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await _createAppPreferencesTable(db);
    }
  }

  Future<void> _createAppPreferencesTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${AppPreferencesTable.tableName} (
        ${AppPreferencesTable.colKey} TEXT PRIMARY KEY,
        ${AppPreferencesTable.colValue} TEXT NOT NULL
      )
    ''');
  }
}
