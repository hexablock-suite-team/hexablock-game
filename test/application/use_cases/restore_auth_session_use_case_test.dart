import 'package:hexa/application/application.dart';
import 'package:test/test.dart';

import '../../_support/fakes/fake_auth_session_repository.dart';

void main() {
  group('RestoreAuthSessionUseCase', () {
    final fixedNow = DateTime.utc(2026, 12, 10, 12, 0, 0);
    const sampleAccount = Account(
      id: 'acc_42',
      username: 'alice',
      email: 'alice@example.com',
      role: AccountRole.player,
    );

    test(
      'should_return_null_session_and_no_errors_when_no_session_is_persisted',
      () async {
        // Given
        final repo = FakeAuthSessionRepository();
        final useCase = RestoreAuthSessionUseCase(
          authSessionRepository: repo,
          nowUtc: () => fixedNow,
        );

        // When
        final output = await useCase(const NoParams());

        // Then
        expect(output.session, isNull);
        expect(output.sessionExpired, isFalse);
        expect(output.loadFailed, isFalse);
        expect(repo.clearCount, equals(0));
      },
    );

    test(
      'should_restore_valid_persisted_session_when_token_is_not_expired',
      () async {
        // Given
        final persisted = AuthSession(
          accessToken: 'jwt-valid',
          account: sampleAccount,
          expiresAt: fixedNow.add(const Duration(hours: 2)),
        );
        final repo = FakeAuthSessionRepository(initial: persisted);
        final useCase = RestoreAuthSessionUseCase(
          authSessionRepository: repo,
          nowUtc: () => fixedNow,
        );

        // When
        final output = await useCase(const NoParams());

        // Then
        expect(output.session, equals(persisted));
        expect(output.sessionExpired, isFalse);
        expect(output.loadFailed, isFalse);
        expect(repo.clearCount, equals(0));
      },
    );

    test(
      'should_clear_session_and_flag_expired_when_persisted_session_is_past_expiry',
      () async {
        // Given
        final expiredSession = AuthSession(
          accessToken: 'jwt-old',
          account: sampleAccount,
          expiresAt: fixedNow.subtract(const Duration(minutes: 1)),
        );
        final repo = FakeAuthSessionRepository(initial: expiredSession);
        final useCase = RestoreAuthSessionUseCase(
          authSessionRepository: repo,
          nowUtc: () => fixedNow,
        );

        // When
        final output = await useCase(const NoParams());

        // Then
        expect(output.session, isNull);
        expect(output.sessionExpired, isTrue);
        expect(output.loadFailed, isFalse);
        expect(repo.current, isNull);
        expect(repo.clearCount, equals(1));
      },
    );

    test(
      'should_self_heal_to_guest_and_clear_corrupt_storage_when_load_throws',
      () async {
        // Given
        final repo = FakeAuthSessionRepository(
          initial: const AuthSession(
            accessToken: 'corrupt',
            account: sampleAccount,
          ),
          loadError: const FormatException('corrupt auth_session row'),
        );
        final useCase = RestoreAuthSessionUseCase(
          authSessionRepository: repo,
          nowUtc: () => fixedNow,
        );

        // When
        final output = await useCase(const NoParams());

        // Then
        expect(output.session, isNull);
        expect(output.sessionExpired, isFalse);
        expect(output.loadFailed, isTrue);
        expect(repo.current, isNull);
        expect(repo.clearCount, equals(1));
      },
    );

    test(
      'should_not_throw_when_both_load_and_cleanup_clear_fail',
      () async {
        // Given
        final repo = FakeAuthSessionRepository(
          loadError: StateError('db locked'),
          clearError: StateError('disk read-only'),
        );
        final useCase = RestoreAuthSessionUseCase(
          authSessionRepository: repo,
          nowUtc: () => fixedNow,
        );

        // When
        final output = await useCase(const NoParams());

        // Then
        expect(output.session, isNull);
        expect(output.loadFailed, isTrue);
      },
    );
  });
}
