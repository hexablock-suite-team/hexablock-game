import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_lines/hexa_lines.dart';
import 'package:hexa/infrastructure/persistence/in_memory_progress_repository.dart';
import 'package:hexa/infrastructure/ui/game/hexa_lines_ui_adapter.dart';
import 'package:hexa/infrastructure/ui/game/variant_ui_registry.dart';
import 'package:hexa/infrastructure/ui/home/home_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../_support/fakes/fake_auth_api_client.dart';
import '../_support/fakes/fake_auth_session_repository.dart';
import '../_support/fakes/fake_connectivity_monitor.dart';
import '../_support/fakes/fake_progress_sync_api_client.dart';
import '../_support/fakes/fake_seed_generator.dart';
import '../_support/robots/auth_robot.dart';
import '../_support/robots/game_robot.dart';

/// 4-cell Y-shaped piece that fits once at `(0, 0)` on a radius-1 board
/// (7 cells), completes zero lines, and triggers immediate `GameStatus.lost`
/// with score 4 so `RecordGameResultUseCase` executes deterministically.
final Piece<HexColor> _oneMoveDefeatPiece = Piece<HexColor>(<Coord, HexColor>{
  const Coord(0, 0): HexColor.red,
  const Coord(1, -1): HexColor.red,
  const Coord(0, 1): HexColor.red,
  const Coord(-1, 0): HexColor.red,
});

VariantUiRegistry _defeatUiRegistry() {
  final factory = HexaLinesFactory(
    boardRadius: 1,
    catalog: <Piece<HexColor>>[_oneMoveDefeatPiece],
  );
  return VariantUiRegistry()..register(HexaLinesUiAdapter(factory: factory));
}

