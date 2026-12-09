import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';

import 'app_database.dart';

/// Thin SQLite implementation of [IAuthSessionRepository] backed by
/// [AppDatabase] and [AuthSessionRowMapper] (`ADR-0009`, `ADR-0012`, `UC-015`).
///
/// Corrupt or unreadable rows self-heal automatically during [load] by deleting
/// the row and returning `null`.
final class SqliteAuthSessionRepository implements IAuthSessionRepository {
  final AppDatabase _database;
  final AuthSessionRowMapper _mapper;

  SqliteAuthSessionRepository({
    required this._database,
    this._mapper = const AuthSessionRowMapper(),
  });

  @override
  Future<AuthSession?> load() async {
    final db = await _database.open();
    final rows = await db.query(
      AuthSessionTable.tableName,
      where: '${AuthSessionTable.colId} = ?',
      whereArgs: const <Object?>[AuthSessionTable.singletonId],
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }
    try {
      return _mapper.fromRow(rows.first);
    } on FormatException {
      await clear();
      return null;
    }
  }

  @override
  Future<void> save(AuthSession session) async {
    final db = await _database.open();
    final row = _mapper.toRow(session);

    await db.transaction((txn) async {
      final updated = await txn.update(
        AuthSessionTable.tableName,
        <String, Object?>{
          AuthSessionTable.colAccessToken: row[AuthSessionTable.colAccessToken],
          AuthSessionTable.colExpiresAtMs: row[AuthSessionTable.colExpiresAtMs],
          AuthSessionTable.colAccountId: row[AuthSessionTable.colAccountId],
          AuthSessionTable.colUsername: row[AuthSessionTable.colUsername],
          AuthSessionTable.colEmail: row[AuthSessionTable.colEmail],
          AuthSessionTable.colRole: row[AuthSessionTable.colRole],
        },
        where: '${AuthSessionTable.colId} = ?',
        whereArgs: const <Object?>[AuthSessionTable.singletonId],
      );
      if (updated == 0) {
        await txn.insert(AuthSessionTable.tableName, row);
      }
    });
  }

  @override
  Future<void> clear() async {
    final db = await _database.open();
    await db.delete(AuthSessionTable.tableName);
  }
}
