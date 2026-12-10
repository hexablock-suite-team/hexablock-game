import 'package:hexa/application/application.dart';

import 'persistence_schema.dart';

/// Maps between application [AuthSession] values and single-row SQLite maps for
/// the `auth_session` table (`ADR-0012`, `UC-015`).
///
/// Throws [FormatException] when decoding missing, blank, or type-corrupted
/// columns so storage adapters can self-heal cleanly back to Guest mode.
final class AuthSessionRowMapper {
  const AuthSessionRowMapper();

  /// Encodes [session] into a single-row map for `auth_session`.
  Map<String, Object?> toRow(AuthSession session) {
    return <String, Object?>{
      AuthSessionTable.colId: AuthSessionTable.singletonId,
      AuthSessionTable.colAccessToken: session.accessToken,
      AuthSessionTable.colExpiresAtMs:
          session.expiresAt?.toUtc().millisecondsSinceEpoch,
      AuthSessionTable.colAccountId: session.account.id,
      AuthSessionTable.colUsername: session.account.username,
      AuthSessionTable.colEmail: session.account.email,
      AuthSessionTable.colRole: session.account.role.name,
    };
  }

  /// Decodes an `auth_session` row into an [AuthSession].
  ///
  /// Throws [FormatException] if any required column is missing, blank, or
  /// malformed.
  AuthSession fromRow(Map<String, Object?> row) {
    final accessToken = _requireNonEmptyString(
      row,
      AuthSessionTable.colAccessToken,
    );
    final accountId = _requireNonEmptyString(
      row,
      AuthSessionTable.colAccountId,
    );
    final username = _requireNonEmptyString(
      row,
      AuthSessionTable.colUsername,
    );
    final email = _requireNonEmptyString(row, AuthSessionTable.colEmail);
    final roleRaw = _requireNonEmptyString(row, AuthSessionTable.colRole);
    final role = _parseRole(roleRaw);
    final expiresAt = _parseOptionalUtcTimestamp(
      row[AuthSessionTable.colExpiresAtMs],
    );

    return AuthSession(
      accessToken: accessToken,
      expiresAt: expiresAt,
      account: Account(
        id: accountId,
        username: username,
        email: email,
        role: role,
      ),
    );
  }

  String _requireNonEmptyString(Map<String, Object?> row, String column) {
    final raw = row[column];
    if (raw is! String || raw.trim().isEmpty) {
      throw FormatException('Missing or invalid auth_session column: $column');
    }
    return raw;
  }

  AccountRole _parseRole(String raw) {
    for (final role in AccountRole.values) {
      if (role.name == raw) {
        return role;
      }
    }
    throw FormatException('Unrecognized auth_session role: $raw');
  }

  DateTime? _parseOptionalUtcTimestamp(Object? raw) {
    if (raw == null) {
      return null;
    }
    if (raw is int) {
      return DateTime.fromMillisecondsSinceEpoch(raw, isUtc: true);
    }
    throw FormatException(
      'Invalid auth_session expires_at_ms value: $raw',
    );
  }
}