void main() {
  const aliceSession = AuthSession(
    accessToken: 'jwt-alice-123',
    account: Account(
      id: 'acc_alice',
      username: 'AliceHex',
      email: 'alice@example.com',
    ),
  );

  group('Automatic background sync triggers (UC-012, UC-013, UC-015, UC-016)', () {
    testWidgets(
      'should_auto_sync_cloud_progress_onto_home_and_flip_online_when_player_signs_in',
      (tester) async {
        // Given — Guest has local Hexa Lines score (1200); cloud has higher Hexa Lines (3200) and Hexa Merge (2048)
        final authApi = FakeAuthApiClient(nextSession: aliceSession);
        final sessionRepo = FakeAuthSessionRepository();
        final progressStore = InMemoryProgressRepository(
          initialByProfile: <String, Map<String, Progress>>{
            ProfileIds.guest: <String, Progress>{
              'hexa_lines': Progress.highScore('hexa_lines', 1200),
            },
          },
        );
        final syncApi = FakeProgressSyncApiClient(
          initialRemote: <String, Progress>{
            'hexa_lines': Progress.highScore('hexa_lines', 3200),
            'hexa_merge': Progress.highScore('hexa_merge', 2048),
          },
        );
        final robot = AuthRobot(tester);
        await robot.pumpApp(
          authApiClient: authApi,
          authSessionRepository: sessionRepo,
          profileProgressStore: progressStore,
          progressSyncApiClient: syncApi,
          locale: const Locale('en'),
        );

        // When — Player signs in from Home (`AC-013-1`)
        await robot.openLoginFromHome();
        await robot.signIn(
          identifier: 'alice@example.com',
          password: 'password123',
        );

        // Then — Home automatically displays merged cloud progress and Online pill without manual sync
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(
          find.descendant(
            of: robot.home.connectionStatusPill,
            matching: find.text('Online'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: robot.home.variantCard('hexa_lines'),
            matching: find.text('Best score: 3200'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: robot.home.variantCard('hexa_merge'),
            matching: find.text('Best score: 2048'),
          ),
          findsOneWidget,
        );
        expect(await progressStore.getPendingSync('acc_alice'), isEmpty);
      },
    );

    testWidgets(
      'should_stay_signed_in_open_home_and_keep_migrated_pending_progress_when_network_drops_after_register',
      (tester) async {
        // Given — Register succeeds, but sync endpoint drops offline immediately (`UC-012`)
        final authApi = FakeAuthApiClient(nextSession: aliceSession);
        final sessionRepo = FakeAuthSessionRepository();
        final progressStore = InMemoryProgressRepository(
          initialByProfile: <String, Map<String, Progress>>{
            ProfileIds.guest: <String, Progress>{
              'hexa_lines': Progress.highScore('hexa_lines', 1950),
            },
          },
        );
        final syncApi = FakeProgressSyncApiClient(
          fetchError: const NetworkUnavailableException(),
        );
        final robot = AuthRobot(tester);
        await robot.pumpApp(
          authApiClient: authApi,
          authSessionRepository: sessionRepo,
          profileProgressStore: progressStore,
          progressSyncApiClient: syncApi,
          locale: const Locale('en'),
        );

        // When — Guest registers an Account
        await robot.openLoginFromHome();
        await robot.tapCreateAccountFromLogin();
        await robot.register(
          username: 'AliceHex',
          email: 'alice@example.com',
          password: 'password123',
        );

        // Then — Home opens cleanly while signed in as AliceHex, Offline pill shown, pending_sync = true
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(
          find.descendant(
            of: robot.home.playerIdentity,
            matching: find.text('AliceHex'),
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
            matching: find.text('Best score: 1950'),
          ),
          findsOneWidget,
        );
        expect(
          (await progressStore.getPendingSync('acc_alice'))['hexa_lines']
              ?.bestScore,
          equals(1950),
        );
      },
    );

    testWidgets(
      'should_restore_cloud_progress_automatically_on_startup_when_local_storage_is_empty',
      (tester) async {
        // Given — Valid persisted AuthSession with empty local storage and remote cloud records (`AC-015-2`)
        final sessionRepo = FakeAuthSessionRepository(initial: aliceSession);
        final progressStore = InMemoryProgressRepository();
        final syncApi = FakeProgressSyncApiClient(
          initialRemote: <String, Progress>{
            'hexa_lines': Progress.highScore('hexa_lines', 5400),
          },
        );
        final robot = AuthRobot(tester);

        // When — App launches and restores AuthSession
        await robot.pumpApp(
          authSessionRepository: sessionRepo,
          profileProgressStore: progressStore,
          progressSyncApiClient: syncApi,
          locale: const Locale('en'),
        );

        // Then — Cloud score restored locally and shown on Home with Online pill
        expect(
          find.descendant(
            of: robot.home.playerIdentity,
            matching: find.text('AliceHex'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: robot.home.connectionStatusPill,
            matching: find.text('Online'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: robot.home.variantCard('hexa_lines'),
            matching: find.text('Best score: 5400'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'should_sync_offline_game_completion_automatically_and_update_home_and_settings_when_connectivity_returns',
      (tester) async {
        // Given — Signed-in player currently offline (`UC-004`, `AC-016-3`)
        final sessionRepo = FakeAuthSessionRepository(initial: aliceSession);
        final progressStore = InMemoryProgressRepository();
        final syncApi = FakeProgressSyncApiClient(
          fetchError: const NetworkUnavailableException(),
        );
        final connectivity = FakeConnectivityMonitor();
        addTearDown(connectivity.dispose);

        final gameRobot = GameRobot(tester);
        final authRobot = AuthRobot(tester);
        await gameRobot.pumpApp(
          authSessionRepository: sessionRepo,
          profileProgressStore: progressStore,
          progressSyncApiClient: syncApi,
          connectivityMonitor: connectivity,
          seedGenerator: FakeSeedGenerator(const [101]),
          uiRegistry: _defeatUiRegistry(),
          locale: const Locale('en'),
        );

        // When — Player opens Hexa Lines and completes a match offline with new best score 4
        await gameRobot.openVariantFromHome('hexa_lines');
        await gameRobot.placePieceByTap(0, const Coord(0, 0));
        await tester.pumpAndSettle();

        // Then — Game Over overlay renders cleanly (never blocked) and record stays pending locally
        expect(gameRobot.gameOverOverlay, findsOneWidget);
        expect(
          (await progressStore.getPendingSync('acc_alice'))['hexa_lines']
              ?.bestScore,
          equals(4),
        );

        // When — Return to Home; Offline pill and score 4 are displayed
        await gameRobot.tapOverlayHome();
        expect(
          find.descendant(
            of: gameRobot.home.connectionStatusPill,
            matching: find.text('Offline'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: gameRobot.home.variantCard('hexa_lines'),
            matching: find.text('Best score: 4'),
          ),
          findsOneWidget,
        );

        // Open Settings -> displays offline-pending status
        await authRobot.settings.openFromHome();
        expect(
          find.descendant(
            of: authRobot.settings.syncStatus,
            matching: find.text('Offline — unsynced progress pending'),
          ),
          findsOneWidget,
        );

        // When — Device regains connectivity while Settings is open (`AC-016-3`)
        syncApi.fetchError = null;
        connectivity.emitOnline();
        await tester.pumpAndSettle();

        // Then — Settings automatically updates to synced, server received score 4, pending cleared
        expect(
          find.descendant(
            of: authRobot.settings.syncStatus,
            matching: find.text('Cloud progress synced'),
          ),
          findsOneWidget,
        );
        expect(syncApi.remoteSnapshot['hexa_lines']?.bestScore, equals(4));
        expect(await progressStore.getPendingSync('acc_alice'), isEmpty);

        // When — Return to Home -> ConnectionStatusPill is now Online
        await authRobot.settings.tapBack();
        expect(
          find.descendant(
            of: gameRobot.home.connectionStatusPill,
            matching: find.text('Online'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'should_retry_pending_sync_and_flip_online_when_app_resumes_to_foreground',
      (tester) async {
        // Given — Signed-in player starts offline with pending local progress (`UC-016 E1`)
        final sessionRepo = FakeAuthSessionRepository(initial: aliceSession);
        final progressStore = InMemoryProgressRepository();
        await progressStore.saveForProfile(
          'acc_alice',
          Progress.highScore('hexa_merge', 1024),
          pendingSync: true,
        );
        final syncApi = FakeProgressSyncApiClient(
          fetchError: const NetworkUnavailableException(),
        );
        final robot = GameRobot(tester);
        await robot.pumpApp(
          authSessionRepository: sessionRepo,
          profileProgressStore: progressStore,
          progressSyncApiClient: syncApi,
          locale: const Locale('en'),
        );
        expect(
          find.descendant(
            of: robot.home.connectionStatusPill,
            matching: find.text('Offline'),
          ),
          findsOneWidget,
        );

        // When — Network recovers and app resumes from background (`AppLifecycleState.resumed`)
        syncApi.fetchError = null;
        await robot.sendAppToBackground();
        await robot.bringAppToForeground();

        // Then — Pending progress synced to cloud and Home pill flipped to Online
        expect(syncApi.remoteSnapshot['hexa_merge']?.bestScore, equals(1024));
        expect(await progressStore.getPendingSync('acc_alice'), isEmpty);
        expect(
          find.descendant(
            of: robot.home.connectionStatusPill,
            matching: find.text('Online'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'should_clear_session_preserve_progress_and_show_session_expired_banner_when_background_sync_returns_401',
      (tester) async {
        // Given — Signed-in player starts offline with pending progress; later token is revoked (`401`)
        final sessionRepo = FakeAuthSessionRepository(initial: aliceSession);
        final progressStore = InMemoryProgressRepository();
        await progressStore.saveForProfile(
          'acc_alice',
          Progress.highScore('hexa_lines', 2600),
          pendingSync: true,
        );
        final syncApi = FakeProgressSyncApiClient(
          fetchError: const NetworkUnavailableException(),
        );
        final connectivity = FakeConnectivityMonitor();
        addTearDown(connectivity.dispose);

        final robot = AuthRobot(tester);
        await robot.pumpApp(
          authSessionRepository: sessionRepo,
          profileProgressStore: progressStore,
          progressSyncApiClient: syncApi,
          connectivityMonitor: connectivity,
          locale: const Locale('en'),
        );
        expect(
          find.descendant(
            of: robot.home.playerIdentity,
            matching: find.text('AliceHex'),
          ),
          findsOneWidget,
        );

        // When — Connectivity returns and background sync encounters HTTP 401 (`UC-014 A2`, `UC-016 E2`)
        syncApi.fetchError = const SessionExpiredException();
        connectivity.emitOnline();
        await tester.pumpAndSettle();

        // Then — AuthSession cleared, local progress preserved, Home shows Guest + Session expired banner
        expect(sessionRepo.current, isNull);
        expect(
          (await progressStore.getAllForProfile('acc_alice'))['hexa_lines']
              ?.bestScore,
          equals(2600),
        );
        expect(
          find.descendant(
            of: robot.home.playerIdentity,
            matching: find.text('Guest'),
          ),
          findsOneWidget,
        );
        expect(robot.home.sessionExpiredBanner, findsOneWidget);
        expect(find.text('Session expired'), findsOneWidget);
      },
    );
  });
}
