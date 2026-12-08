import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/infrastructure/ui/auth/login_screen.dart';
import 'package:hexa/infrastructure/ui/auth/register_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'home_robot.dart';
import 'settings_robot.dart';

/// Thin Widget Robot for driving and asserting authentication screens and flows
/// (`UC-012`, `UC-013`, `ADR-0004`, `ADR-0012`).
final class AuthRobot {
  final WidgetTester tester;
  final HomeRobot home;
  final SettingsRobot settings;

  AuthRobot(this.tester)
    : home = HomeRobot(tester),
      settings = SettingsRobot(tester);

  Future<void> pumpApp({
    IAuthApiClient? authApiClient,
    IProgressSyncApiClient? progressSyncApiClient,
    IConnectivityMonitor? connectivityMonitor,
    IAuthSessionRepository? authSessionRepository,
    IProfileProgressStore? profileProgressStore,
    Map<String, Map<String, SavedSession<Object?>>>?
    initialSavedSessionsByProfile,
    IPreferencesRepository? preferencesRepository,
    IAudioService? audioService,
    Locale? locale,
    ThemeMode? themeMode,
    bool settle = true,
  }) async {
    await home.pumpApp(
      authApiClient: authApiClient,
      progressSyncApiClient: progressSyncApiClient,
      connectivityMonitor: connectivityMonitor,
      authSessionRepository: authSessionRepository,
      profileProgressStore: profileProgressStore,
      initialSavedSessionsByProfile: initialSavedSessionsByProfile,
      preferencesRepository: preferencesRepository,
      audioService: audioService,
      locale: locale,
      themeMode: themeMode,
      settle: settle,
    );
  }

  Finder get loginScreen => find.byType(LoginScreen);

  Finder get loginBackButton => find.byKey(const Key('login_back_button'));

  Finder get identifierField => find.byKey(const Key('login_identifier_field'));

  Finder get passwordField => find.byKey(const Key('login_password_field'));

  Finder get passwordVisibilityToggle =>
      find.byKey(const Key('login_password_visibility_toggle'));

  Finder get loginErrorBanner => find.byKey(const Key('login_error_banner'));

  Finder get submitButton => find.byKey(const Key('login_submit_button'));

  Finder get continueAsGuestButton =>
      find.byKey(const Key('login_continue_as_guest_button'));

  Finder get createAccountButton =>
      find.byKey(const Key('login_create_account_button'));

  Finder get registerScreen => find.byType(RegisterScreen);

  Finder get registerBackButton =>
      find.byKey(const Key('register_back_button'));

  Finder get registerUsernameField =>
      find.byKey(const Key('register_username_field'));

  Finder get registerEmailField =>
      find.byKey(const Key('register_email_field'));

  Finder get registerPasswordField =>
      find.byKey(const Key('register_password_field'));

  Finder get registerPasswordVisibilityToggle =>
      find.byKey(const Key('register_password_visibility_toggle'));

  Finder get registerErrorBanner =>
      find.byKey(const Key('register_error_banner'));

  Finder get registerSubmitButton =>
      find.byKey(const Key('register_submit_button'));

  Finder get registerContinueAsGuestButton =>
      find.byKey(const Key('register_continue_as_guest_button'));

  Finder get registerSignInButton =>
      find.byKey(const Key('register_sign_in_button'));

  Future<void> openLoginFromHome() async {
    await home.tapPlayerIdentity();
  }

  Future<void> tapCreateAccountFromLogin() async {
    await Scrollable.ensureVisible(
      tester.element(createAccountButton),
      alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
    );
    await tester.pump();
    await tester.tap(createAccountButton);
    await tester.pumpAndSettle();
  }

  Future<void> tapSignInFromRegister() async {
    await Scrollable.ensureVisible(
      tester.element(registerSignInButton),
      alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
    );
    await tester.pump();
    await tester.tap(registerSignInButton);
    await tester.pumpAndSettle();
  }

  Future<void> enterRegisterUsername(String text) async {
    await tester.enterText(registerUsernameField, text);
    await tester.pump();
  }

  Future<void> enterRegisterEmail(String text) async {
    await tester.enterText(registerEmailField, text);
    await tester.pump();
  }

  Future<void> enterRegisterPassword(String text) async {
    await tester.enterText(registerPasswordField, text);
    await tester.pump();
  }

  Future<void> tapRegisterSubmit({bool settle = true}) async {
    await Scrollable.ensureVisible(
      tester.element(registerSubmitButton),
      alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
    );
    await tester.pump();
    await tester.tap(registerSubmitButton);
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
    }
  }

  Future<void> tapRegisterContinueAsGuest() async {
    await Scrollable.ensureVisible(
      tester.element(registerContinueAsGuestButton),
      alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
    );
    await tester.pump();
    await tester.tap(registerContinueAsGuestButton);
    await tester.pumpAndSettle();
  }

  Future<void> register({
    required String username,
    required String email,
    required String password,
    bool settle = true,
  }) async {
    await enterRegisterUsername(username);
    await enterRegisterEmail(email);
    await enterRegisterPassword(password);
    await tapRegisterSubmit(settle: settle);
  }

  Future<void> enterIdentifier(String text) async {
    await tester.enterText(identifierField, text);
    await tester.pump();
  }

  Future<void> enterPassword(String text) async {
    await tester.enterText(passwordField, text);
    await tester.pump();
  }

  Future<void> tapSubmit({bool settle = true}) async {
    await Scrollable.ensureVisible(
      tester.element(submitButton),
      alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
    );
    await tester.pump();
    await tester.tap(submitButton);
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
    }
  }

  Future<void> tapContinueAsGuest() async {
    await Scrollable.ensureVisible(
      tester.element(continueAsGuestButton),
      alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
    );
    await tester.pump();
    await tester.tap(continueAsGuestButton);
    await tester.pumpAndSettle();
  }

  Future<void> tapLoginBack() async {
    await tester.tap(loginBackButton);
    await tester.pumpAndSettle();
  }

  Future<void> signIn({
    required String identifier,
    required String password,
    bool settle = true,
  }) async {
    await enterIdentifier(identifier);
    await enterPassword(password);
    await tapSubmit(settle: settle);
  }
}
