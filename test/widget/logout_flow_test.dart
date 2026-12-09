import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/infrastructure/persistence/in_memory_progress_repository.dart';
import 'package:material_ui/material_ui.dart';

import '../_support/fakes/fake_auth_api_client.dart';
import '../_support/fakes/fake_auth_session_repository.dart';
import '../_support/fakes/fake_progress_sync_api_client.dart';
import '../_support/mothers/session_mother.dart';
import '../_support/robots/auth_robot.dart';

void main() {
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

  group('Sign Out flow (UC-014, AC-014-1, UC-014 A1, AC-013-3)', () {
    testWidgets(
      'should_sync_pending_progress_clear_session_and_return_to_guest_home_when_signing_out_online',
      (tester) async {
        // Given — Signed-in Alice with pending unsynced score, Guest has own score, backend online (AC-014-1)
        final sessionRepo = FakeAuthSessionRepository(initial: aliceSession);
        final progressStore = InMemoryProgressRepository(
          initialByProfile: <String, Map<String, Progress>>{
            ProfileIds.guest: <String, Progress>{
              'hexa_lines': Progress.highScore('hexa_lines', 250),
            },
          },
        );
        await progressStore.saveForProfile(
          'acc_alice',
          Progress.highScore('hexa_lines', 4800),
          pendingSync: true,
        );
        final syncGate = Completer<void>();
        final syncApi = FakeProgressSyncApiClient(
          // Start offline so startup auto-sync leaves Alice's 4800 pending
          // until the pre-logout sync runs on Sign out.
          fetchError: const NetworkUnavailableException(),
        );
        final robot = AuthRobot(tester);
        await robot.pumpApp(
          authSessionRepository: sessionRepo,
          profileProgressStore: progressStore,
          progressSyncApiClient: syncApi,
          locale: const Locale('en'),
        );

        // Home initially shows AliceHex and Alice's score
        expect(
          find.descendant(
            of: robot.home.playerIdentity,
            matching: find.text('AliceHex'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: robot.home.variantCard('hexa_lines'),
            matching: find.text('Best score: 4800'),
          ),
          findsOneWidget,
        );

        // When — Open Settings, bring backend online with gate, and tap Sign out
        await robot.settings.openFromHome();
        syncApi.fetchError = null;
        syncApi.fetchGate = syncGate;
        await robot.settings.tapSignOut(settle: false);
        await tester.pump();

        // While pre-logout sync is in flight, button is disabled
        expect(
          tester
              .widget<ButtonStyleButton>(robot.settings.signOutButton)
              .onPressed,
          isNull,
        );

        // Complete pre-logout sync
        syncGate.complete();
        await tester.pumpAndSettle();

        // Then — Pending progress synced, session cleared, navigated back to Home showing Guest + Offline + Guest progress
        expect(sessionRepo.current, isNull);
        expect(
          syncApi.remoteSnapshot['hexa_lines'],
          equals(Progress.highScore('hexa_lines', 4800)),
        );
        expect(await progressStore.getPendingSync('acc_alice'), isEmpty);
        expect(robot.settings.settingsScreen, findsNothing);
        expect(
          find.descendant(
            of: robot.home.playerIdentity,
            matching: find.text('Guest'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: robot.home.connectionStatusPill,
            matching: find.text('Offline'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: robot.home.variantCard('hexa_lines'),
            matching: find.text('Best score: 250'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'should_warn_when_signing_out_offline_with_pending_progress_and_complete_sign_out_when_confirmed',
      (tester) async {
        // Given — Signed-in Alice offline with pending unsynced progress (UC-014 A1)
        final sessionRepo = FakeAuthSessionRepository(initial: aliceSession);
        final progressStore = InMemoryProgressRepository();
        await progressStore.saveForProfile(
          'acc_alice',
          Progress.highScore('hexa_lines', 3900),
          pendingSync: true,
        );
        final syncApi = FakeProgressSyncApiClient(
          fetchError: const NetworkUnavailableException(),
        );
        final robot = AuthRobot(tester);
        await robot.pumpApp(
          authSessionRepository: sessionRepo,
          profileProgressStore: progressStore,
          progressSyncApiClient: syncApi,
          locale: const Locale('en'),
        );

        // When — Open Settings and tap Sign out while offline
        await robot.settings.openFromHome();
        await robot.settings.tapSignOut();

        // Then — Localized unsynced confirmation dialog appears
        expect(robot.settings.unsyncedSignOutDialog, findsOneWidget);
        expect(find.text('Unsynced progress'), findsOneWidget);
        expect(find.text('Cancel'), findsOneWidget);
        expect(find.text('Sign out anyway'), findsOneWidget);

        // When — Cancel keeps player signed in
        await robot.settings.tapUnsyncedSignOutCancel();

        // Then — Still on Settings, still signed in as AliceHex, session intact
        expect(robot.settings.unsyncedSignOutDialog, findsNothing);
        expect(robot.settings.settingsScreen, findsOneWidget);
        expect(robot.settings.accountUsername, findsOneWidget);
        expect(sessionRepo.current, equals(aliceSession));

        // When — Tap Sign out again and Confirm
        await robot.settings.tapSignOut();
        expect(robot.settings.unsyncedSignOutDialog, findsOneWidget);
        await robot.settings.tapUnsyncedSignOutConfirm();

        // Then — Local sign-out completes, returns to Home as Guest/Offline, Alice's isolated local rows remain intact
        expect(sessionRepo.current, isNull);
        expect(robot.settings.settingsScreen, findsNothing);
        expect(
          find.descendant(
            of: robot.home.playerIdentity,
            matching: find.text('Guest'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: robot.home.connectionStatusPill,
            matching: find.text('Offline'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: robot.home.variantCard('hexa_lines'),
            matching: find.text('No record yet'),
          ),
          findsOneWidget,
        );
        expect(
          (await progressStore.getAllForProfile('acc_alice'))['hexa_lines'],
          equals(Progress.highScore('hexa_lines', 3900)),
        );
        expect(
          await progressStore.getPendingSync('acc_alice'),
          containsPair('hexa_lines', Progress.highScore('hexa_lines', 3900)),
        );
      },
    );

    testWidgets(
      'should_isolate_account_a_from_guest_and_account_b_and_recover_when_account_a_signs_back_in',
      (tester) async {
        // Given — Account A has unsynced progress and a saved session while offline (AC-013-3, BR-G5)
        final sessionRepo = FakeAuthSessionRepository(initial: aliceSession);
        final progressStore = InMemoryProgressRepository();
        await progressStore.saveForProfile(
          'acc_alice',
          Progress.highScore('hexa_lines', 6100),
          pendingSync: true,
        );
        final syncApi = FakeProgressSyncApiClient(
          fetchError: const NetworkUnavailableException(),
        );
        final authApi = FakeAuthApiClient(nextSession: bobSession);
        final robot = AuthRobot(tester);
        await robot.pumpApp(
          authSessionRepository: sessionRepo,
          profileProgressStore: progressStore,
          progressSyncApiClient: syncApi,
          authApiClient: authApi,
          initialSavedSessionsByProfile: <String, Map<String, SavedSession<Object?>>>{
            'acc_alice': <String, SavedSession<Object?>>{
              'hexa_lines': SessionMother.hexaLines(score: 500),
            },
          },
          locale: const Locale('en'),
        );

        // Account A sees Resume button and Best score: 6100 on Home
        expect(
          find.descendant(
            of: robot.home.variantActionButton('hexa_lines'),
            matching: find.text('Resume'),
          ),
          findsOneWidget,
        );

        // When — Account A confirms offline Sign Out
        await robot.settings.openFromHome();
        await robot.settings.tapSignOut();
        await robot.settings.tapUnsyncedSignOutConfirm();

        // Then — Guest sees Play (no Resume) and No record yet
        expect(
          find.descendant(
            of: robot.home.variantCard('hexa_lines'),
            matching: find.text('No record yet'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: robot.home.variantActionButton('hexa_lines'),
            matching: find.text('Play'),
          ),
          findsOneWidget,
        );

        // When — Account B signs in on the same device
        await robot.openLoginFromHome();
        await robot.signIn(identifier: 'bob@example.com', password: 'password123');

        // Then — Account B sees only BobHex with zero progress and zero saved session from Account A (AC-013-3)
        expect(
          find.descendant(
            of: robot.home.playerIdentity,
            matching: find.text('BobHex'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: robot.home.variantCard('hexa_lines'),
            matching: find.text('No record yet'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: robot.home.variantActionButton('hexa_lines'),
            matching: find.text('Play'),
          ),
          findsOneWidget,
        );

        // When — Account B signs out and Account A signs back in
        await robot.settings.openFromHome();
        await robot.settings.tapSignOut();
        authApi.nextSession = aliceSession;
        await robot.openLoginFromHome();
        await robot.signIn(
          identifier: 'alice@example.com',
          password: 'password123',
        );

        // Then — Account A's isolated local progress and saved session remain intact and pending sync
        expect(
          find.descendant(
            of: robot.home.playerIdentity,
            matching: find.text('AliceHex'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: robot.home.variantCard('hexa_lines'),
            matching: find.text('Best score: 6100'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: robot.home.variantActionButton('hexa_lines'),
            matching: find.text('Resume'),
          ),
          findsOneWidget,
        );
        expect(
          await progressStore.getPendingSync('acc_alice'),
          containsPair('hexa_lines', Progress.highScore('hexa_lines', 6100)),
        );
      },
    );

    testWidgets(
      'should_render_spanish_sign_out_controls_and_dialog_when_locale_is_spanish',
      (tester) async {
        // Given — Signed-in Alice offline with pending progress in Spanish locale (BR-G2)
        final sessionRepo = FakeAuthSessionRepository(initial: aliceSession);
        final progressStore = InMemoryProgressRepository();
        await progressStore.saveForProfile(
          'acc_alice',
          Progress.highScore('hexa_lines', 1500),
          pendingSync: true,
        );
        final syncApi = FakeProgressSyncApiClient(
          fetchError: const NetworkUnavailableException(),
        );
        final robot = AuthRobot(tester);
        await robot.pumpApp(
          authSessionRepository: sessionRepo,
          profileProgressStore: progressStore,
          progressSyncApiClient: syncApi,
          locale: const Locale('es'),
        );

        // When — Open Settings and tap Spanish Sign out button
        await robot.settings.openFromHome();
        expect(
          find.descendant(
            of: robot.settings.signOutButton,
            matching: find.text('Cerrar sesión'),
          ),
          findsOneWidget,
        );
        await robot.settings.tapSignOut();

        // Then — Spanish confirmation dialog is displayed
        expect(robot.settings.unsyncedSignOutDialog, findsOneWidget);
        expect(find.text('Progreso sin sincronizar'), findsOneWidget);
        expect(find.text('Cancelar'), findsOneWidget);
        expect(find.text('Cerrar sesión igualmente'), findsOneWidget);
      },
    );

    testWidgets(
      'should_always_complete_local_sign_out_when_session_clear_throws',
      (tester) async {
        // Given — AuthSessionRepository.clear throws unexpectedly
        final sessionRepo = FakeAuthSessionRepository(
          initial: aliceSession,
          clearError: StateError('storage unavailable'),
        );
        final robot = AuthRobot(tester);
        await robot.pumpApp(
          authSessionRepository: sessionRepo,
          locale: const Locale('en'),
        );

        // When — Open Settings and tap Sign out
        await robot.settings.openFromHome();
        await robot.settings.tapSignOut();

        // Then — Player still returns to Guest mode on Home and is not trapped
        expect(robot.settings.settingsScreen, findsNothing);
        expect(
          find.descendant(
            of: robot.home.playerIdentity,
            matching: find.text('Guest'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'should_return_to_guest_home_without_trapping_user_when_pre_logout_sync_returns_401',
      (tester) async {
        // Given — Signed-in Alice with pending progress whose token expired (HTTP 401)
        final sessionRepo = FakeAuthSessionRepository(initial: aliceSession);
        final progressStore = InMemoryProgressRepository();
        await progressStore.saveForProfile(
          'acc_alice',
          Progress.highScore('hexa_lines', 2900),
          pendingSync: true,
        );
        final syncApi = FakeProgressSyncApiClient(
          // Start offline so startup auto-sync leaves the session active until
          // pre-logout sync encounters HTTP 401.
          fetchError: const NetworkUnavailableException(),
        );
        final robot = AuthRobot(tester);
        await robot.pumpApp(
          authSessionRepository: sessionRepo,
          profileProgressStore: progressStore,
          progressSyncApiClient: syncApi,
          locale: const Locale('en'),
        );

        // When — Open Settings, revoke token (401), and tap Sign out
        await robot.settings.openFromHome();
        syncApi.fetchError = const SessionExpiredException();
        await robot.settings.tapSignOut();

        // Then — Returned to Guest Home cleanly with session-expired banner and local Alice rows intact
        expect(sessionRepo.current, isNull);
        expect(robot.settings.settingsScreen, findsNothing);
        expect(robot.settings.unsyncedSignOutDialog, findsNothing);
        expect(
          find.descendant(
            of: robot.home.playerIdentity,
            matching: find.text('Guest'),
          ),
          findsOneWidget,
        );
        expect(robot.home.sessionExpiredBanner, findsOneWidget);
        expect(
          (await progressStore.getAllForProfile('acc_alice'))['hexa_lines'],
          equals(Progress.highScore('hexa_lines', 2900)),
        );
      },
    );
  });
}
