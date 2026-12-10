import 'package:hexa/adapters/persistence/persistence_schema.dart';
import 'package:hexa/adapters/persistence/saved_session_mapper.dart';
import 'package:hexa/adapters/persistence/session_state_codec_registry.dart';
import 'package:hexa/application/ports/saved_session_repository.dart';
import 'package:sqflite/sqflite.dart';

import 'app_database.dart';

/// Thin SQLite implementation of [ISavedSessionRepository] backed by
/// [AppDatabase], [SavedSessionMapper], and [SessionStateCodecRegistry],
/// dynamically scoped to the active **Profile** (`C-002`, `UC-003 A1`,
/// `UC-015 E1`, `ADR-0009`, `ADR-0012`).
///
/// Unregistered `gameId`s degrade safely (`save` is a no-op, `load` returns
/// `null`, `hasSavedSession` returns `false`). Corrupt or schema-mismatched
/// rows self-heal automatically during [load] by deleting the unreadable row
/// and returning `null`.
final class SqliteSavedSessionRepository implements ISavedSessionRepository {
  final AppDatabase _database;
  final SavedSessionMapper _mapper;
  final String Function() _activeProfileId;
  final DateTime Function() _nowUtc;

  SqliteSavedSessionRepository({
    required this._database,
    required SessionStateCodecRegistry codecs,
    String Function()? activeProfileId,
    DateTime Function()? nowUtc,
  }) : _mapper = SavedSessionMapper(codecs: codecs),
       _activeProfileId = activeProfileId ?? _defaultProfileId,
       _nowUtc = nowUtc ?? _defaultNowUtc;

  static String _defaultProfileId() => PersistenceSchema.defaultProfileId;

  static DateTime _defaultNowUtc() => DateTime.now().toUtc();

  @override
  Future<bool> hasSavedSession(String gameId) async {
    if (!_mapper.supports(gameId)) {
      return false;
    }
    final db = await _database.open();
    final rows = await db.query(
      SavedSessionsTable.tableName,
      columns: const <String>[SavedSessionsTable.colGameId],
      where:
          '${SavedSessionsTable.colProfileId} = ? AND '
          '${SavedSessionsTable.colGameId} = ?',
      whereArgs: <Object?>[_activeProfileId(), gameId],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  @override
  Future<void> save<TState>(SavedSession<TState> savedSession) async {
    if (!_mapper.supports(savedSession.gameId)) {
      return;
    }
    final row = _mapper.toRow<TState>(
      savedSession,
      profileId: _activeProfileId(),
      updatedAtMs: _nowUtc().millisecondsSinceEpoch,
    );
    final db = await _database.open();
    await db.insert(
      SavedSessionsTable.tableName,
      row,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<SavedSession<TState>?> load<TState>(String gameId) async {
    if (!_mapper.supports(gameId)) {
      return null;
    }
    final db = await _database.open();
    final rows = await db.query(
      SavedSessionsTable.tableName,
      where:
          '${SavedSessionsTable.colProfileId} = ? AND '
          '${SavedSessionsTable.colGameId} = ?',
      whereArgs: <Object?>[_activeProfileId(), gameId],
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }
    try {
      return _mapper.fromRow<TState>(rows.first);
    } on FormatException {
      await delete(gameId);
      return null;
    }
  }

  @override
  Future<void> delete(String gameId) async {
    final db = await _database.open();
    await db.delete(
      SavedSessionsTable.tableName,
      where:
          '${SavedSessionsTable.colProfileId} = ? AND '
          '${SavedSessionsTable.colGameId} = ?',
      whereArgs: <Object?>[_activeProfileId(), gameId],
    );
  }
}
