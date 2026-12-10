import 'dart:async';

import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:test/test.dart';

import '../../_support/fakes/fake_auth_api_client.dart';
import '../../_support/fakes/fake_auth_session_repository.dart';
import '../../_support/fakes/fake_connectivity_monitor.dart';
import '../../_support/fakes/fake_profile_progress_store.dart';
import '../../_support/fakes/fake_progress_sync_api_client.dart';

/// Deterministic high-score [IProgressModel] for sociable `RecordGameResultUseCase` tests.
final class _HighScoreProgressModel implements IProgressModel {
  const _HighScoreProgressModel();

  @override
  Progress update(Progress current, GameResult result) {
    if (result.score.value > current.bestScore) {
      return Progress(
        gameId: current.gameId,
        bestScore: result.score.value,
        levelRecords: current.levelRecords,
      );
    }
    return current;
  }
}

/// Wrapper counting concurrent invocations of an inner [IUseCase] to prove
/// mutual exclusion and coalescing.
final class _ConcurrencyTrackingUseCase<TInput, TOutput>
    implements IUseCase<TInput, TOutput> {
  final IUseCase<TInput, TOutput> _inner;
  int _inFlight = 0;
  int maxConcurrent = 0;
  int invocationCount = 0;

  _ConcurrencyTrackingUseCase(this._inner);

  @override
  Future<TOutput> call(TInput input) async {
    invocationCount += 1;
    _inFlight += 1;
    if (_inFlight > maxConcurrent) {
      maxConcurrent = _inFlight;
    }
    try {
      return await _inner(input);
    } finally {
      _inFlight -= 1;
    }
  }
}

