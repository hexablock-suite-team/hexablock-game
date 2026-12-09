import 'package:hexa/application/application.dart';
import 'package:test/test.dart';

void main() {
  group('Account and AuthSession', () {
    test('should_support_value_equality_and_copy_with_when_creating_account', () {
      // Given
      const account = Account(
        id: 'acc_1',
        username: 'alice',
        email: 'alice@example.com',
        role: AccountRole.player,
      );

      // When
      final admin = account.copyWith(role: AccountRole.admin);
      const identicalCopy = Account(
        id: 'acc_1',
        username: 'alice',
        email: 'alice@example.com',
      );

      // Then
      expect(account, equals(identicalCopy));
      expect(account.hashCode, equals(identicalCopy.hashCode));
      expect(admin.role, equals(AccountRole.admin));
      expect(admin, isNot(equals(account)));
    });

    test(
      'should_detect_expiration_at_or_after_expiry_timestamp_when_checking_auth_session',
      () {
        // Given
        final expiresAt = DateTime.utc(2026, 12, 10, 12, 0, 0);
        final session = AuthSession(
          accessToken: 'secret-jwt-token',
          account: const Account(
            id: 'acc_1',
            username: 'alice',
            email: 'alice@example.com',
          ),
          expiresAt: expiresAt,
        );
        final neverExpires = AuthSession(
          accessToken: 'secret-jwt-token',
          account: session.account,
        );

        // When
        final beforeExpiry = session.isExpiredAt(
          DateTime.utc(2026, 12, 10, 11, 59, 59),
        );
        final atExpiry = session.isExpiredAt(expiresAt);
        final afterExpiry = session.isExpiredAt(
          DateTime.utc(2026, 12, 10, 12, 0, 1),
        );
        final withoutExpiry = neverExpires.isExpiredAt(
          DateTime.utc(2099, 1, 1),
        );

        // Then
        expect(beforeExpiry, isFalse);
        expect(atExpiry, isTrue);
        expect(afterExpiry, isTrue);
        expect(withoutExpiry, isFalse);
      },
    );

    test(
      'should_redact_access_token_in_to_string_when_formatting_auth_session',
      () {
        // Given
        const session = AuthSession(
          accessToken: 'super-secret-jwt-value',
          account: Account(
            id: 'acc_1',
            username: 'alice',
            email: 'alice@example.com',
          ),
        );

        // When
        final rendered = session.toString();

        // Then
        expect(rendered, isNot(contains('super-secret-jwt-value')));
        expect(rendered, contains('alice'));
      },
    );
  });

  group('CredentialValidator', () {
    test('should_reject_blank_username_and_accept_non_empty_when_validating', () {
      // Given / When / Then
      expect(
        CredentialValidator.validateUsername(''),
        equals(UsernameValidationError.empty),
      );
      expect(
        CredentialValidator.validateUsername('   '),
        equals(UsernameValidationError.empty),
      );
      expect(CredentialValidator.validateUsername('alice'), isNull);
    });

    test(
      'should_validate_email_presence_and_format_when_validating_registration_email',
      () {
        // Given / When / Then
        expect(
          CredentialValidator.validateEmail(''),
          equals(EmailValidationError.empty),
        );
        expect(
          CredentialValidator.validateEmail('   '),
          equals(EmailValidationError.empty),
        );
        expect(
          CredentialValidator.validateEmail('not-an-email'),
          equals(EmailValidationError.invalidFormat),
        );
        expect(
          CredentialValidator.validateEmail('missing@domain'),
          equals(EmailValidationError.invalidFormat),
        );
        expect(
          CredentialValidator.validateEmail('spaces in@example.com'),
          equals(EmailValidationError.invalidFormat),
        );
        expect(CredentialValidator.validateEmail('alice@example.com'), isNull);
        expect(
          CredentialValidator.validateEmail(' alice.dev+1@sub.example.org '),
          isNull,
        );
      },
    );

    test(
      'should_require_minimum_eight_characters_when_validating_register_password',
      () {
        // Given / When / Then
        expect(
          CredentialValidator.validateRegisterPassword(''),
          equals(PasswordValidationError.empty),
        );
        expect(
          CredentialValidator.validateRegisterPassword('        '),
          equals(PasswordValidationError.empty),
        );
        expect(
          CredentialValidator.validateRegisterPassword('1234567'),
          equals(PasswordValidationError.tooShort),
        );
        expect(
          CredentialValidator.validateRegisterPassword('12345678'),
          isNull,
        );
      },
    );

    test(
      'should_require_non_blank_identifier_and_password_when_validating_login_credentials',
      () {
        // Given / When / Then
        expect(
          CredentialValidator.validateIdentifier(''),
          equals(IdentifierValidationError.empty),
        );
        expect(
          CredentialValidator.validateIdentifier('   '),
          equals(IdentifierValidationError.empty),
        );
        expect(CredentialValidator.validateIdentifier('alice'), isNull);
        expect(
          CredentialValidator.validateLoginPassword(''),
          equals(PasswordValidationError.empty),
        );
        expect(
          CredentialValidator.validateLoginPassword('   '),
          equals(PasswordValidationError.empty),
        );
        expect(CredentialValidator.validateLoginPassword('pass'), isNull);
      },
    );
  });

  group('AuthSyncException hierarchy', () {
    test('should_expose_typed_auth_and_sync_exceptions_when_instantiated', () {
      // Given / When
      const invalidCreds = InvalidCredentialsException();
      const duplicate = DuplicateAccountException(field: 'email');
      const expired = SessionExpiredException();
      const offline = NetworkUnavailableException();
      const validation = ApiValidationException(
        message: 'Invalid payload',
        fieldErrors: <String, String>{'gameId': 'required'},
      );

      // Then
      expect(invalidCreds, isA<AuthSyncException>());
      expect(duplicate, isA<AuthSyncException>());
      expect(duplicate.field, equals('email'));
      expect(expired, isA<AuthSyncException>());
      expect(offline, isA<AuthSyncException>());
      expect(validation, isA<AuthSyncException>());
      expect(validation.fieldErrors['gameId'], equals('required'));
    });
  });
}
