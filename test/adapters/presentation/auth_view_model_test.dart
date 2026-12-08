import 'dart:async';

import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:test/test.dart';

import '../../_support/fakes/fake_auth_session_repository.dart';

void main() {
  group('AuthViewModel', () {
    final fixedNow = DateTime.utc(2026, 12, 10, 12, 0, 0);
    const aliceAccount = Account(
      id: 'acc_alice',
      username: 'alice',
      email: 'alice@example.com',
      role: AccountRole.player,
    );
    const bobAccount = Account(
      id: 'acc_bob',
      username: 'bob',
      email: 'bob@example.com',
      role: AccountRole.admin,
    );

    test(
      'should_start_in_guest_profile_and_restore_persisted_session_when_restore_succeeds',
      () async {
        // Given
        final persisted = AuthSession(
          accessToken: 'jwt-alice',
          account: aliceAccount,
          expiresAt: fixedNow.add(const Duration(hours: 6)),
        );
        final repo = FakeAuthSessionRepository(initial: persisted);
        final viewModel = AuthViewModel(
          restoreAuthSessionUseCase: RestoreAuthSessionUseCase(
            authSessionRepository: repo,
            nowUtc: () => fixedNow,
          ),
        );
        final states = <AuthViewState>[];
        viewModel.addListener(states.add);

        // Initial state before restore finishes
        expect(viewModel.state.isRestoring, isTrue);
        expect(viewModel.state.isAuthenticated, isFalse);
        expect(viewModel.state.activeProfileId, equals(ProfileIds.guest));

        // When
        final result = await viewModel.restore();

        // Then
        expect(result.isRestoring, isFalse);
        expect(result.isAuthenticated, isTrue);
        expect(result.session, equals(persisted));
        expect(result.account, equals(aliceAccount));
        expect(result.activeProfileId, equals('acc_alice'));
        expect(result.activeUsername, equals('alice'));
        expect(result.restoreFailed, isFalse);
        expect(result.sessionExpired, isFalse);
        expect(states.last, equals(result));
      },
    );

    test(
      'should_remain_guest_when_no_session_is_persisted',
      () async {
        // Given
        final repo = FakeAuthSessionRepository();
        final viewModel = AuthViewModel(
          restoreAuthSessionUseCase: RestoreAuthSessionUseCase(
            authSessionRepository: repo,
            nowUtc: () => fixedNow,
          ),
        );

        // When
        final result = await viewModel.restore();

        // Then
        expect(result.isRestoring, isFalse);
        expect(result.isAuthenticated, isFalse);
        expect(result.activeProfileId, equals(ProfileIds.guest));
        expect(result.activeUsername, isNull);
        expect(result.restoreFailed, isFalse);
        expect(result.sessionExpired, isFalse);
      },
    );

    test(
      'should_flag_session_expired_and_allow_acknowledgement_when_persisted_session_expired',
      () async {
        // Given
        final expired = AuthSession(
          accessToken: 'jwt-expired',
          account: aliceAccount,
          expiresAt: fixedNow.subtract(const Duration(seconds: 5)),
        );
        final repo = FakeAuthSessionRepository(initial: expired);
        final viewModel = AuthViewModel(
          restoreAuthSessionUseCase: RestoreAuthSessionUseCase(
            authSessionRepository: repo,
            nowUtc: () => fixedNow,
          ),
        );

        // When
        final restored = await viewModel.restore();

        // Then
        expect(restored.isAuthenticated, isFalse);
        expect(restored.activeProfileId, equals(ProfileIds.guest));
        expect(restored.sessionExpired, isTrue);

        // When — UI acknowledges the expiration prompt
        viewModel.acknowledgeSessionExpired();

        // Then
        expect(viewModel.state.sessionExpired, isFalse);
      },
    );

    test(
      'should_fallback_to_guest_and_report_restore_failed_when_storage_throws',
      () async {
        // Given
        final repo = FakeAuthSessionRepository(
          loadError: StateError('corrupt storage'),
        );
        final viewModel = AuthViewModel(
          restoreAuthSessionUseCase: RestoreAuthSessionUseCase(
            authSessionRepository: repo,
            nowUtc: () => fixedNow,
          ),
        );

        // When
        final result = await viewModel.restore();

        // Then
        expect(result.isRestoring, isFalse);
        expect(result.isAuthenticated, isFalse);
        expect(result.activeProfileId, equals(ProfileIds.guest));
        expect(result.restoreFailed, isTrue);
      },
    );

    test(
      'should_not_overwrite_explicit_session_mutation_when_in_flight_restore_completes_later',
      () async {
        // Given
        final gate = Completer<void>();
        final repo = FakeAuthSessionRepository(
          initial: const AuthSession(
            accessToken: 'jwt-alice',
            account: aliceAccount,
          ),
          loadGate: gate,
        );
        final viewModel = AuthViewModel(
          restoreAuthSessionUseCase: RestoreAuthSessionUseCase(
            authSessionRepository: repo,
            nowUtc: () => fixedNow,
          ),
        );

        // When — Startup restore is in flight while Bob explicitly signs in
        final restoreFuture = viewModel.restore();
        const bobSession = AuthSession(
          accessToken: 'jwt-bob',
          account: bobAccount,
        );
        viewModel.setAuthenticatedSession(bobSession);
        gate.complete();
        await restoreFuture;

        // Then — Bob's session wins and is not overwritten by stale restore
        expect(viewModel.state.session, equals(bobSession));
        expect(viewModel.state.activeProfileId, equals('acc_bob'));
        expect(viewModel.state.isRestoring, isFalse);

        // When — Clearing session switches back to Guest
        viewModel.clearSession(sessionExpired: true);

        // Then
        expect(viewModel.state.isAuthenticated, isFalse);
        expect(viewModel.state.activeProfileId, equals(ProfileIds.guest));
        expect(viewModel.state.sessionExpired, isTrue);
      },
    );
  });
}