void main() {
  final fixedNow = DateTime.utc(2026, 12, 10, 12, 0, 0);
  final aliceSession = AuthSession(
    accessToken: 'jwt-alice-123',
    account: const Account(
      id: 'acc_alice',
      username: 'AliceHex',
      email: 'alice@example.com',
    ),
    expiresAt: fixedNow.add(const Duration(hours: 6)),
  );

  group('SyncCoordinator', () {
    test(
      'should_pull_cloud_and_push_migrated_guest_progress_when_triggered_after_registration_or_sign_in',
      () async {
        // Given — Guest has local Hexa Lines score (1500); cloud has completed Hexa Fit level
        final authApi = FakeAuthApiClient(nextSession: aliceSession);
        final sessionRepo = FakeAuthSessionRepository();
        final store = FakeProfileProgressStore(
          initialByProfile: <String, Map<String, Progress>>{
            ProfileIds.guest: <String, Progress>{
              'hexa_lines': Progress.highScore('hexa_lines', 1500),
            },
          },
        );
        final syncApi = FakeProgressSyncApiClient(
          initialRemote: <String, Progress>{
            'hexa_fit': Progress(
              gameId: 'hexa_fit',
              bestScore: 300,
              levelRecords: const <String, LevelRecord>{
                'fit_01': LevelRecord(
                  stars: 3,
                  bestScore: 300,
                  bestMoves: 4,
                  bestElapsed: Duration(seconds: 18),
                ),
              },
            ),
          },
        );
        final completedOutputs = <SyncProgressOutput>[];
        final decoratedSync =
            AuthenticatedUseCaseDecorator<NoParams, SyncProgressOutput>(
              inner: SyncProgressUseCase(
                authSessionRepository: sessionRepo,
                profileProgressStore: store,
                progressSyncApiClient: syncApi,
              ),
              authSessionRepository: sessionRepo,
              nowUtc: () => fixedNow,
            );
        final coordinator = SyncCoordinator(
          syncProgressUseCase: decoratedSync,
          authSessionRepository: sessionRepo,
          profileProgressStore: store,
          onSyncCompleted: (_, output) => completedOutputs.add(output),
        );
        addTearDown(coordinator.dispose);

        final loginUseCase = LoginUseCase(
          authApiClient: authApi,
          authSessionRepository: sessionRepo,
          profileProgressStore: store,
          nowUtc: () => fixedNow,
        );

        // When — Player signs in and post-login sync runs (`AC-013-1`)
        await loginUseCase(
          const LoginInput(
            identifier: 'alice@example.com',
            password: 'password123',
          ),
        );
        final output = await coordinator.onLoggedIn();

        // Then — Cloud level restored locally, Guest score pushed to cloud, pending cleared
        expect(output, isNotNull);
        expect(output!.status, equals(SyncProgressStatus.synced));
        expect(output.pendingGameCount, equals(0));
        expect(completedOutputs, equals(<SyncProgressOutput>[output]));
        final localAlice = await store.getAllForProfile('acc_alice');
        expect(localAlice['hexa_lines']?.bestScore, equals(1500));
        expect(
          localAlice['hexa_fit']?.levelRecords['fit_01']?.stars,
          equals(3),
        );
        expect(syncApi.remoteSnapshot['hexa_lines']?.bestScore, equals(1500));
        expect(await store.getPendingSync('acc_alice'), isEmpty);
        expect(await store.getAllForProfile(ProfileIds.guest), isEmpty);
      },
    );

    test(
      'should_keep_player_signed_in_and_preserve_migrated_pending_progress_when_network_drops_after_registration',
      () async {
        // Given — Registration succeeds, then network drops before immediate sync (`UC-012`)
        final authApi = FakeAuthApiClient(nextSession: aliceSession);
        final sessionRepo = FakeAuthSessionRepository();
        final store = FakeProfileProgressStore(
          initialByProfile: <String, Map<String, Progress>>{
            ProfileIds.guest: <String, Progress>{
              'hexa_lines': Progress.highScore('hexa_lines', 2200),
            },
          },
        );
        final syncApi = FakeProgressSyncApiClient(
          fetchError: const NetworkUnavailableException(),
        );
        final decoratedSync =
            AuthenticatedUseCaseDecorator<NoParams, SyncProgressOutput>(
              inner: SyncProgressUseCase(
                authSessionRepository: sessionRepo,
                profileProgressStore: store,
                progressSyncApiClient: syncApi,
              ),
              authSessionRepository: sessionRepo,
              nowUtc: () => fixedNow,
            );
        final coordinator = SyncCoordinator(
          syncProgressUseCase: decoratedSync,
          authSessionRepository: sessionRepo,
          profileProgressStore: store,
        );
        addTearDown(coordinator.dispose);

        final registerUseCase = RegisterUseCase(
          authApiClient: authApi,
          authSessionRepository: sessionRepo,
          profileProgressStore: store,
        );

        // When — Register succeeds and immediate post-registration sync encounters offline error
        await registerUseCase(
          const RegisterInput(
            username: 'AliceHex',
            email: 'alice@example.com',
            password: 'password123',
          ),
        );
        final output = await coordinator.onRegistered();

        // Then — Player stays signed in, migrated Guest progress stays pending under Account
        expect(output, isNotNull);
        expect(output!.status, equals(SyncProgressStatus.offline));
        expect(output.pendingGameCount, equals(1));
        expect(await sessionRepo.load(), equals(aliceSession));
        expect(await store.getAllForProfile(ProfileIds.guest), isEmpty);
        final pending = await store.getPendingSync('acc_alice');
        expect(
          pending['hexa_lines'],
          equals(Progress.highScore('hexa_lines', 2200)),
        );
      },
    );

    test(
      'should_restore_cloud_progress_into_empty_local_store_when_startup_session_restores',
      () async {
        // Given — Persisted session exists with empty local storage and remote cloud records (`AC-015-2`)
        final sessionRepo = FakeAuthSessionRepository(initial: aliceSession);
        final store = FakeProfileProgressStore();
        final syncApi = FakeProgressSyncApiClient(
          initialRemote: <String, Progress>{
            'hexa_lines': Progress.highScore('hexa_lines', 4200),
            'hexa_merge': Progress.highScore('hexa_merge', 2048),
          },
        );
        final restoreUseCase = RestoreAuthSessionUseCase(
          authSessionRepository: sessionRepo,
          nowUtc: () => fixedNow,
        );
        final decoratedSync =
            AuthenticatedUseCaseDecorator<NoParams, SyncProgressOutput>(
              inner: SyncProgressUseCase(
                authSessionRepository: sessionRepo,
                profileProgressStore: store,
                progressSyncApiClient: syncApi,
              ),
              authSessionRepository: sessionRepo,
              nowUtc: () => fixedNow,
            );
        final coordinator = SyncCoordinator(
          syncProgressUseCase: decoratedSync,
          authSessionRepository: sessionRepo,
          profileProgressStore: store,
        );
        addTearDown(coordinator.dispose);

        // When — Startup restores session and triggers background sync
        final restored = await restoreUseCase();
        expect(restored.session, equals(aliceSession));
        final output = await coordinator.onSessionRestored();

        // Then — Cloud records restored into local profile store with clean pending_sync flags
        expect(output, isNotNull);
        expect(output!.status, equals(SyncProgressStatus.synced));
        expect(output.updatedLocalCount, equals(2));
        expect(output.pendingGameCount, equals(0));
        final local = await store.getAllForProfile('acc_alice');
        expect(local['hexa_lines']?.bestScore, equals(4200));
        expect(local['hexa_merge']?.bestScore, equals(2048));
        expect(await store.getPendingSync('acc_alice'), isEmpty);
      },
    );

    test(
      'should_save_pending_offline_game_result_non_blockingly_and_retry_when_connectivity_returns_or_app_resumes',
      () async {
        // Given — Signed-in player playing offline (`UC-004`, `UC-009`, `AC-016-3`)
        final sessionRepo = FakeAuthSessionRepository(initial: aliceSession);
        final store = FakeProfileProgressStore();
        final scopedRepo = ProfileScopedProgressRepository(
          store: store,
          activeProfileId: () => aliceSession.account.id,
        );
        final syncGate = Completer<void>();
        final syncApi = FakeProgressSyncApiClient(
          fetchError: const NetworkUnavailableException(),
          fetchGate: syncGate,
        );
        final connectivity = FakeConnectivityMonitor();
        final completedOutputs = <SyncProgressOutput>[];
        final decoratedSync =
            AuthenticatedUseCaseDecorator<NoParams, SyncProgressOutput>(
              inner: SyncProgressUseCase(
                authSessionRepository: sessionRepo,
                profileProgressStore: store,
                progressSyncApiClient: syncApi,
              ),
              authSessionRepository: sessionRepo,
              nowUtc: () => fixedNow,
            );
        final coordinator = SyncCoordinator(
          syncProgressUseCase: decoratedSync,
          authSessionRepository: sessionRepo,
          profileProgressStore: store,
          connectivityMonitor: connectivity,
          onSyncCompleted: (_, output) => completedOutputs.add(output),
        );
        addTearDown(() async {
          coordinator.dispose();
          await connectivity.dispose();
        });

        final recordUseCase = PostResultSyncDecorator(
          inner: RecordGameResultUseCase(progressRepository: scopedRepo),
          onGameResultRecorded: coordinator.onGameResultRecorded,
        );

        // When — Game completes with a new best score while network call is blocked
        final recorded = await recordUseCase(
          const RecordGameResultInput(
            gameId: 'hexa_lines',
            progressModel: _HighScoreProgressModel(),
            score: Score(1250),
            status: GameStatus.lost,
            moveCount: 15,
          ),
        );

        // Then — Gameplay return is immediate (non-blocking) even while sync is blocked
        expect(recorded.isNewBest, isTrue);
        expect(recorded.progress.bestScore, equals(1250));
        expect(syncGate.isCompleted, isFalse);

        // Let the offline sync attempt complete
        syncGate.complete();
        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);

        expect(completedOutputs.last.status, equals(SyncProgressStatus.offline));
        expect(
          (await store.getPendingSync('acc_alice'))['hexa_lines']?.bestScore,
          equals(1250),
        );

        // When — Connectivity emits offline (`false`) — ignored without extra API calls
        final fetchesBeforeOfflineEvent = syncApi.fetchCallCount;
        connectivity.emitOffline();
        await Future<void>.delayed(Duration.zero);
        expect(syncApi.fetchCallCount, equals(fetchesBeforeOfflineEvent));

        // When — Network returns and IConnectivityMonitor emits online (`true`)
        syncApi.fetchError = null;
        connectivity.emitOnline();
        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);

        // Then — Pending progress automatically pushed and marked synced (`AC-016-3`)
        expect(completedOutputs.last.status, equals(SyncProgressStatus.synced));
        expect(syncApi.remoteSnapshot['hexa_lines']?.bestScore, equals(1250));
        expect(await store.getPendingSync('acc_alice'), isEmpty);

        // When — App resumes with zero pending changes -> no redundant sync call
        final fetchesBeforeIdleResume = syncApi.fetchCallCount;
        final idleResumeOutput = await coordinator.onAppResumed();
        expect(idleResumeOutput, isNull);
        expect(syncApi.fetchCallCount, equals(fetchesBeforeIdleResume));

        // When — Another offline new record (e.g. abandon with new record `UC-009`)
        //        is recorded, then foreground resume triggers automatic retry
        syncApi.fetchError = const NetworkUnavailableException();
        await recordUseCase(
          const RecordGameResultInput(
            gameId: 'hexa_merge',
            progressModel: _HighScoreProgressModel(),
            score: Score(4096),
            status: GameStatus.lost,
            moveCount: 30,
          ),
        );
        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);
        expect(
          (await store.getPendingSync('acc_alice'))['hexa_merge']?.bestScore,
          equals(4096),
        );

        syncApi.fetchError = null;
        final resumedOutput = await coordinator.onAppResumed();

        // Then — Foreground resume pushes pending record cleanly
        expect(resumedOutput, isNotNull);
        expect(resumedOutput!.status, equals(SyncProgressStatus.synced));
        expect(syncApi.remoteSnapshot['hexa_merge']?.bestScore, equals(4096));
        expect(await store.getPendingSync('acc_alice'), isEmpty);
      },
    );

    test(
      'should_skip_background_triggers_without_session_expiry_when_playing_as_guest',
      () async {
        // Given — Guest mode (no AuthSession)
        final sessionRepo = FakeAuthSessionRepository();
        final store = FakeProfileProgressStore();
        final syncApi = FakeProgressSyncApiClient();
        var expiredCount = 0;
        final decoratedSync =
            AuthenticatedUseCaseDecorator<NoParams, SyncProgressOutput>(
              inner: SyncProgressUseCase(
                authSessionRepository: sessionRepo,
                profileProgressStore: store,
                progressSyncApiClient: syncApi,
              ),
              authSessionRepository: sessionRepo,
              onSessionExpired: () => expiredCount += 1,
              nowUtc: () => fixedNow,
            );
        final coordinator = SyncCoordinator(
          syncProgressUseCase: decoratedSync,
          authSessionRepository: sessionRepo,
          profileProgressStore: store,
        );
        addTearDown(coordinator.dispose);

        // When — Multiple background triggers fire while Guest
        expect(await coordinator.onGameResultRecorded(), isNull);
        expect(await coordinator.onAppResumed(), isNull);
        expect(await coordinator.onConnectivityRegained(), isNull);
        expect(await coordinator.onSessionRestored(), isNull);

        // Then — Zero API calls and zero false session-expired notifications
        expect(syncApi.fetchCallCount, equals(0));
        expect(expiredCount, equals(0));
      },
    );

    test(
      'should_coalesce_overlapping_triggers_into_single_follow_up_pass_without_concurrent_writes_when_sync_in_flight',
      () async {
        // Given — Active sync paused at fetchGate while multiple overlapping triggers arrive
        final sessionRepo = FakeAuthSessionRepository(initial: aliceSession);
        final store = FakeProfileProgressStore(
          initialByProfile: <String, Map<String, Progress>>{
            'acc_alice': <String, Progress>{
              'hexa_lines': Progress.highScore('hexa_lines', 500),
            },
          },
          initialPendingSync: <String, Set<String>>{
            'acc_alice': <String>{'hexa_lines'},
          },
        );
        final firstGate = Completer<void>();
        final syncApi = FakeProgressSyncApiClient(fetchGate: firstGate);
        final tracker = _ConcurrencyTrackingUseCase<NoParams, SyncProgressOutput>(
          AuthenticatedUseCaseDecorator<NoParams, SyncProgressOutput>(
            inner: SyncProgressUseCase(
              authSessionRepository: sessionRepo,
              profileProgressStore: store,
              progressSyncApiClient: syncApi,
            ),
            authSessionRepository: sessionRepo,
            nowUtc: () => fixedNow,
          ),
        );
        final coordinator = SyncCoordinator(
          syncProgressUseCase: tracker,
          authSessionRepository: sessionRepo,
          profileProgressStore: store,
        );
        addTearDown(coordinator.dispose);

        // When — Pass 1 starts and suspends; 4 overlapping triggers arrive + new local record
        final firstPass = coordinator.onLoggedIn();
        await Future<void>.delayed(Duration.zero);
        expect(coordinator.isSyncing, isTrue);

        // Simulate a newer local score saved while Pass 1 is already in flight
        await store.saveForProfile(
          'acc_alice',
          Progress.highScore('hexa_lines', 1800),
          pendingSync: true,
        );
        final secondTrigger = coordinator.onGameResultRecorded();
        final thirdTrigger = coordinator.onAppResumed();
        final fourthTrigger = coordinator.onConnectivityRegained();
        final fifthTrigger = coordinator.syncNow();

        // Release Pass 1
        firstGate.complete();
        final results = await Future.wait<SyncProgressOutput?>(<Future<SyncProgressOutput?>>[
          firstPass,
          secondTrigger,
          thirdTrigger,
          fourthTrigger,
          fifthTrigger,
        ]);

        // Then — Strict mutual exclusion (maxConcurrent == 1), coalesced to 2 passes total
        expect(tracker.maxConcurrent, equals(1));
        expect(tracker.invocationCount, equals(2));
        expect(results.first?.status, equals(SyncProgressStatus.synced));
        expect(results.last?.status, equals(SyncProgressStatus.synced));
        expect(syncApi.remoteSnapshot['hexa_lines']?.bestScore, equals(1800));
        expect(
          (await store.getAllForProfile('acc_alice'))['hexa_lines']?.bestScore,
          equals(1800),
        );
        expect(await store.getPendingSync('acc_alice'), isEmpty);
      },
    );

    test(
      'should_clear_session_preserve_progress_and_notify_expiry_without_unhandled_error_when_background_sync_hits_401',
      () async {
        // Given — Backend revokes token with HTTP 401 during a background trigger (`UC-014 A2`, `UC-016 E2`)
        final sessionRepo = FakeAuthSessionRepository(initial: aliceSession);
        final store = FakeProfileProgressStore(
          initialByProfile: <String, Map<String, Progress>>{
            'acc_alice': <String, Progress>{
              'hexa_lines': Progress.highScore('hexa_lines', 3100),
            },
          },
          initialPendingSync: <String, Set<String>>{
            'acc_alice': <String>{'hexa_lines'},
          },
        );
        final syncApi = FakeProgressSyncApiClient(
          fetchError: const SessionExpiredException(),
        );
        var sessionExpiredNotifications = 0;
        final decoratedSync =
            AuthenticatedUseCaseDecorator<NoParams, SyncProgressOutput>(
              inner: SyncProgressUseCase(
                authSessionRepository: sessionRepo,
                profileProgressStore: store,
                progressSyncApiClient: syncApi,
              ),
              authSessionRepository: sessionRepo,
              onSessionExpired: () => sessionExpiredNotifications += 1,
              nowUtc: () => fixedNow,
            );
        final connectivity = FakeConnectivityMonitor();
        final coordinator = SyncCoordinator(
          syncProgressUseCase: decoratedSync,
          authSessionRepository: sessionRepo,
          profileProgressStore: store,
          connectivityMonitor: connectivity,
        );
        addTearDown(() async {
          coordinator.dispose();
          await connectivity.dispose();
        });

        // When — Connectivity regain triggers background sync which receives HTTP 401
        final output = await coordinator.onConnectivityRegained();

        // Then — Returns null cleanly (no unhandled throw), session cleared,
        //        local progress preserved, expiry prompt callback invoked once
        expect(output, isNull);
        expect(sessionRepo.current, isNull);
        expect(sessionExpiredNotifications, equals(1));
        expect(
          (await store.getAllForProfile('acc_alice'))['hexa_lines']?.bestScore,
          equals(3100),
        );
        expect(
          (await store.getPendingSync('acc_alice'))['hexa_lines']?.bestScore,
          equals(3100),
        );
      },
    );

    test(
      'should_serialize_pre_logout_sync_with_in_flight_background_sync_when_using_coordinated_use_case',
      () async {
        // Given — Background sync is already in flight when pre-logout sync starts
        final sessionRepo = FakeAuthSessionRepository(initial: aliceSession);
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
        final firstPassGate = Completer<void>();
        final syncApi = FakeProgressSyncApiClient(fetchGate: firstPassGate);
        final tracker =
            _ConcurrencyTrackingUseCase<NoParams, SyncProgressOutput>(
              SyncProgressUseCase(
                authSessionRepository: sessionRepo,
                profileProgressStore: store,
                progressSyncApiClient: syncApi,
              ),
            );
        final coordinator = SyncCoordinator(
          syncProgressUseCase: tracker,
          authSessionRepository: sessionRepo,
          profileProgressStore: store,
        );
        addTearDown(coordinator.dispose);

        final logoutUseCase = LogoutUseCase(
          authSessionRepository: sessionRepo,
          profileProgressStore: store,
          syncProgressUseCase: coordinator.asSyncUseCase(),
        );

        // When — Start a background sync, then request logout while it is active
        final backgroundFuture = coordinator.onAppResumed();
        await Future<void>.delayed(Duration.zero);
        expect(coordinator.isSyncing, isTrue);

        final logoutFuture = logoutUseCase(const LogoutInput());
        await Future<void>.delayed(Duration.zero);

        // Pre-logout sync must not overlap with the active background sync pass
        expect(tracker.maxConcurrent, equals(1));

        firstPassGate.complete();
        await backgroundFuture;
        final logoutResult = await logoutFuture;

        // Then — Zero concurrent executions, synced cleanly, session cleared
        expect(tracker.maxConcurrent, equals(1));
        expect(logoutResult.isSignedOut, isTrue);
        expect(logoutResult.syncedBeforeLogout, isTrue);
        expect(sessionRepo.current, isNull);
        expect(syncApi.remoteSnapshot['hexa_lines']?.bestScore, equals(900));
      },
    );

    test(
      'should_propagate_session_expired_through_coordinated_use_case_when_pre_logout_sync_hits_401',
      () async {
        // Given
        final sessionRepo = FakeAuthSessionRepository(initial: aliceSession);
        final store = FakeProfileProgressStore(
          initialByProfile: <String, Map<String, Progress>>{
            'acc_alice': <String, Progress>{
              'hexa_lines': Progress.highScore('hexa_lines', 700),
            },
          },
          initialPendingSync: <String, Set<String>>{
            'acc_alice': <String>{'hexa_lines'},
          },
        );
        final syncApi = FakeProgressSyncApiClient(
          fetchError: const SessionExpiredException(),
        );
        final decoratedSync =
            AuthenticatedUseCaseDecorator<NoParams, SyncProgressOutput>(
              inner: SyncProgressUseCase(
                authSessionRepository: sessionRepo,
                profileProgressStore: store,
                progressSyncApiClient: syncApi,
              ),
              authSessionRepository: sessionRepo,
              nowUtc: () => fixedNow,
            );
        final coordinator = SyncCoordinator(
          syncProgressUseCase: decoratedSync,
          authSessionRepository: sessionRepo,
          profileProgressStore: store,
        );
        addTearDown(coordinator.dispose);
        final logoutUseCase = LogoutUseCase(
          authSessionRepository: sessionRepo,
          profileProgressStore: store,
          syncProgressUseCase: coordinator.asSyncUseCase(),
        );

        // When
        final result = await logoutUseCase(const LogoutInput());

        // Then
        expect(result.isSignedOut, isTrue);
        expect(result.sessionExpired, isTrue);
        expect(sessionRepo.current, isNull);
      },
    );
  });
}
