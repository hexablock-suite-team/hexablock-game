import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:test/test.dart';

import '../../_support/fakes/fake_auth_api_client.dart';
import '../../_support/fakes/fake_auth_session_repository.dart';
import '../../_support/fakes/fake_profile_progress_store.dart';

void main() {
  final fixedNow = DateTime.utc(2026, 12, 8, 12, 0, 0);

  const aliceSession = AuthSession(
    accessToken: 'jwt-alice-123',
    account: Account(
      id: 'acc_alice',
      username: 'AliceHex',
      email: 'alice@example.com',
    ),
  );

  const bobSession = AuthSession(
    accessToken: 'jwt-bob-456',
    account: Account(
      id: 'acc_bob',
      username: 'BobHex',
      email: 'bob@example.com',
    ),
  );

  const adminSession = AuthSession(
    accessToken: 'jwt-admin-789',
    account: Account(
      id: 'acc_admin',
      username: 'HexAdmin',
      email: 'admin@example.com',
      role: AccountRole.admin,
    ),
  );

  group('LoginUseCase', () {
    test(
      'should_authenticate_persist_session_and_trim_identifier_when_credentials_are_valid',
      () async {
        // Given
        final api = FakeAuthApiClient(nextSession: aliceSession);
        final sessionRepo = FakeAuthSessionRepository();
        final progressStore = FakeProfileProgressStore();
        final useCase = LoginUseCase(
          authApiClient: api,
          authSessionRepository: sessionRepo,
          profileProgressStore: progressStore,
          nowUtc: () => fixedNow,
        );

        // When
        final output = await useCase(
          const LoginInput(
            identifier: '  alice@example.com  ',
            password: 'secret-password',
          ),
        );

        // Then
        expect(output.session, equals(aliceSession));
        expect(output.alreadyAuthenticated, isFalse);
        expect(output.migratedGameCount, equals(0));
        expect(sessionRepo.current, equals(aliceSession));
        expect(api.recordedIdentifiers, equals(<String>['alice@example.com']));
      },
    );

    test(
      'should_merge_guest_progress_monotonically_mark_pending_sync_and_clear_guest_when_signing_in',
      () async {
        // Given — Guest has higher hexa_lines score + hexa_fit level 2; Alice has higher hexa_merge + level 1
        final api = FakeAuthApiClient(nextSession: aliceSession);
        final sessionRepo = FakeAuthSessionRepository();
        final progressStore = FakeProfileProgressStore(
          initialByProfile: <String, Map<String, Progress>>{
            ProfileIds.guest: <String, Progress>{
              'hexa_lines': Progress.highScore('hexa_lines', 2400),
              'hexa_merge': Progress.highScore('hexa_merge', 512),
              'hexa_fit': Progress(
                gameId: 'hexa_fit',
                bestScore: 300,
                levelRecords: const <String, LevelRecord>{
                  'lvl_01': LevelRecord(
                    stars: 2,
                    bestScore: 100,
                    bestMoves: 6,
                    bestElapsed: Duration(seconds: 25),
                  ),
                  'lvl_02': LevelRecord(
                    stars: 3,
                    bestScore: 200,
                    bestMoves: 4,
                    bestElapsed: Duration(seconds: 15),
                  ),
                },
              ),
            },
            'acc_alice': <String, Progress>{
              'hexa_lines': Progress.highScore('hexa_lines', 1500),
              'hexa_merge': Progress.highScore('hexa_merge', 2048),
              'hexa_fit': Progress(
                gameId: 'hexa_fit',
                bestScore: 400,
                levelRecords: const <String, LevelRecord>{
                  'lvl_01': LevelRecord(
                    stars: 3,
                    bestScore: 150,
                    bestMoves: 8,
                    bestElapsed: Duration(seconds: 20),
                  ),
                },
              ),
            },
          },
        );
        final useCase = LoginUseCase(
          authApiClient: api,
          authSessionRepository: sessionRepo,
          profileProgressStore: progressStore,
          nowUtc: () => fixedNow,
        );

        // When
        final output = await useCase(
          const LoginInput(identifier: 'AliceHex', password: 'password123'),
        );

        // Then — Alice receives monotonic merge of all three variants, marked pending_sync
        expect(output.migratedGameCount, equals(3));
        final aliceProgress = progressStore.snapshotForProfile('acc_alice');
        expect(aliceProgress['hexa_lines']!.bestScore, equals(2400));
        expect(aliceProgress['hexa_merge']!.bestScore, equals(2048));
        expect(aliceProgress['hexa_fit']!.bestScore, equals(400));
        expect(
          aliceProgress['hexa_fit']!.levelRecords['lvl_01'],
          equals(
            const LevelRecord(
              stars: 3,
              bestScore: 150,
              bestMoves: 6,
              bestElapsed: Duration(seconds: 20),
            ),
          ),
        );
        expect(
          aliceProgress['hexa_fit']!.levelRecords['lvl_02'],
          equals(
            const LevelRecord(
              stars: 3,
              bestScore: 200,
              bestMoves: 4,
              bestElapsed: Duration(seconds: 15),
            ),
          ),
        );
        expect(
          progressStore.pendingGameIdsForProfile('acc_alice'),
          containsAll(<String>['hexa_lines', 'hexa_merge', 'hexa_fit']),
        );

        // Then — Guest profile progress is cleared immediately (`BR-G5`)
        expect(progressStore.snapshotForProfile(ProfileIds.guest), isEmpty);
        expect(progressStore.clearCount, equals(1));
      },
    );

    test(
      'should_prevent_second_account_from_inheriting_migrated_guest_progress_when_switching_accounts',
      () async {
        // Given — Guest plays and earns 900 points, then Alice signs in
        final api = FakeAuthApiClient(nextSession: aliceSession);
        final sessionRepo = FakeAuthSessionRepository();
        final progressStore = FakeProfileProgressStore(
          initialByProfile: <String, Map<String, Progress>>{
            ProfileIds.guest: <String, Progress>{
              'hexa_lines': Progress.highScore('hexa_lines', 900),
            },
          },
        );
        final useCase = LoginUseCase(
          authApiClient: api,
          authSessionRepository: sessionRepo,
          profileProgressStore: progressStore,
          nowUtc: () => fixedNow,
        );

        await useCase(
          const LoginInput(identifier: 'AliceHex', password: 'password123'),
        );

        // When — Alice signs out and Account B (Bob) signs in on the same device (`AC-013-3`, `BR-G5`)
        await sessionRepo.clear();
        api.nextSession = bobSession;
        final bobOutput = await useCase(
          const LoginInput(identifier: 'BobHex', password: 'password456'),
        );

        // Then — Bob has zero progress copied from Guest or Alice
        expect(bobOutput.session, equals(bobSession));
        expect(bobOutput.migratedGameCount, equals(0));
        expect(progressStore.snapshotForProfile('acc_bob'), isEmpty);
        expect(
          progressStore.snapshotForProfile('acc_alice')['hexa_lines']!.bestScore,
          equals(900),
        );
      },
    );

    test(
      'should_allow_admin_account_to_sign_in_and_preserve_admin_role_when_credentials_are_valid',
      () async {
        // Given
        final api = FakeAuthApiClient(nextSession: adminSession);
        final sessionRepo = FakeAuthSessionRepository();
        final progressStore = FakeProfileProgressStore();
        final useCase = LoginUseCase(
          authApiClient: api,
          authSessionRepository: sessionRepo,
          profileProgressStore: progressStore,
          nowUtc: () => fixedNow,
        );

        // When
        final output = await useCase(
          const LoginInput(
            identifier: 'admin@example.com',
            password: 'admin-password',
          ),
        );

        // Then
        expect(output.session.account.role, equals(AccountRole.admin));
        expect(output.session.account.username, equals('HexAdmin'));
        expect(sessionRepo.current, equals(adminSession));
      },
    );

    test(
      'should_return_existing_session_without_calling_api_when_active_session_already_exists',
      () async {
        // Given — Non-expired session already persisted (`UC-013 A1`)
        final existingSession = aliceSession.copyWith(
          expiresAt: fixedNow.add(const Duration(hours: 2)),
        );
        final api = FakeAuthApiClient(nextSession: bobSession);
        final sessionRepo = FakeAuthSessionRepository(initial: existingSession);
        final progressStore = FakeProfileProgressStore(
          initialByProfile: <String, Map<String, Progress>>{
            ProfileIds.guest: <String, Progress>{
              'hexa_lines': Progress.highScore('hexa_lines', 300),
            },
          },
        );
        final useCase = LoginUseCase(
          authApiClient: api,
          authSessionRepository: sessionRepo,
          profileProgressStore: progressStore,
          nowUtc: () => fixedNow,
        );

        // When
        final output = await useCase(
          const LoginInput(identifier: 'BobHex', password: 'password456'),
        );

        // Then — Returns existing session without duplicating or calling API
        expect(output.alreadyAuthenticated, isTrue);
        expect(output.session, equals(existingSession));
        expect(api.loginCallCount, equals(0));
        expect(sessionRepo.saveCount, equals(0));
        expect(progressStore.clearCount, equals(0));
      },
    );

    test(
      'should_proceed_with_login_when_stored_session_is_already_expired',
      () async {
        // Given — Stored session expired 5 minutes ago
        final expiredSession = aliceSession.copyWith(
          expiresAt: fixedNow.subtract(const Duration(minutes: 5)),
        );
        final api = FakeAuthApiClient(nextSession: bobSession);
        final sessionRepo = FakeAuthSessionRepository(initial: expiredSession);
        final progressStore = FakeProfileProgressStore();
        final useCase = LoginUseCase(
          authApiClient: api,
          authSessionRepository: sessionRepo,
          profileProgressStore: progressStore,
          nowUtc: () => fixedNow,
        );

        // When
        final output = await useCase(
          const LoginInput(identifier: 'BobHex', password: 'password456'),
        );

        // Then
        expect(output.alreadyAuthenticated, isFalse);
        expect(output.session, equals(bobSession));
        expect(sessionRepo.current, equals(bobSession));
        expect(api.loginCallCount, equals(1));
      },
    );

    test(
      'should_reject_blank_identifier_or_password_without_calling_api_when_input_is_invalid',
      () async {
        // Given
        final api = FakeAuthApiClient(nextSession: aliceSession);
        final sessionRepo = FakeAuthSessionRepository();
        final progressStore = FakeProfileProgressStore();
        final useCase = LoginUseCase(
          authApiClient: api,
          authSessionRepository: sessionRepo,
          profileProgressStore: progressStore,
          nowUtc: () => fixedNow,
        );

        // When & Then
        await expectLater(
          () => useCase(const LoginInput(identifier: '   ', password: '   ')),
          throwsA(
            isA<ApiValidationException>().having(
              (e) => e.fieldErrors.keys,
              'fieldErrors keys',
              containsAll(<String>['identifier', 'password']),
            ),
          ),
        );
        expect(api.loginCallCount, equals(0));
        expect(sessionRepo.current, isNull);
      },
    );

    test(
      'should_propagate_invalid_credentials_without_persisting_session_or_touching_guest_when_api_rejects',
      () async {
        // Given
        final api = FakeAuthApiClient(
          loginError: const InvalidCredentialsException(),
        );
        final sessionRepo = FakeAuthSessionRepository();
        final progressStore = FakeProfileProgressStore(
          initialByProfile: <String, Map<String, Progress>>{
            ProfileIds.guest: <String, Progress>{
              'hexa_lines': Progress.highScore('hexa_lines', 777),
            },
          },
        );
        final useCase = LoginUseCase(
          authApiClient: api,
          authSessionRepository: sessionRepo,
          profileProgressStore: progressStore,
          nowUtc: () => fixedNow,
        );

        // When & Then
        await expectLater(
          () => useCase(
            const LoginInput(
              identifier: 'alice@example.com',
              password: 'wrong-password',
            ),
          ),
          throwsA(isA<InvalidCredentialsException>()),
        );
        expect(sessionRepo.current, isNull);
        expect(sessionRepo.saveCount, equals(0));
        expect(
          progressStore
              .snapshotForProfile(ProfileIds.guest)['hexa_lines']!
              .bestScore,
          equals(777),
        );
      },
    );

    test(
      'should_propagate_network_unavailable_and_keep_guest_progress_intact_when_offline',
      () async {
        // Given
        final api = FakeAuthApiClient(
          loginError: const NetworkUnavailableException(),
        );
        final sessionRepo = FakeAuthSessionRepository();
        final progressStore = FakeProfileProgressStore(
          initialByProfile: <String, Map<String, Progress>>{
            ProfileIds.guest: <String, Progress>{
              'hexa_lines': Progress.highScore('hexa_lines', 555),
            },
          },
        );
        final useCase = LoginUseCase(
          authApiClient: api,
          authSessionRepository: sessionRepo,
          profileProgressStore: progressStore,
          nowUtc: () => fixedNow,
        );

        // When & Then
        await expectLater(
          () => useCase(
            const LoginInput(
              identifier: 'alice@example.com',
              password: 'password123',
            ),
          ),
          throwsA(isA<NetworkUnavailableException>()),
        );
        expect(sessionRepo.current, isNull);
        expect(
          progressStore
              .snapshotForProfile(ProfileIds.guest)['hexa_lines']!
              .bestScore,
          equals(555),
        );
      },
    );

    test(
      'should_redact_password_from_login_input_to_string_when_serialized',
      () {
        // Given
        const input = LoginInput(
          identifier: 'alice@example.com',
          password: 'super-secret-password',
        );

        // When
        final rendered = input.toString();

        // Then
        expect(rendered, contains('alice@example.com'));
        expect(rendered, isNot(contains('super-secret-password')));
      },
    );
  });
}
