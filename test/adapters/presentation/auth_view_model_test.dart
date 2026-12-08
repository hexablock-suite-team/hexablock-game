import 'dart:async';

import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:test/test.dart';

import '../../_support/fakes/fake_auth_session_repository.dart';
import '../../_support/fakes/fake_profile_progress_store.dart';
import '../../_support/fakes/fake_progress_sync_api_client.dart';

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

    test(
      'should_transition_online_clear_pending_and_bump_revision_when_sync_progress_succeeds',
      () async {
        // Given — Authenticated user with pending local score and higher cloud score
        final session = AuthSession(
          accessToken: 'jwt-alice',
          account: aliceAccount,
          expiresAt: fixedNow.add(const Duration(hours: 2)),
        );
        final sessionRepo = FakeAuthSessionRepository(initial: session);
        final store = FakeProfileProgressStore(
          initialByProfile: <String, Map<String, Progress>>{
            'acc_alice': <String, Progress>{
              'hexa_lines': Progress.highScore('hexa_lines', 900),
            },
          },
          initialPendingSync: <String, Set<String>>{
            'acc_alice': <String>{'hexa_lines'},
          },
        );
        final syncGate = Completer<void>();
        final syncApi = FakeProgressSyncApiClient(
          initialRemote: <String, Progress>{
            'hexa_lines': Progress.highScore('hexa_lines', 2400),
          },
          fetchGate: syncGate,
        );
        late final AuthViewModel viewModel;
        final decoratedSync =
            AuthenticatedUseCaseDecorator<NoParams, SyncProgressOutput>(
              inner: SyncProgressUseCase(
                authSessionRepository: sessionRepo,
                profileProgressStore: store,
                progressSyncApiClient: syncApi,
              ),
              authSessionRepository: sessionRepo,
              onSessionExpired: () =>
                  viewModel.clearSession(sessionExpired: true),
              nowUtc: () => fixedNow,
            );
        viewModel = AuthViewModel(
          restoreAuthSessionUseCase: RestoreAuthSessionUseCase(
            authSessionRepository: sessionRepo,
            nowUtc: () => fixedNow,
          ),
          syncProgressUseCase: decoratedSync,
          profileProgressStore: store,
        );

        await viewModel.restore();
        expect(viewModel.state.isOnline, isFalse);
        expect(viewModel.state.pendingSyncCount, equals(1));
        expect(viewModel.state.hasPendingSync, isTrue);

        // When — Start sync and observe syncing state before completion
        final syncFuture = viewModel.syncProgress();
        await Future<void>.delayed(Duration.zero);
        expect(viewModel.state.isSyncing, isTrue);
        expect(viewModel.state.syncStatus, equals(AuthSyncStatus.syncing));

        syncGate.complete();
        final output = await syncFuture;

        // Then — Online, synced, pending cleared, progressSyncRevision bumped
        expect(output, isNotNull);
        expect(output!.status, equals(SyncProgressStatus.synced));
        expect(viewModel.state.isSyncing, isFalse);
        expect(viewModel.state.syncStatus, equals(AuthSyncStatus.synced));
        expect(viewModel.state.isOnline, isTrue);
        expect(viewModel.state.pendingSyncCount, equals(0));
        expect(viewModel.state.hasPendingSync, isFalse);
        expect(viewModel.state.progressSyncRevision, equals(1));
      },
    );

    test(
      'should_transition_offline_and_preserve_pending_count_when_sync_fails_offline',
      () async {
        // Given — Synced once, then backend goes offline
        final session = AuthSession(
          accessToken: 'jwt-alice',
          account: aliceAccount,
          expiresAt: fixedNow.add(const Duration(hours: 2)),
        );
        final sessionRepo = FakeAuthSessionRepository(initial: session);
        final store = FakeProfileProgressStore();
        final syncApi = FakeProgressSyncApiClient();
        final viewModel = AuthViewModel(
          restoreAuthSessionUseCase: RestoreAuthSessionUseCase(
            authSessionRepository: sessionRepo,
            nowUtc: () => fixedNow,
          ),
          syncProgressUseCase: SyncProgressUseCase(
            authSessionRepository: sessionRepo,
            profileProgressStore: store,
            progressSyncApiClient: syncApi,
          ),
          profileProgressStore: store,
        );
        await viewModel.restore();
        await viewModel.syncProgress();
        expect(viewModel.state.isOnline, isTrue);

        // When — New pending progress saved while backend is offline
        store.seed(
          'acc_alice',
          Progress.highScore('hexa_merge', 2048),
          pendingSync: true,
        );
        syncApi.fetchError = const NetworkUnavailableException();
        final output = await viewModel.syncProgress();

        // Then — Offline, non-blocking, pending count preserved
        expect(output?.status, equals(SyncProgressStatus.offline));
        expect(viewModel.state.isOnline, isFalse);
        expect(viewModel.state.syncStatus, equals(AuthSyncStatus.offline));
        expect(viewModel.state.pendingSyncCount, equals(1));
        expect(viewModel.state.isAuthenticated, isTrue);
      },
    );

    test(
      'should_clear_session_and_expose_session_expired_when_decorated_sync_receives_401',
      () async {
        // Given
        final session = AuthSession(
          accessToken: 'jwt-revoked',
          account: aliceAccount,
          expiresAt: fixedNow.add(const Duration(hours: 2)),
        );
        final sessionRepo = FakeAuthSessionRepository(initial: session);
        final store = FakeProfileProgressStore(
          initialByProfile: <String, Map<String, Progress>>{
            'acc_alice': <String, Progress>{
              'hexa_lines': Progress.highScore('hexa_lines', 1500),
            },
          },
          initialPendingSync: <String, Set<String>>{
            'acc_alice': <String>{'hexa_lines'},
          },
        );
        final syncApi = FakeProgressSyncApiClient(
          fetchError: const SessionExpiredException(),
        );
        late final AuthViewModel viewModel;
        final decoratedSync =
            AuthenticatedUseCaseDecorator<NoParams, SyncProgressOutput>(
              inner: SyncProgressUseCase(
                authSessionRepository: sessionRepo,
                profileProgressStore: store,
                progressSyncApiClient: syncApi,
              ),
              authSessionRepository: sessionRepo,
              onSessionExpired: () =>
                  viewModel.clearSession(sessionExpired: true),
              nowUtc: () => fixedNow,
            );
        viewModel = AuthViewModel(
          restoreAuthSessionUseCase: RestoreAuthSessionUseCase(
            authSessionRepository: sessionRepo,
            nowUtc: () => fixedNow,
          ),
          syncProgressUseCase: decoratedSync,
          profileProgressStore: store,
        );
        await viewModel.restore();

        // When
        final output = await viewModel.syncProgress();

        // Then — Switched to Guest, offline, sessionExpired flagged, local rows intact
        expect(output, isNull);
        expect(viewModel.state.isAuthenticated, isFalse);
        expect(viewModel.state.activeProfileId, equals(ProfileIds.guest));
        expect(viewModel.state.isOnline, isFalse);
        expect(viewModel.state.sessionExpired, isTrue);
        expect(sessionRepo.current, isNull);
        expect(
          store.snapshotForProfile('acc_alice')['hexa_lines'],
          equals(Progress.highScore('hexa_lines', 1500)),
        );
      },
    );

    test(
      'should_trigger_background_sync_after_valid_restore_and_ignore_stale_profile_sync_callbacks_when_profile_changes',
      () async {
        // Given — Persisted session for Alice with remote cloud progress and SyncCoordinator wired
        final session = AuthSession(
          accessToken: 'jwt-alice',
          account: aliceAccount,
          expiresAt: fixedNow.add(const Duration(hours: 2)),
        );
        final sessionRepo = FakeAuthSessionRepository(initial: session);
        final store = FakeProfileProgressStore();
        final syncApi = FakeProgressSyncApiClient(
          initialRemote: <String, Progress>{
            'hexa_lines': Progress.highScore('hexa_lines', 4100),
          },
        );
        late final AuthViewModel viewModel;
        late final SyncCoordinator coordinator;
        coordinator = SyncCoordinator(
          syncProgressUseCase:
              AuthenticatedUseCaseDecorator<NoParams, SyncProgressOutput>(
                inner: SyncProgressUseCase(
                  authSessionRepository: sessionRepo,
                  profileProgressStore: store,
                  progressSyncApiClient: syncApi,
                ),
                authSessionRepository: sessionRepo,
                onSessionExpired: () =>
                    viewModel.clearSession(sessionExpired: true),
                nowUtc: () => fixedNow,
              ),
          authSessionRepository: sessionRepo,
          profileProgressStore: store,
          onSyncStarted: (profileId) => viewModel.markSyncStarted(profileId),
          onSyncCompleted: (profileId, output) =>
              viewModel.recordSyncResult(output, profileId: profileId),
          onSyncFailed: (profileId) => viewModel.markSyncFailed(profileId),
        );
        addTearDown(coordinator.dispose);

        viewModel = AuthViewModel(
          restoreAuthSessionUseCase: RestoreAuthSessionUseCase(
            authSessionRepository: sessionRepo,
            nowUtc: () => fixedNow,
          ),
          profileProgressStore: store,
          onSessionRestored: coordinator.onSessionRestored,
          onSyncRequested: coordinator.syncNow,
        );

        // When — Restore runs on startup
        await viewModel.restore();
        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);

        // Then — Startup background sync restored cloud progress and flipped Online
        expect(viewModel.state.isAuthenticated, isTrue);
        expect(viewModel.state.isOnline, isTrue);
        expect(viewModel.state.syncStatus, equals(AuthSyncStatus.synced));
        expect(viewModel.state.progressSyncRevision, equals(1));
        expect(
          store.snapshotForProfile('acc_alice')['hexa_lines']?.bestScore,
          equals(4100),
        );

        // When — Stale callback arrives for a different profileId after switching to Bob
        viewModel.setAuthenticatedSession(
          const AuthSession(accessToken: 'jwt-bob', account: bobAccount),
        );
        viewModel.markSyncStarted('acc_alice');
        viewModel.recordSyncResult(
          const SyncProgressOutput(
            status: SyncProgressStatus.synced,
            updatedLocalCount: 1,
          ),
          profileId: 'acc_alice',
        );
        viewModel.markSyncFailed('acc_alice');

        // Then — Bob's state is completely unaffected by Alice's stale callbacks
        expect(viewModel.state.activeProfileId, equals('acc_bob'));
        expect(viewModel.state.syncStatus, equals(AuthSyncStatus.idle));
        expect(viewModel.state.isOnline, isFalse);
        expect(viewModel.state.progressSyncRevision, equals(1));
      },
    );

    test(
      'should_sync_pending_progress_and_switch_to_guest_when_logout_succeeds_online',
      () async {
        // Given — Authenticated account with pending progress and gated online sync (AC-014-1)
        final session = AuthSession(
          accessToken: 'jwt-alice',
          account: aliceAccount,
          expiresAt: fixedNow.add(const Duration(hours: 2)),
        );
        final sessionRepo = FakeAuthSessionRepository(initial: session);
        final store = FakeProfileProgressStore(
          initialByProfile: <String, Map<String, Progress>>{
            'acc_alice': <String, Progress>{
              'hexa_lines': Progress.highScore('hexa_lines', 1800),
            },
          },
          initialPendingSync: <String, Set<String>>{
            'acc_alice': <String>{'hexa_lines'},
          },
        );
        final syncGate = Completer<void>();
        final syncApi = FakeProgressSyncApiClient(fetchGate: syncGate);
        late final AuthViewModel viewModel;
        final decoratedSync =
            AuthenticatedUseCaseDecorator<NoParams, SyncProgressOutput>(
              inner: SyncProgressUseCase(
                authSessionRepository: sessionRepo,
                profileProgressStore: store,
                progressSyncApiClient: syncApi,
              ),
              authSessionRepository: sessionRepo,
              onSessionExpired: () =>
                  viewModel.clearSession(sessionExpired: true),
              nowUtc: () => fixedNow,
            );
        viewModel = AuthViewModel(
          restoreAuthSessionUseCase: RestoreAuthSessionUseCase(
            authSessionRepository: sessionRepo,
            nowUtc: () => fixedNow,
          ),
          syncProgressUseCase: decoratedSync,
          logoutUseCase: LogoutUseCase(
            authSessionRepository: sessionRepo,
            profileProgressStore: store,
            syncProgressUseCase: decoratedSync,
          ),
          profileProgressStore: store,
        );
        await viewModel.restore();
        expect(viewModel.state.isAuthenticated, isTrue);

        // When — Start logout and observe isSigningOut while pre-logout sync is in flight
        final logoutFuture = viewModel.logout();
        await Future<void>.delayed(Duration.zero);
        expect(viewModel.state.isSigningOut, isTrue);

        syncGate.complete();
        final outcome = await logoutFuture;

        // Then — Pending progress uploaded, session cleared, switched to Guest & Offline
        expect(outcome, isNotNull);
        expect(outcome!.status, equals(LogoutStatus.signedOut));
        expect(outcome.syncedBeforeLogout, isTrue);
        expect(viewModel.state.isSigningOut, isFalse);
        expect(viewModel.state.isAuthenticated, isFalse);
        expect(viewModel.state.activeProfileId, equals(ProfileIds.guest));
        expect(viewModel.state.isOnline, isFalse);
        expect(viewModel.state.pendingSyncCount, equals(0));
        expect(viewModel.state.sessionExpired, isFalse);
        expect(sessionRepo.current, isNull);
        expect(
          syncApi.remoteSnapshot['hexa_lines'],
          equals(Progress.highScore('hexa_lines', 1800)),
        );
      },
    );

    test(
      'should_require_confirmation_offline_and_sign_out_when_force_confirmed',
      () async {
        // Given — Offline account with pending progress (UC-014 A1)
        final session = AuthSession(
          accessToken: 'jwt-alice',
          account: aliceAccount,
          expiresAt: fixedNow.add(const Duration(hours: 2)),
        );
        final sessionRepo = FakeAuthSessionRepository(initial: session);
        final store = FakeProfileProgressStore(
          initialByProfile: <String, Map<String, Progress>>{
            'acc_alice': <String, Progress>{
              'hexa_lines': Progress.highScore('hexa_lines', 2500),
            },
          },
          initialPendingSync: <String, Set<String>>{
            'acc_alice': <String>{'hexa_lines'},
          },
        );
        final syncApi = FakeProgressSyncApiClient(
          fetchError: const NetworkUnavailableException(),
        );
        final syncUseCase = SyncProgressUseCase(
          authSessionRepository: sessionRepo,
          profileProgressStore: store,
          progressSyncApiClient: syncApi,
        );
        final viewModel = AuthViewModel(
          restoreAuthSessionUseCase: RestoreAuthSessionUseCase(
            authSessionRepository: sessionRepo,
            nowUtc: () => fixedNow,
          ),
          syncProgressUseCase: syncUseCase,
          logoutUseCase: LogoutUseCase(
            authSessionRepository: sessionRepo,
            profileProgressStore: store,
            syncProgressUseCase: syncUseCase,
          ),
          profileProgressStore: store,
        );
        await viewModel.restore();

        // When — First logout attempt while offline
        final firstOutcome = await viewModel.logout();

        // Then — Stays signed in, offline status reflected, confirmation required
        expect(firstOutcome, isNotNull);
        expect(firstOutcome!.requiresConfirmation, isTrue);
        expect(firstOutcome.pendingGameCount, equals(1));
        expect(viewModel.state.isAuthenticated, isTrue);
        expect(viewModel.state.isSigningOut, isFalse);
        expect(viewModel.state.isOnline, isFalse);
        expect(viewModel.state.syncStatus, equals(AuthSyncStatus.offline));
        expect(viewModel.state.pendingSyncCount, equals(1));
        expect(sessionRepo.current, equals(session));

        // When — Player confirms offline sign-out (force: true)
        final forcedOutcome = await viewModel.logout(force: true);

        // Then — Switches cleanly to Guest while keeping Alice's isolated local rows
        expect(forcedOutcome, isNotNull);
        expect(forcedOutcome!.isSignedOut, isTrue);
        expect(viewModel.state.isAuthenticated, isFalse);
        expect(viewModel.state.activeProfileId, equals(ProfileIds.guest));
        expect(viewModel.state.isOnline, isFalse);
        expect(sessionRepo.current, isNull);
        expect(
          store.snapshotForProfile('acc_alice')['hexa_lines'],
          equals(Progress.highScore('hexa_lines', 2500)),
        );
      },
    );

    test(
      'should_always_switch_to_guest_when_session_clear_throws_during_forced_logout',
      () async {
        // Given — Clear throws a storage error during confirmed logout
        final session = AuthSession(
          accessToken: 'jwt-alice',
          account: aliceAccount,
          expiresAt: fixedNow.add(const Duration(hours: 2)),
        );
        final sessionRepo = FakeAuthSessionRepository(
          initial: session,
          clearError: StateError('disk failure'),
        );
        final store = FakeProfileProgressStore();
        final syncUseCase = SyncProgressUseCase(
          authSessionRepository: sessionRepo,
          profileProgressStore: store,
          progressSyncApiClient: FakeProgressSyncApiClient(),
        );
        final viewModel = AuthViewModel(
          restoreAuthSessionUseCase: RestoreAuthSessionUseCase(
            authSessionRepository: sessionRepo,
            nowUtc: () => fixedNow,
          ),
          logoutUseCase: LogoutUseCase(
            authSessionRepository: sessionRepo,
            profileProgressStore: store,
            syncProgressUseCase: syncUseCase,
          ),
          profileProgressStore: store,
        );
        await viewModel.restore();

        // When
        final outcome = await viewModel.logout(force: true);

        // Then — Player is never trapped signed in
        expect(outcome?.isSignedOut, isTrue);
        expect(viewModel.state.isAuthenticated, isFalse);
        expect(viewModel.state.activeProfileId, equals(ProfileIds.guest));
        expect(viewModel.state.isSigningOut, isFalse);
      },
    );

    test(
      'should_sign_out_and_flag_session_expired_when_pre_logout_sync_receives_401',
      () async {
        // Given — Decorated pre-logout sync returns 401 SessionExpiredException
        final session = AuthSession(
          accessToken: 'jwt-revoked',
          account: aliceAccount,
          expiresAt: fixedNow.add(const Duration(hours: 2)),
        );
        final sessionRepo = FakeAuthSessionRepository(initial: session);
        final store = FakeProfileProgressStore(
          initialByProfile: <String, Map<String, Progress>>{
            'acc_alice': <String, Progress>{
              'hexa_lines': Progress.highScore('hexa_lines', 3300),
            },
          },
          initialPendingSync: <String, Set<String>>{
            'acc_alice': <String>{'hexa_lines'},
          },
        );
        final syncApi = FakeProgressSyncApiClient(
          fetchError: const SessionExpiredException(),
        );
        late final AuthViewModel viewModel;
        final decoratedSync =
            AuthenticatedUseCaseDecorator<NoParams, SyncProgressOutput>(
              inner: SyncProgressUseCase(
                authSessionRepository: sessionRepo,
                profileProgressStore: store,
                progressSyncApiClient: syncApi,
              ),
              authSessionRepository: sessionRepo,
              onSessionExpired: () =>
                  viewModel.clearSession(sessionExpired: true),
              nowUtc: () => fixedNow,
            );
        viewModel = AuthViewModel(
          restoreAuthSessionUseCase: RestoreAuthSessionUseCase(
            authSessionRepository: sessionRepo,
            nowUtc: () => fixedNow,
          ),
          syncProgressUseCase: decoratedSync,
          logoutUseCase: LogoutUseCase(
            authSessionRepository: sessionRepo,
            profileProgressStore: store,
            syncProgressUseCase: decoratedSync,
          ),
          profileProgressStore: store,
        );
        await viewModel.restore();

        // When
        final outcome = await viewModel.logout();

        // Then — Signed out cleanly to Guest with sessionExpired flagged and local rows preserved
        expect(outcome?.isSignedOut, isTrue);
        expect(outcome?.sessionExpired, isTrue);
        expect(viewModel.state.isAuthenticated, isFalse);
        expect(viewModel.state.activeProfileId, equals(ProfileIds.guest));
        expect(viewModel.state.sessionExpired, isTrue);
        expect(viewModel.state.isSigningOut, isFalse);
        expect(sessionRepo.current, isNull);
        expect(
          store.snapshotForProfile('acc_alice')['hexa_lines'],
          equals(Progress.highScore('hexa_lines', 3300)),
        );
      },
    );
  });
}
