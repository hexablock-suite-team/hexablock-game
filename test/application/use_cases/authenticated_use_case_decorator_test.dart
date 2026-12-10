import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:test/test.dart';

import '../../_support/fakes/fake_auth_session_repository.dart';
import '../../_support/fakes/fake_profile_progress_store.dart';
import '../../_support/fakes/fake_progress_sync_api_client.dart';

final class _StubUseCase implements IUseCase<String, String> {
  final Future<String> Function(String input) _handler;
  int callCount = 0;

  _StubUseCase(this._handler);

  @override
  Future<String> call(String input) {
    callCount += 1;
    return _handler(input);
  }
}

void main() {
  final fixedNow = DateTime.utc(2026, 12, 10, 12, 0, 0);
  const aliceAccount = Account(
    id: 'acc_alice',
    username: 'AliceHex',
    email: 'alice@example.com',
  );

  group('AuthenticatedUseCaseDecorator', () {
    test(
      'should_delegate_to_wrapped_use_case_when_auth_session_is_valid_and_unexpired',
      () async {
        // Given
        final sessionRepo = FakeAuthSessionRepository(
          initial: AuthSession(
            accessToken: 'jwt-valid',
            account: aliceAccount,
            expiresAt: fixedNow.add(const Duration(hours: 2)),
          ),
        );
        final inner = _StubUseCase((input) async => 'ok:$input');
        var expiredNotified = 0;
        final decorated = AuthenticatedUseCaseDecorator<String, String>(
          inner: inner,
          authSessionRepository: sessionRepo,
          onSessionExpired: () => expiredNotified += 1,
          nowUtc: () => fixedNow,
        );

        // When
        final result = await decorated('payload');

        // Then
        expect(result, equals('ok:payload'));
        expect(inner.callCount, equals(1));
        expect(sessionRepo.clearCount, equals(0));
        expect(expiredNotified, equals(0));
      },
    );

    test(
      'should_clear_session_notify_expiry_and_throw_when_auth_session_is_missing',
      () async {
        // Given
        final sessionRepo = FakeAuthSessionRepository();
        final inner = _StubUseCase((input) async => 'unexpected');
        var expiredNotified = 0;
        final decorated = AuthenticatedUseCaseDecorator<String, String>(
          inner: inner,
          authSessionRepository: sessionRepo,
          onSessionExpired: () => expiredNotified += 1,
          nowUtc: () => fixedNow,
        );

        // When & Then
        await expectLater(
          () => decorated('payload'),
          throwsA(isA<SessionExpiredException>()),
        );
        expect(inner.callCount, equals(0));
        expect(sessionRepo.clearCount, equals(1));
        expect(expiredNotified, equals(1));
      },
    );

    test(
      'should_clear_session_notify_expiry_and_skip_inner_when_auth_session_is_locally_expired',
      () async {
        // Given
        final sessionRepo = FakeAuthSessionRepository(
          initial: AuthSession(
            accessToken: 'jwt-expired',
            account: aliceAccount,
            expiresAt: fixedNow.subtract(const Duration(minutes: 1)),
          ),
        );
        final inner = _StubUseCase((input) async => 'unexpected');
        var expiredNotified = 0;
        final decorated = AuthenticatedUseCaseDecorator<String, String>(
          inner: inner,
          authSessionRepository: sessionRepo,
          onSessionExpired: () => expiredNotified += 1,
          nowUtc: () => fixedNow,
        );

        // When & Then
        await expectLater(
          () => decorated('payload'),
          throwsA(isA<SessionExpiredException>()),
        );
        expect(inner.callCount, equals(0));
        expect(sessionRepo.current, isNull);
        expect(sessionRepo.clearCount, equals(1));
        expect(expiredNotified, equals(1));
      },
    );

    test(
      'should_clear_session_preserve_local_progress_and_notify_expiry_when_sync_throws_401',
      () async {
        // Given — Real SyncProgressUseCase wrapped in AuthenticatedUseCaseDecorator (UC-016 E2, AC-014-2)
        final sessionRepo = FakeAuthSessionRepository(
          initial: AuthSession(
            accessToken: 'jwt-revoked',
            account: aliceAccount,
            expiresAt: fixedNow.add(const Duration(hours: 1)),
          ),
        );
        final localLines = Progress.highScore('hexa_lines', 4200);
        final store = FakeProfileProgressStore(
          initialByProfile: <String, Map<String, Progress>>{
            'acc_alice': <String, Progress>{'hexa_lines': localLines},
          },
          initialPendingSync: <String, Set<String>>{
            'acc_alice': <String>{'hexa_lines'},
          },
        );
        final api = FakeProgressSyncApiClient(
          upsertError: const SessionExpiredException('Token revoked'),
        );
        final syncUseCase = SyncProgressUseCase(
          authSessionRepository: sessionRepo,
          profileProgressStore: store,
          progressSyncApiClient: api,
        );
        var activeProfile = 'acc_alice';
        var expiredNotified = 0;
        final decorated =
            AuthenticatedUseCaseDecorator<NoParams, SyncProgressOutput>(
              inner: syncUseCase,
              authSessionRepository: sessionRepo,
              onSessionExpired: () {
                activeProfile = ProfileIds.guest;
                expiredNotified += 1;
              },
              nowUtc: () => fixedNow,
            );

        // When & Then
        await expectLater(
          () => decorated(const NoParams()),
          throwsA(isA<SessionExpiredException>()),
        );
        expect(sessionRepo.current, isNull);
        expect(sessionRepo.clearCount, equals(1));
        expect(activeProfile, equals(ProfileIds.guest));
        expect(expiredNotified, equals(1));
        expect(
          store.snapshotForProfile('acc_alice')['hexa_lines'],
          equals(localLines),
        );
        expect(
          store.pendingGameIdsForProfile('acc_alice'),
          equals(<String>{'hexa_lines'}),
        );
      },
    );

    test(
      'should_not_clear_session_when_inner_throws_non_auth_exception',
      () async {
        // Given
        final session = AuthSession(
          accessToken: 'jwt-valid',
          account: aliceAccount,
          expiresAt: fixedNow.add(const Duration(hours: 1)),
        );
        final sessionRepo = FakeAuthSessionRepository(initial: session);
        final inner = _StubUseCase(
          (_) async => throw const NetworkUnavailableException(),
        );
        var expiredNotified = 0;
        final decorated = AuthenticatedUseCaseDecorator<String, String>(
          inner: inner,
          authSessionRepository: sessionRepo,
          onSessionExpired: () => expiredNotified += 1,
          nowUtc: () => fixedNow,
        );

        // When & Then
        await expectLater(
          () => decorated('payload'),
          throwsA(isA<NetworkUnavailableException>()),
        );
        expect(sessionRepo.current, equals(session));
        expect(sessionRepo.clearCount, equals(0));
        expect(expiredNotified, equals(0));
      },
    );
  });
}
