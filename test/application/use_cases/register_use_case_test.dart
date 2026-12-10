import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:test/test.dart';

import '../../_support/fakes/fake_auth_api_client.dart';
import '../../_support/fakes/fake_auth_session_repository.dart';
import '../../_support/fakes/fake_profile_progress_store.dart';

void main() {
  const newPlayerSession = AuthSession(
    accessToken: 'jwt-nova-001',
    account: Account(
      id: 'acc_nova',
      username: 'NovaHex',
      email: 'nova@example.com',
    ),
  );

  group('RegisterUseCase', () {
    test(
      'should_register_persist_session_migrate_guest_progress_monotonically_and_clear_guest_when_valid',
      () async {
        // Given — Guest has earned Hexa Lines high score and Hexa Fit level progress
        final api = FakeAuthApiClient(nextSession: newPlayerSession);
        final sessionRepo = FakeAuthSessionRepository();
        final progressStore = FakeProfileProgressStore(
          initialByProfile: <String, Map<String, Progress>>{
            ProfileIds.guest: <String, Progress>{
              'hexa_lines': Progress.highScore('hexa_lines', 2400),
              'hexa_fit': Progress(
                gameId: 'hexa_fit',
                bestScore: 950,
                levelRecords: const <String, LevelRecord>{
                  'level_01': LevelRecord(
                    stars: 3,
                    bestScore: 950,
                    bestMoves: 5,
                    bestElapsed: Duration(seconds: 28),
                  ),
                },
              ),
            },
          },
        );
        final useCase = RegisterUseCase(
          authApiClient: api,
          authSessionRepository: sessionRepo,
          profileProgressStore: progressStore,
        );

        // When
        final output = await useCase(
          const RegisterInput(
            username: '  NovaHex  ',
            email: '  nova@example.com  ',
            password: '  secret12  ',
          ),
        );

        // Then — API receives trimmed username/email and verbatim password
        expect(api.registerCallCount, equals(1));
        expect(api.recordedRegisterUsernames, equals(<String>['NovaHex']));
        expect(
          api.recordedRegisterEmails,
          equals(<String>['nova@example.com']),
        );
        expect(
          api.recordedRegisterPasswords,
          equals(<String>['  secret12  ']),
        );

        // Then — AuthSession persisted automatically
        expect(output.session, equals(newPlayerSession));
        expect(output.migratedGameCount, equals(2));
        expect(output.migratedGuestProgress, isTrue);
        expect(await sessionRepo.load(), equals(newPlayerSession));

        // Then — Guest progress migrated to new Account profile with pendingSync = true
        final accountProgress = await progressStore.getAllForProfile('acc_nova');
        expect(accountProgress['hexa_lines']?.bestScore, equals(2400));
        expect(
          accountProgress['hexa_fit']?.levelRecords['level_01']?.stars,
          equals(3),
        );
        final pending = await progressStore.getPendingSync('acc_nova');
        expect(pending.keys, containsAll(<String>['hexa_lines', 'hexa_fit']));

        // Then — Guest profile is cleared immediately (`BR-G5`)
        expect(await progressStore.getAllForProfile(ProfileIds.guest), isEmpty);
      },
    );

    test(
      'should_register_cleanly_with_zero_migrated_games_when_guest_has_no_progress',
      () async {
        // Given
        final api = FakeAuthApiClient(nextSession: newPlayerSession);
        final sessionRepo = FakeAuthSessionRepository();
        final progressStore = FakeProfileProgressStore();
        final useCase = RegisterUseCase(
          authApiClient: api,
          authSessionRepository: sessionRepo,
          profileProgressStore: progressStore,
        );

        // When
        final output = await useCase(
          const RegisterInput(
            username: 'NovaHex',
            email: 'nova@example.com',
            password: 'password123',
          ),
        );

        // Then
        expect(output.session, equals(newPlayerSession));
        expect(output.migratedGameCount, equals(0));
        expect(output.migratedGuestProgress, isFalse);
        expect(await sessionRepo.load(), equals(newPlayerSession));
      },
    );

    test(
      'should_reject_invalid_fields_without_calling_api_when_username_email_or_password_is_invalid',
      () async {
        // Given
        final api = FakeAuthApiClient(nextSession: newPlayerSession);
        final sessionRepo = FakeAuthSessionRepository();
        final progressStore = FakeProfileProgressStore(
          initialByProfile: <String, Map<String, Progress>>{
            ProfileIds.guest: <String, Progress>{
              'hexa_lines': Progress.highScore('hexa_lines', 500),
            },
          },
        );
        final useCase = RegisterUseCase(
          authApiClient: api,
          authSessionRepository: sessionRepo,
          profileProgressStore: progressStore,
        );

        // When & Then — All three invalid
        await expectLater(
          () => useCase(
            const RegisterInput(
              username: '   ',
              email: 'not-an-email',
              password: 'short',
            ),
          ),
          throwsA(
            isA<ApiValidationException>()
                .having((e) => e.fieldErrors['username'], 'username', 'empty')
                .having(
                  (e) => e.fieldErrors['email'],
                  'email',
                  'invalidFormat',
                )
                .having((e) => e.fieldErrors['password'], 'password', 'tooShort'),
          ),
        );

        // When & Then — Empty email and empty password
        await expectLater(
          () => useCase(
            const RegisterInput(
              username: 'NovaHex',
              email: '',
              password: '',
            ),
          ),
          throwsA(
            isA<ApiValidationException>()
                .having((e) => e.fieldErrors['username'], 'username', isNull)
                .having((e) => e.fieldErrors['email'], 'email', 'empty')
                .having((e) => e.fieldErrors['password'], 'password', 'empty'),
          ),
        );

        // Then — Zero API calls, no session persisted, guest progress intact
        expect(api.registerCallCount, equals(0));
        expect(await sessionRepo.load(), isNull);
        expect(
          (await progressStore.getAllForProfile(
            ProfileIds.guest,
          ))['hexa_lines']?.bestScore,
          equals(500),
        );
      },
    );

    test(
      'should_propagate_duplicate_account_without_persisting_session_or_clearing_guest_when_api_returns_409',
      () async {
        // Given
        final api = FakeAuthApiClient(
          registerError: const DuplicateAccountException(
            field: 'email',
            message: 'Email already registered',
          ),
        );
        final sessionRepo = FakeAuthSessionRepository();
        final progressStore = FakeProfileProgressStore(
          initialByProfile: <String, Map<String, Progress>>{
            ProfileIds.guest: <String, Progress>{
              'hexa_lines': Progress.highScore('hexa_lines', 750),
            },
          },
        );
        final useCase = RegisterUseCase(
          authApiClient: api,
          authSessionRepository: sessionRepo,
          profileProgressStore: progressStore,
        );

        // When & Then
        await expectLater(
          () => useCase(
            const RegisterInput(
              username: 'NovaHex',
              email: 'alice@example.com',
              password: 'password123',
            ),
          ),
          throwsA(
            isA<DuplicateAccountException>().having(
              (e) => e.field,
              'field',
              equals('email'),
            ),
          ),
        );
        expect(await sessionRepo.load(), isNull);
        expect(
          (await progressStore.getAllForProfile(
            ProfileIds.guest,
          ))['hexa_lines']?.bestScore,
          equals(750),
        );
      },
    );

    test(
      'should_propagate_network_unavailable_and_preserve_guest_progress_when_offline',
      () async {
        // Given
        final api = FakeAuthApiClient(
          registerError: const NetworkUnavailableException(),
        );
        final sessionRepo = FakeAuthSessionRepository();
        final progressStore = FakeProfileProgressStore(
          initialByProfile: <String, Map<String, Progress>>{
            ProfileIds.guest: <String, Progress>{
              'hexa_merge': Progress.highScore('hexa_merge', 1024),
            },
          },
        );
        final useCase = RegisterUseCase(
          authApiClient: api,
          authSessionRepository: sessionRepo,
          profileProgressStore: progressStore,
        );

        // When & Then
        await expectLater(
          () => useCase(
            const RegisterInput(
              username: 'NovaHex',
              email: 'nova@example.com',
              password: 'password123',
            ),
          ),
          throwsA(isA<NetworkUnavailableException>()),
        );
        expect(await sessionRepo.load(), isNull);
        expect(
          (await progressStore.getAllForProfile(
            ProfileIds.guest,
          ))['hexa_merge']?.bestScore,
          equals(1024),
        );
      },
    );

    test(
      'should_redact_plaintext_password_when_register_input_is_formatted_as_string',
      () {
        // Given
        const input = RegisterInput(
          username: 'NovaHex',
          email: 'nova@example.com',
          password: 'super-secret-password',
        );

        // When
        final rendered = input.toString();

        // Then
        expect(rendered, contains('NovaHex'));
        expect(rendered, contains('nova@example.com'));
        expect(rendered, isNot(contains('super-secret-password')));
      },
    );
  });
}
