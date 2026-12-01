import 'package:hexa/adapters/persistence/persistence_schema.dart';
import 'package:hexa/adapters/persistence/progress_row_mapper.dart';
import 'package:hexa/application/ports/progress_repository.dart';
import 'package:hexa/domain/domain.dart';
import 'package:sqflite/sqflite.dart';

import 'app_database.dart';

/// Thin SQLite implementation of [IProgressRepository] backed by [AppDatabase]
/// and [ProgressRowMapper], scoped to a `profile_id` (`C-002`, `RF-007`,
/// `RF-021`, `ADR-0009`).
final class SqliteProgressRepository implements IProgressRepository {
  final AppDatabase _database;
  final ProgressRowMapper _mapper;
  final String _profileId;
  final DateTime Function() _nowUtc;

  SqliteProgressRepository({
    required this._database,
    this._mapper = const ProgressRowMapper(),
    this._profileId = PersistenceSchema.defaultProfileId,
    DateTime Function()? nowUtc,
  }) : _nowUtc = nowUtc ?? _defaultNowUtc;

  static DateTime _defaultNowUtc() => DateTime.now().toUtc();

  @override
  Future<Progress?> get(String gameId) async {
    final db = await _database.open();
    final progressRows = await db.query(
      ProgressTable.tableName,
      where:
          '${ProgressTable.colProfileId} = ? AND ${ProgressTable.colGameId} = ?',
      whereArgs: <Object?>[_profileId, gameId],
      limit: 1,
    );
    if (progressRows.isEmpty) {
      return null;
    }

    final levelRows = await db.query(
      LevelRecordsTable.tableName,
      where:
          '${LevelRecordsTable.colProfileId} = ? AND '
          '${LevelRecordsTable.colGameId} = ?',
      whereArgs: <Object?>[_profileId, gameId],
    );
    return _mapper.fromRows(progressRows.first, levelRows);
  }

  @override
  Future<Map<String, Progress>> getAll() async {
    final db = await _database.open();
    final progressRows = await db.query(
      ProgressTable.tableName,
      where: '${ProgressTable.colProfileId} = ?',
      whereArgs: <Object?>[_profileId],
    );
    if (progressRows.isEmpty) {
      return const <String, Progress>{};
    }

    final levelRows = await db.query(
      LevelRecordsTable.tableName,
      where: '${LevelRecordsTable.colProfileId} = ?',
      whereArgs: <Object?>[_profileId],
    );
    return _mapper.fromAllRows(progressRows, levelRows, profileId: _profileId);
  }

  @override
  Future<void> save(Progress progress) async {
    final db = await _database.open();
    final updatedAtMs = _nowUtc().millisecondsSinceEpoch;
    final progressRow = _mapper.toProgressRow(
      progress,
      profileId: _profileId,
      updatedAtMs: updatedAtMs,
    );
    final levelRows = _mapper.toLevelRecordRows(
      progress,
      profileId: _profileId,
    );

    await db.transaction((txn) async {
      // Update-then-insert works on every Android SQLite version (including
      // SQLite 3.22 on API 28-29) and avoids INSERT OR REPLACE triggering
      // ON DELETE CASCADE on child tables.
      final updated = await txn.update(
        ProgressTable.tableName,
        <String, Object?>{
          ProgressTable.colBestScore: progressRow[ProgressTable.colBestScore],
          ProgressTable.colUpdatedAt: progressRow[ProgressTable.colUpdatedAt],
        },
        where:
            '${ProgressTable.colProfileId} = ? AND '
            '${ProgressTable.colGameId} = ?',
        whereArgs: <Object?>[_profileId, progress.gameId],
      );
      if (updated == 0) {
        await txn.insert(ProgressTable.tableName, progressRow);
      }

      await txn.delete(
        LevelRecordsTable.tableName,
        where:
            '${LevelRecordsTable.colProfileId} = ? AND '
            '${LevelRecordsTable.colGameId} = ?',
        whereArgs: <Object?>[_profileId, progress.gameId],
      );

      for (final levelRow in levelRows) {
        await txn.insert(
          LevelRecordsTable.tableName,
          levelRow,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }
}
