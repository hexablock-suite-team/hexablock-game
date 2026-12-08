import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/infrastructure/ui/auth/login_screen.dart';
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
    IAuthSessionRepository? authSessionRepository,
    IProfileProgressStore? profileProgressStore,
    IPreferencesRepository? preferencesRepository,
    IAudioService? audioService,
    Locale? locale,
    ThemeMode? themeMode,
    bool settle = true,
  }) async {
    await home.pumpApp(
      authApiClient: authApiClient,
      progressSyncApiClient: progressSyncApiClient,
      authSessionRepository: authSessionRepository,
      profileProgressStore: profileProgressStore,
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

  Future<void> openLoginFromHome() async {
    await home.tapPlayerIdentity();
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
