import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';

import 'app_database.dart';

/// Thin SQLite implementation of [IPreferencesRepository] backed by
/// [AppDatabase] and [PreferencesRowMapper] (`C-002`, `UC-015`, `UC-018`,
/// `ADR-0009`, `ADR-0010`).
final class SqlitePreferencesRepository implements IPreferencesRepository {
  final AppDatabase _database;
  final PreferencesRowMapper _mapper;

  SqlitePreferencesRepository({
    required this._database,
    this._mapper = const PreferencesRowMapper(),
  });

  @override
  Future<AppPreferences> load() async {
    final db = await _database.open();
    final rows = await db.query(AppPreferencesTable.tableName);
    return _mapper.fromRows(rows);
  }

  @override
  Future<void> save(AppPreferences preferences) async {
    final db = await _database.open();
    final rows = _mapper.toRows(preferences);

    await db.transaction((txn) async {
      // Transactional update-then-insert avoids ON CONFLICT DO UPDATE for broad
      // Android SQLite compatibility (ADR-0009).
      for (final row in rows) {
        final key = row[AppPreferencesTable.colKey] as String;
        final updated = await txn.update(
          AppPreferencesTable.tableName,
          <String, Object?>{
            AppPreferencesTable.colValue: row[AppPreferencesTable.colValue],
          },
          where: '${AppPreferencesTable.colKey} = ?',
          whereArgs: <Object?>[key],
        );
        if (updated == 0) {
          await txn.insert(AppPreferencesTable.tableName, row);
        }
      }
    });
  }
}
