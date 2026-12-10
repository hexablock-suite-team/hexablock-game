import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/infrastructure/persistence/in_memory_progress_repository.dart';
import 'package:hexa/infrastructure/ui/home/home_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../_support/fakes/fake_auth_api_client.dart';
import '../_support/fakes/fake_auth_session_repository.dart';
import '../_support/robots/auth_robot.dart';

void main() {
  const novaSession = AuthSession(
    accessToken: 'jwt-nova-999',
    account: Account(
      id: 'acc_nova',
      username: 'NovaHex',
      email: 'nova@example.com',
    ),
  );

  group('Create Account flow, bidirectional auth navigation, and Guest migration', () {
    testWidgets(
      'should_navigate_between_settings_register_and_login_screens_when_guest_switches_flows',
      (tester) async {
        // Given
        final robot = AuthRobot(tester);
        await robot.pumpApp(locale: const Locale('en'));

        // When — Open Settings as Guest and tap Create Account
        await robot.settings.openFromHome();
        expect(robot.settings.createAccountButton, findsOneWidget);
        await robot.settings.tapCreateAccount();

        // Then — RegisterScreen is displayed
        expect(robot.registerScreen, findsOneWidget);
        expect(robot.registerUsernameField, findsOneWidget);
        expect(robot.registerEmailField, findsOneWidget);
        expect(robot.registerPasswordField, findsOneWidget);

        // When — Switch from RegisterScreen to LoginScreen and back to RegisterScreen
        await robot.tapSignInFromRegister();
        expect(robot.loginScreen, findsOneWidget);
        expect(robot.registerScreen, findsNothing);

        await robot.tapCreateAccountFromLogin();
        expect(robot.registerScreen, findsOneWidget);
        expect(robot.loginScreen, findsNothing);

        // When — Tap Continue as Guest (`UC-012 A1`)
        await robot.tapRegisterContinueAsGuest();

        // Then — Returned directly to Settings still in Guest mode
        expect(robot.registerScreen, findsNothing);
        expect(robot.settings.settingsScreen, findsOneWidget);
        expect(robot.settings.createAccountButton, findsOneWidget);
      },
    );

    testWidgets(
      'should_show_field_specific_validation_errors_without_calling_api_when_inputs_are_invalid',
      (tester) async {
        // Given
        final api = FakeAuthApiClient(nextSession: novaSession);
        final robot = AuthRobot(tester);
        await robot.pumpApp(authApiClient: api, locale: const Locale('en'));
        await robot.openLoginFromHome();
        await robot.tapCreateAccountFromLogin();

        // When — Submit completely empty form
        await robot.tapRegisterSubmit();

        // Then
        expect(find.text('Enter a username.'), findsOneWidget);
        expect(find.text('Enter your email address.'), findsOneWidget);
        expect(find.text('Enter your password.'), findsOneWidget);
        expect(api.registerCallCount, equals(0));

        // When — Submit malformed email and short password (< 8 chars)
        await robot.register(
          username: 'NovaHex',
          email: 'invalid-email',
          password: 'short',
        );

        // Then
        expect(find.text('Enter a username.'), findsNothing);
        expect(find.text('Enter a valid email address.'), findsOneWidget);
        expect(
          find.text('Password must be at least 8 characters.'),
          findsOneWidget,
        );
        expect(api.registerCallCount, equals(0));
      },
    );

    testWidgets(
      'should_register_migrate_guest_progress_show_confirmation_and_display_username_when_valid',
      (tester) async {
        // Given — Guest has earned Hexa Lines high score and completed a Hexa Fit level
        final api = FakeAuthApiClient(nextSession: novaSession);
        final sessionRepo = FakeAuthSessionRepository();
        final progressStore = InMemoryProgressRepository(
          initialByProfile: <String, Map<String, Progress>>{
            ProfileIds.guest: <String, Progress>{
              'hexa_lines': Progress.highScore('hexa_lines', 2750),
              'hexa_fit': Progress(
                gameId: 'hexa_fit',
                bestScore: 500,
                levelRecords: const <String, LevelRecord>{
                  'level_01': LevelRecord(
                    stars: 3,
                    bestScore: 500,
                    bestMoves: 4,
                    bestElapsed: Duration(seconds: 21),
                  ),
                },
              ),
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

        // When — Open Login from Home, switch to Register, and submit valid credentials
        await robot.openLoginFromHome();
        await robot.tapCreateAccountFromLogin();
        await robot.register(
          username: 'NovaHex',
          email: 'nova@example.com',
          password: 'password123',
        );

        // Then — Returned to Home with confirmation SnackBar, new username, and migrated progress
        expect(robot.registerScreen, findsNothing);
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(find.text('Account created! Welcome, NovaHex.'), findsOneWidget);
        expect(
          find.descendant(
            of: robot.home.playerIdentity,
            matching: find.text('NovaHex'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: robot.home.variantCard('hexa_lines'),
            matching: find.text('Best score: 2750'),
          ),
          findsOneWidget,
        );

        // Then — AuthSession persisted, account profile populated with pendingSync, guest cleared (`BR-G5`)
        expect(await sessionRepo.load(), equals(novaSession));
        final migrated = await progressStore.getAllForProfile('acc_nova');
        expect(migrated['hexa_lines']?.bestScore, equals(2750));
        expect(
          migrated['hexa_fit']?.levelRecords['level_01']?.stars,
          equals(3),
        );
        expect(
          (await progressStore.getPendingSync('acc_nova')).keys,
          containsAll(<String>['hexa_lines', 'hexa_fit']),
        );
        expect(
          await progressStore.getAllForProfile(ProfileIds.guest),
          isEmpty,
        );
      },
    );

    testWidgets(
      'should_show_conflict_message_keep_form_editable_and_start_no_session_when_409_returned',
      (tester) async {
        // Given — First submit fails with duplicate email (`409`), second succeeds
        var attempt = 0;
        final api = FakeAuthApiClient(
          onRegister: ({
            required String username,
            required String email,
            required String password,
          }) async {
            attempt += 1;
            if (attempt == 1) {
              throw const DuplicateAccountException(
                field: 'email',
                message: 'Email already registered',
              );
            }
            return novaSession;
          },
        );
        final sessionRepo = FakeAuthSessionRepository();
        final robot = AuthRobot(tester);
        await robot.pumpApp(
          authApiClient: api,
          authSessionRepository: sessionRepo,
          locale: const Locale('en'),
        );
        await robot.openLoginFromHome();
        await robot.tapCreateAccountFromLogin();

        // When — Submit duplicate email
        await robot.register(
          username: 'NovaHex',
          email: 'taken@example.com',
          password: 'password123',
        );

        // Then — Conflict message shown, no session started, form remains editable
        expect(robot.registerScreen, findsOneWidget);
        expect(robot.registerErrorBanner, findsOneWidget);
        expect(
          find.textContaining('already registered'),
          findsOneWidget,
        );
        expect(await sessionRepo.load(), isNull);
        expect(
          tester.widget<TextField>(robot.registerUsernameField).controller?.text,
          equals('NovaHex'),
        );
        expect(
          tester.widget<TextField>(robot.registerEmailField).controller?.text,
          equals('taken@example.com'),
        );

        // When — Edit only the email and resubmit
        await robot.enterRegisterEmail('nova@example.com');
        expect(robot.registerErrorBanner, findsNothing);
        await robot.tapRegisterSubmit();

        // Then — Registration succeeds without retyping username or password
        expect(robot.registerScreen, findsNothing);
        expect(await sessionRepo.load(), equals(novaSession));
      },
    );

    testWidgets(
      'should_show_offline_notice_and_preserve_guest_progress_when_backend_is_unavailable',
      (tester) async {
        // Given — Unconfigured/offline backend and existing Guest progress
        final api = FakeAuthApiClient(
          registerError: const NetworkUnavailableException(),
        );
        final progressStore = InMemoryProgressRepository(
          initialByProfile: <String, Map<String, Progress>>{
            ProfileIds.guest: <String, Progress>{
              'hexa_lines': Progress.highScore('hexa_lines', 1100),
            },
          },
        );
        final robot = AuthRobot(tester);
        await robot.pumpApp(
          authApiClient: api,
          profileProgressStore: progressStore,
          locale: const Locale('en'),
        );
        await robot.openLoginFromHome();
        await robot.tapCreateAccountFromLogin();

        // When — Attempt to register while offline
        await robot.register(
          username: 'NovaHex',
          email: 'nova@example.com',
          password: 'password123',
        );

        // Then — Non-blocking connectivity notice shown
        expect(robot.registerScreen, findsOneWidget);
        expect(robot.registerErrorBanner, findsOneWidget);
        expect(
          find.textContaining('continue playing as Guest'),
          findsOneWidget,
        );

        // When — Tap Continue as Guest
        await robot.tapRegisterContinueAsGuest();

        // Then — Back on Home with Guest identity and intact local progress (`AC-012-3`)
        expect(find.byType(HomeScreen), findsOneWidget);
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
            matching: find.text('Best score: 1100'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'should_localize_register_screen_and_settings_create_account_in_spanish_when_locale_is_es',
      (tester) async {
        // Given
        final api = FakeAuthApiClient(
          registerError: const DuplicateAccountException(field: 'username'),
        );
        final robot = AuthRobot(tester);
        await robot.pumpApp(authApiClient: api, locale: const Locale('es'));

        // When — Open Settings in Spanish and tap Crear cuenta
        await robot.settings.openFromHome();
        expect(find.text('Crear cuenta'), findsOneWidget);
        await robot.settings.tapCreateAccount();

        // Then — RegisterScreen fields and actions localized in Spanish
        expect(find.text('Usuario'), findsOneWidget);
        expect(find.text('Correo electrónico'), findsOneWidget);
        expect(find.text('Contraseña'), findsOneWidget);
        expect(find.text('Continuar como invitado'), findsOneWidget);

        // When — Submit empty then trigger duplicate username conflict
        await robot.tapRegisterSubmit();
        expect(find.text('Ingresa un nombre de usuario.'), findsOneWidget);
        expect(find.text('Ingresa tu correo electrónico.'), findsOneWidget);
        expect(find.text('Ingresa tu contraseña.'), findsOneWidget);

        await robot.register(
          username: 'AliceHex',
          email: 'nova@example.com',
          password: 'password123',
        );
        expect(
          find.textContaining('nombre de usuario ya está en uso'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'should_render_register_screen_without_overflow_when_viewport_is_compact_landscape',
      (tester) async {
        // Given
        tester.view.physicalSize = const Size(640, 320);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final robot = AuthRobot(tester);
        await robot.pumpApp(locale: const Locale('es'));

        // When
        await robot.settings.openFromHome();
        await robot.settings.tapCreateAccount();

        // Then
        expect(robot.registerScreen, findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
