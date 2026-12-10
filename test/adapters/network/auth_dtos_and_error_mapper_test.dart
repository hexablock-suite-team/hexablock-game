import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:test/test.dart';

void main() {
  group('Auth network DTOs and error mapper', () {
    test(
      'should_serialize_login_request_dto_and_redact_password_when_converted_to_json_and_string',
      () {
        // Given
        const dto = LoginRequestDto(
          identifier: 'alice@example.com',
          password: 'my-secret-password',
        );

        // When
        final json = dto.toJson();
        final rendered = dto.toString();

        // Then
        expect(
          json,
          equals(<String, Object?>{
            'identifier': 'alice@example.com',
            'password': 'my-secret-password',
          }),
        );
        expect(rendered, contains('alice@example.com'));
        expect(rendered, isNot(contains('my-secret-password')));
      },
    );

    test(
      'should_serialize_register_request_dto_and_redact_password_when_converted_to_json_and_string',
      () {
        // Given
        const dto = RegisterRequestDto(
          username: 'AliceHex',
          email: 'alice@example.com',
          password: 'my-secret-password',
        );

        // When
        final json = dto.toJson();
        final rendered = dto.toString();

        // Then
        expect(
          json,
          equals(<String, Object?>{
            'username': 'AliceHex',
            'email': 'alice@example.com',
            'password': 'my-secret-password',
          }),
        );
        expect(rendered, contains('AliceHex'));
        expect(rendered, contains('alice@example.com'));
        expect(rendered, isNot(contains('my-secret-password')));
      },
    );

    test(
      'should_round_trip_account_dto_for_player_and_admin_roles_when_case_varies',
      () {
        // Given
        final playerDto = AccountDto.fromJson(const <String, Object?>{
          'id': 'acc_1',
          'username': 'AliceHex',
          'email': 'alice@example.com',
          'role': 'PLAYER',
        });
        final adminDto = AccountDto.fromJson(const <String, Object?>{
          'id': 'acc_2',
          'username': 'HexAdmin',
          'email': 'admin@example.com',
          'role': 'admin',
        });

        // When
        final player = playerDto.toApplication();
        final admin = adminDto.toApplication();

        // Then
        expect(
          player,
          equals(
            const Account(
              id: 'acc_1',
              username: 'AliceHex',
              email: 'alice@example.com',
              role: AccountRole.player,
            ),
          ),
        );
        expect(
          admin,
          equals(
            const Account(
              id: 'acc_2',
              username: 'HexAdmin',
              email: 'admin@example.com',
              role: AccountRole.admin,
            ),
          ),
        );
        expect(
          AccountDto.fromApplication(admin).toJson(),
          equals(const <String, Object?>{
            'id': 'acc_2',
            'username': 'HexAdmin',
            'email': 'admin@example.com',
            'role': 'admin',
          }),
        );
      },
    );

    test(
      'should_throw_format_exception_when_account_dto_has_missing_fields_or_unknown_role',
      () {
        // Given & When & Then
        expect(
          () => AccountDto.fromJson(const <String, Object?>{
            'id': '',
            'username': 'Alice',
            'email': 'alice@example.com',
            'role': 'player',
          }),
          throwsA(isA<FormatException>()),
        );
        expect(
          () => AccountDto.fromJson(const <String, Object?>{
            'id': 'acc_1',
            'username': 'Alice',
            'email': 'alice@example.com',
            'role': 'superuser',
          }),
          throwsA(isA<FormatException>()),
        );
      },
    );

    test(
      'should_parse_auth_response_dto_with_optional_expires_at_and_redact_token_when_valid',
      () {
        // Given
        final withExpiry = AuthResponseDto.fromJson(const <String, Object?>{
          'accessToken': 'jwt-secret-token',
          'expiresAt': '2026-12-09T12:00:00.000Z',
          'account': <String, Object?>{
            'id': 'acc_1',
            'username': 'AliceHex',
            'email': 'alice@example.com',
            'role': 'PLAYER',
          },
        });
        final withoutExpiry = AuthResponseDto.fromJson(const <String, Object?>{
          'accessToken': 'jwt-no-expiry',
          'account': <String, Object?>{
            'id': 'acc_2',
            'username': 'HexAdmin',
            'email': 'admin@example.com',
            'role': 'ADMIN',
          },
        });

        // When
        final sessionA = withExpiry.toApplication();
        final sessionB = withoutExpiry.toApplication();

        // Then
        expect(sessionA.accessToken, equals('jwt-secret-token'));
        expect(
          sessionA.expiresAt,
          equals(DateTime.utc(2026, 12, 9, 12, 0, 0)),
        );
        expect(sessionB.expiresAt, isNull);
        expect(sessionB.account.role, equals(AccountRole.admin));
        expect(withExpiry.toString(), isNot(contains('jwt-secret-token')));
      },
    );

    test(
      'should_throw_format_exception_when_auth_response_dto_has_invalid_token_or_expiry',
      () {
        // Given & When & Then
        expect(
          () => AuthResponseDto.fromJson(const <String, Object?>{
            'accessToken': '   ',
            'account': <String, Object?>{
              'id': 'acc_1',
              'username': 'Alice',
              'email': 'alice@example.com',
              'role': 'player',
            },
          }),
          throwsA(isA<FormatException>()),
        );
        expect(
          () => AuthResponseDto.fromJson(const <String, Object?>{
            'accessToken': 'jwt-1',
            'expiresAt': 'not-a-timestamp',
            'account': <String, Object?>{
              'id': 'acc_1',
              'username': 'Alice',
              'email': 'alice@example.com',
              'role': 'player',
            },
          }),
          throwsA(isA<FormatException>()),
        );
      },
    );

    test(
      'should_map_error_envelopes_for_401_400_409_5xx_and_non_json_when_mapping_auth_errors',
      () {
        // Given & When
        final err401 = AuthApiErrorMapper.mapAuthError(
          statusCode: 401,
          body: '{"statusCode":401,"message":"User not found"}',
        );
        final err400 = AuthApiErrorMapper.mapAuthError(
          statusCode: 400,
          body:
              '{"statusCode":400,"message":["identifier empty"],"fieldErrors":{"identifier":"required"}}',
        );
        final err409 = AuthApiErrorMapper.mapAuthError(
          statusCode: 409,
          body:
              '{"statusCode":409,"message":"Duplicate email","field":"email"}',
        );
        final err503 = AuthApiErrorMapper.mapAuthError(
          statusCode: 503,
          body: '<html>503 Service Unavailable</html>',
        );

        // Then — 401 uses generic non-enumerating InvalidCredentialsException (`BR-013-3`)
        expect(err401, isA<InvalidCredentialsException>());
        expect(err401.message, isNot(contains('User not found')));

        expect(err400, isA<ApiValidationException>());
        expect(
          (err400 as ApiValidationException).fieldErrors['identifier'],
          equals('required'),
        );

        expect(err409, isA<DuplicateAccountException>());
        expect((err409 as DuplicateAccountException).field, equals('email'));

        expect(err503, isA<NetworkUnavailableException>());
      },
    );
  });
}
