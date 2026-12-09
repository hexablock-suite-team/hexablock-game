import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/infrastructure/persistence/in_memory_progress_repository.dart';
import 'package:hexa/infrastructure/ui/auth/login_screen.dart';
import 'package:hexa/infrastructure/ui/home/home_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../_support/fakes/fake_auth_api_client.dart';
import '../_support/fakes/fake_auth_session_repository.dart';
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

  const adminSession = AuthSession(
    accessToken: 'jwt-admin-789',
    account: Account(
      id: 'acc_admin',
      username: 'HexAdmin',
      email: 'admin@example.com',
      role: AccountRole.admin,
    ),
  );

  group('Sign In flow, Home identity navigation, and Settings Account card', () {
    testWidgets(
      'should_open_login_screen_when_guest_taps_home_player_identity_block',
      (tester) async {
        // Given
        final robot = AuthRobot(tester);
        await robot.pumpApp(locale: const Locale('en'));

        // When
        await robot.openLoginFromHome();

        // Then
        expect(robot.loginScreen, findsOneWidget);
        expect(robot.identifierField, findsOneWidget);
        expect(robot.passwordField, findsOneWidget);
        expect(robot.submitButton, findsOneWidget);
        expect(robot.continueAsGuestButton, findsOneWidget);
      },
    );

    testWidgets(
      'should_open_settings_screen_when_signed_in_player_taps_home_player_identity_block',
      (tester) async {
        // Given — Restored authenticated player session
        final robot = AuthRobot(tester);
        await robot.pumpApp(
          authSessionRepository: FakeAuthSessionRepository(
            initial: aliceSession,
          ),
          locale: const Locale('en'),
        );

        // When
        await robot.home.tapPlayerIdentity();

        // Then
        expect(robot.settings.settingsScreen, findsOneWidget);
        expect(robot.settings.accountSection, findsOneWidget);
        expect(
          tester.widget<Text>(robot.settings.accountUsername).data,
          equals('AliceHex'),
        );
        expect(
          tester.widget<Text>(robot.settings.accountEmail).data,
          equals('alice@example.com'),
        );
        expect(robot.settings.signInButton, findsNothing);
      },
    );

    testWidgets(
      'should_authenticate_migrate_guest_progress_and_refresh_home_when_signing_in_with_valid_credentials',
      (tester) async {
        // Given — Guest has 1800 in Hexa Lines; Alice already had 900 in Hexa Lines and 2048 in Hexa Merge
        final api = FakeAuthApiClient(nextSession: aliceSession);
        final sessionRepo = FakeAuthSessionRepository();
        final progressStore = InMemoryProgressRepository(
          initialByProfile: <String, Map<String, Progress>>{
            ProfileIds.guest: <String, Progress>{
              'hexa_lines': Progress.highScore('hexa_lines', 1800),
            },
            'acc_alice': <String, Progress>{
              'hexa_lines': Progress.highScore('hexa_lines', 900),
              'hexa_merge': Progress.highScore('hexa_merge', 2048),
            },
          },
        );
        final robot = AuthRobot(tester);
        await robot.pumpApp(
          authApiClient: api,
          authSessionRepository: sessionRepo,
          profileProgressStore: progressStore,
          locale: const Locale('en'),
        );

        // When — Guest taps identity block and signs in
        await robot.openLoginFromHome();
        await robot.signIn(
          identifier: 'alice@example.com',
          password: 'password123',
        );

        // Then — Returned to Home with AliceHex username and monotonically merged progress
        expect(robot.loginScreen, findsNothing);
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
            of: robot.home.variantCard('hexa_lines'),
            matching: find.text('Best score: 1800'),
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
        expect(sessionRepo.current, equals(aliceSession));
        expect(await progressStore.getAllForProfile(ProfileIds.guest), isEmpty);
        final pending = await progressStore.getPendingSync('acc_alice');
        expect(pending.containsKey('hexa_lines'), isTrue);
      },
    );

    testWidgets(
      'should_show_validation_errors_without_calling_api_when_submitting_blank_login_form',
      (tester) async {
        // Given
        final api = FakeAuthApiClient(nextSession: aliceSession);
        final robot = AuthRobot(tester);
        await robot.pumpApp(authApiClient: api, locale: const Locale('en'));
        await robot.openLoginFromHome();

        // When
        await robot.tapSubmit();

        // Then
        expect(find.text('Enter your email or username.'), findsOneWidget);
        expect(find.text('Enter your password.'), findsOneWidget);
        expect(api.loginCallCount, equals(0));
      },
    );

    testWidgets(
      'should_show_generic_invalid_credentials_error_and_keep_guest_when_server_returns_401',
      (tester) async {
        // Given
        final api = FakeAuthApiClient(
          loginError: const InvalidCredentialsException(),
        );
        final sessionRepo = FakeAuthSessionRepository();
        final robot = AuthRobot(tester);
        await robot.pumpApp(
          authApiClient: api,
          authSessionRepository: sessionRepo,
          locale: const Locale('en'),
        );
        await robot.openLoginFromHome();

        // When
        await robot.signIn(
          identifier: 'unknown@example.com',
          password: 'wrong-password',
        );

        // Then — Generic non-enumerating error displayed, still on LoginScreen, no session created
        expect(robot.loginScreen, findsOneWidget);
        expect(robot.loginErrorBanner, findsOneWidget);
        expect(
          find.descendant(
            of: robot.loginErrorBanner,
            matching: find.textContaining('Invalid credentials'),
          ),
          findsOneWidget,
        );
        expect(sessionRepo.current, isNull);
      },
    );

    testWidgets(
      'should_show_offline_notice_and_preserve_guest_progress_when_backend_is_unconfigured_or_offline',
      (tester) async {
        // Given — Default unconfigured API client (API_BASE_URL unset) + local Guest progress
        final progressStore = InMemoryProgressRepository(
          initialByProfile: <String, Map<String, Progress>>{
            ProfileIds.guest: <String, Progress>{
              'hexa_lines': Progress.highScore('hexa_lines', 640),
            },
          },
        );
        final robot = AuthRobot(tester);
        await robot.pumpApp(
          profileProgressStore: progressStore,
          locale: const Locale('en'),
        );
        await robot.openLoginFromHome();

        // When — Attempt to sign in without backend configured
        await robot.signIn(identifier: 'AliceHex', password: 'password123');

        // Then — Non-blocking connectivity notice shown
        expect(robot.loginErrorBanner, findsOneWidget);
        expect(
          find.descendant(
            of: robot.loginErrorBanner,
            matching: find.textContaining('Could not reach the server'),
          ),
          findsOneWidget,
        );

        // When — Player chooses Continue as Guest
        await robot.tapContinueAsGuest();

        // Then — Returned to Home as Guest with Guest progress untouched
        expect(robot.loginScreen, findsNothing);
        expect(
          find.descendant(
            of: robot.home.playerIdentity,
            matching: find.text('Guest'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: robot.home.variantCard('hexa_lines'),
            matching: find.text('Best score: 640'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'should_disable_submit_button_and_show_progress_indicator_when_login_is_in_flight',
      (tester) async {
        // Given
        final gate = Completer<void>();
        final api = FakeAuthApiClient(
          nextSession: aliceSession,
          loginGate: gate,
        );
        final robot = AuthRobot(tester);
        await robot.pumpApp(authApiClient: api, locale: const Locale('en'));
        await robot.openLoginFromHome();

        // When — Start submitting without completing gate
        await robot.signIn(
          identifier: 'AliceHex',
          password: 'password123',
          settle: false,
        );

        // Then — Submit button disabled with spinner
        final button = tester.widget<FilledButton>(robot.submitButton);
        expect(button.onPressed, isNull);
        expect(
          find.descendant(
            of: robot.submitButton,
            matching: find.byType(CircularProgressIndicator),
          ),
          findsOneWidget,
        );

        // Cleanup — Finish request cleanly
        gate.complete();
        await tester.pumpAndSettle();
        expect(robot.loginScreen, findsNothing);
      },
    );

    testWidgets(
      'should_redirect_cleanly_without_duplicate_session_when_opening_login_while_already_authenticated',
      (tester) async {
        // Given — Already authenticated player
        final api = FakeAuthApiClient(nextSession: aliceSession);
        final sessionRepo = FakeAuthSessionRepository(initial: aliceSession);
        final robot = AuthRobot(tester);
        await robot.pumpApp(
          authApiClient: api,
          authSessionRepository: sessionRepo,
          locale: const Locale('en'),
        );

        // When — LoginScreen is pushed directly despite an active session (`UC-013 A1`)
        final homeContext = tester.element(find.byType(HomeScreen));
        unawaited(
          Navigator.of(homeContext).push<void>(
            MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
          ),
        );
        await tester.pumpAndSettle();

        // Then — Redirected/popped cleanly back to Home with zero API calls
        expect(robot.loginScreen, findsNothing);
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(api.loginCallCount, equals(0));
        expect(sessionRepo.saveCount, equals(0));
      },
    );

    testWidgets(
      'should_sign_in_admin_account_and_show_username_without_admin_controls_when_role_is_admin',
      (tester) async {
        // Given
        final api = FakeAuthApiClient(nextSession: adminSession);
        final robot = AuthRobot(tester);
        await robot.pumpApp(authApiClient: api, locale: const Locale('en'));

        // When
        await robot.openLoginFromHome();
        await robot.signIn(
          identifier: 'admin@example.com',
          password: 'admin-password',
        );

        // Then — Home displays HexAdmin with no admin panel/controls
        expect(
          find.descendant(
            of: robot.home.playerIdentity,
            matching: find.text('HexAdmin'),
          ),
          findsOneWidget,
        );
        expect(find.textContaining('Admin panel'), findsNothing);

        // When — Open Settings
        await robot.home.tapPlayerIdentity();

        // Then — Settings shows normal Account info with no admin controls
        expect(
          tester.widget<Text>(robot.settings.accountUsername).data,
          equals('HexAdmin'),
        );
        expect(
          tester.widget<Text>(robot.settings.accountEmail).data,
          equals('admin@example.com'),
        );
      },
    );

    testWidgets(
      'should_display_account_card_in_settings_and_allow_sign_in_from_settings_when_guest',
      (tester) async {
        // Given
        final api = FakeAuthApiClient(nextSession: aliceSession);
        final robot = AuthRobot(tester);
        await robot.pumpApp(authApiClient: api, locale: const Locale('en'));

        // When — Open Settings as Guest
        await robot.settings.openFromHome();

        // Then — Account card shows Guest status and Sign In button
        expect(robot.settings.accountSection, findsOneWidget);
        expect(robot.settings.signInButton, findsOneWidget);

        // When — Tap Sign In and authenticate
        await robot.settings.tapSignIn();
        expect(robot.loginScreen, findsOneWidget);
        await robot.signIn(
          identifier: 'alice@example.com',
          password: 'password123',
        );

        // Then — Returned to Settings showing signed-in Account username and email
        expect(robot.settings.settingsScreen, findsOneWidget);
        expect(
          tester.widget<Text>(robot.settings.accountUsername).data,
          equals('AliceHex'),
        );
        expect(
          tester.widget<Text>(robot.settings.accountEmail).data,
          equals('alice@example.com'),
        );
      },
    );

    testWidgets(
      'should_localize_login_screen_and_settings_account_card_in_spanish_when_locale_is_es',
      (tester) async {
        // Given
        final api = FakeAuthApiClient(
          loginError: const InvalidCredentialsException(),
        );
        final robot = AuthRobot(tester);
        await robot.pumpApp(authApiClient: api, locale: const Locale('es'));

        // When — Check Settings Account card in Spanish
        await robot.settings.openFromHome();
        expect(find.text('Cuenta'), findsOneWidget);
        expect(find.text('Jugando como invitado'), findsOneWidget);
        expect(find.text('Iniciar sesión'), findsOneWidget);

        // When — Open LoginScreen from Settings and submit empty then invalid credentials
        await robot.settings.tapSignIn();
        expect(find.text('Correo o usuario'), findsOneWidget);
        expect(find.text('Contraseña'), findsOneWidget);
        expect(find.text('Continuar como invitado'), findsOneWidget);

        await robot.tapSubmit();
        expect(find.text('Ingresa tu correo o usuario.'), findsOneWidget);
        expect(find.text('Ingresa tu contraseña.'), findsOneWidget);

        await robot.signIn(identifier: 'AliceHex', password: 'wrong');
        expect(
          find.textContaining('Credenciales inválidas'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'should_show_dedicated_login_validation_error_when_backend_returns_400',
      (tester) async {
        // Given
        final api = FakeAuthApiClient(
          loginError: const ApiValidationException(message: 'Invalid payload'),
        );
        final robot = AuthRobot(tester);
        await robot.pumpApp(authApiClient: api);

        // When
        await robot.openLoginFromHome();
        await robot.signIn(identifier: 'AliceHex', password: 'password123');

        // Then
        expect(robot.loginErrorBanner, findsOneWidget);
        expect(
          find.text('Check your email, username, and password and try again.'),
          findsOneWidget,
        );
        expect(find.text('Enter your email or username.'), findsNothing);
      },
    );

    testWidgets(
      'should_render_login_screen_without_overflow_when_viewport_is_compact_landscape',
      (tester) async {
        // Given
        tester.view.physicalSize = const Size(640, 320);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final robot = AuthRobot(tester);
        await robot.pumpApp(locale: const Locale('es'));

        // When
        await robot.openLoginFromHome();

        // Then
        expect(robot.loginScreen, findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
