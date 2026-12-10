import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:test/test.dart';

void main() {
  group('AuthSessionRowMapper', () {
    const mapper = AuthSessionRowMapper();

    test(
      'should_round_trip_player_session_with_expiry_when_mapped_to_sqlite_row',
      () {
        // Given
        final expiresAt = DateTime.utc(2026, 12, 20, 15, 30, 0);
        final session = AuthSession(
          accessToken: 'jwt-player-token',
          account: const Account(
            id: 'acc_1',
            username: 'alice',
            email: 'alice@example.com',
            role: AccountRole.player,
          ),
          expiresAt: expiresAt,
        );

        // When
        final row = mapper.toRow(session);
        final restored = mapper.fromRow(row);

        // Then
        expect(row, <String, Object?>{
          AuthSessionTable.colId: AuthSessionTable.singletonId,
          AuthSessionTable.colAccessToken: 'jwt-player-token',
          AuthSessionTable.colExpiresAtMs: expiresAt.millisecondsSinceEpoch,
          AuthSessionTable.colAccountId: 'acc_1',
          AuthSessionTable.colUsername: 'alice',
          AuthSessionTable.colEmail: 'alice@example.com',
          AuthSessionTable.colRole: 'player',
        });
        expect(restored, equals(session));
      },
    );

    test(
      'should_round_trip_admin_session_without_expiry_when_expires_at_is_null',
      () {
        // Given
        const session = AuthSession(
          accessToken: 'jwt-admin-token',
          account: Account(
            id: 'acc_admin',
            username: 'root_admin',
            email: 'admin@hexablock.dev',
            role: AccountRole.admin,
          ),
        );

        // When
        final row = mapper.toRow(session);
        final restored = mapper.fromRow(row);

        // Then
        expect(row[AuthSessionTable.colExpiresAtMs], isNull);
        expect(row[AuthSessionTable.colRole], equals('admin'));
        expect(restored, equals(session));
        expect(restored.account.role, equals(AccountRole.admin));
        expect(restored.expiresAt, isNull);
      },
    );

    test(
      'should_throw_format_exception_when_required_fields_are_missing_or_blank',
      () {
        // Given
        final missingToken = <String, Object?>{
          AuthSessionTable.colId: AuthSessionTable.singletonId,
          AuthSessionTable.colAccessToken: '   ',
          AuthSessionTable.colExpiresAtMs: null,
          AuthSessionTable.colAccountId: 'acc_1',
          AuthSessionTable.colUsername: 'alice',
          AuthSessionTable.colEmail: 'alice@example.com',
          AuthSessionTable.colRole: 'player',
        };
        final missingUsername = <String, Object?>{
          AuthSessionTable.colId: AuthSessionTable.singletonId,
          AuthSessionTable.colAccessToken: 'jwt',
          AuthSessionTable.colExpiresAtMs: null,
          AuthSessionTable.colAccountId: 'acc_1',
          AuthSessionTable.colUsername: null,
          AuthSessionTable.colEmail: 'alice@example.com',
          AuthSessionTable.colRole: 'player',
        };

        // When / Then
        expect(() => mapper.fromRow(missingToken), throwsFormatException);
        expect(() => mapper.fromRow(missingUsername), throwsFormatException);
      },
    );

    test(
      'should_throw_format_exception_when_role_or_expiry_column_is_corrupt',
      () {
        // Given
        final invalidRole = <String, Object?>{
          AuthSessionTable.colId: AuthSessionTable.singletonId,
          AuthSessionTable.colAccessToken: 'jwt',
          AuthSessionTable.colExpiresAtMs: null,
          AuthSessionTable.colAccountId: 'acc_1',
          AuthSessionTable.colUsername: 'alice',
          AuthSessionTable.colEmail: 'alice@example.com',
          AuthSessionTable.colRole: 'super_moderator',
        };
        final invalidExpiry = <String, Object?>{
          AuthSessionTable.colId: AuthSessionTable.singletonId,
          AuthSessionTable.colAccessToken: 'jwt',
          AuthSessionTable.colExpiresAtMs: 'not-a-timestamp',
          AuthSessionTable.colAccountId: 'acc_1',
          AuthSessionTable.colUsername: 'alice',
          AuthSessionTable.colEmail: 'alice@example.com',
          AuthSessionTable.colRole: 'player',
        };

        // When / Then
        expect(() => mapper.fromRow(invalidRole), throwsFormatException);
        expect(() => mapper.fromRow(invalidExpiry), throwsFormatException);
      },
    );
  });
}
