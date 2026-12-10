import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/infrastructure/ui/settings/settings_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../fakes/fake_audio_service.dart';
import '../fakes/fake_preferences_repository.dart';
import '../fakes/fake_progress_repository.dart';
import 'home_robot.dart';

/// Thin Widget Robot for driving and asserting the shared [SettingsScreen]
/// (`ADR-0004`).
final class SettingsRobot {
  final WidgetTester tester;
  final HomeRobot home;

  SettingsRobot(this.tester) : home = HomeRobot(tester);

  Future<void> pumpApp({
    IPreferencesRepository? preferencesRepository,
    IAudioService? audioService,
    FakeProgressRepository? progressRepository,
    IProfileProgressStore? profileProgressStore,
    IAuthSessionRepository? authSessionRepository,
    IAuthApiClient? authApiClient,
    IProgressSyncApiClient? progressSyncApiClient,
    IConnectivityMonitor? connectivityMonitor,
    Locale? locale,
    ThemeMode? themeMode,
    bool settle = true,
  }) async {
    await home.pumpApp(
      progressRepository:
          progressRepository ??
          (profileProgressStore == null ? FakeProgressRepository() : null),
      profileProgressStore: profileProgressStore,
      authSessionRepository: authSessionRepository,
      authApiClient: authApiClient,
      progressSyncApiClient: progressSyncApiClient,
      connectivityMonitor: connectivityMonitor,
      preferencesRepository:
          preferencesRepository ?? FakePreferencesRepository(),
      audioService: audioService ?? FakeAudioService(),
      locale: locale,
      themeMode: themeMode,
      settle: settle,
    );
  }

  Finder get settingsScreen => find.byType(SettingsScreen);

  Finder get backButton => find.byKey(const Key('settings_back_button'));

  Finder get saveWarningBanner =>
      find.byKey(const Key('settings_save_warning_banner'));

  Finder get accountSection =>
      find.byKey(const Key('settings_account_section'));

  Finder get signInButton => find.byKey(const Key('settings_sign_in_button'));

  Finder get createAccountButton =>
      find.byKey(const Key('settings_create_account_button'));

  Finder get accountUsername =>
      find.byKey(const Key('settings_account_username'));

  Finder get accountEmail => find.byKey(const Key('settings_account_email'));

  Finder get syncStatus => find.byKey(const Key('settings_sync_status'));

  Finder get syncNowButton => find.byKey(const Key('settings_sync_now_button'));

  Finder get signOutButton => find.byKey(const Key('settings_sign_out_button'));

  Finder get unsyncedSignOutDialog =>
      find.byKey(const Key('sign_out_unsynced_dialog'));

  Finder get unsyncedSignOutCancelButton =>
      find.byKey(const Key('sign_out_cancel_button'));

  Finder get unsyncedSignOutConfirmButton =>
      find.byKey(const Key('sign_out_confirm_button'));

  Finder get sessionExpiredBanner =>
      find.byKey(const Key('settings_session_expired_banner'));

  Finder get sessionExpiredSignInButton =>
      find.byKey(const Key('settings_session_expired_sign_in_button'));

  Finder get sessionExpiredDismissButton =>
      find.byKey(const Key('settings_session_expired_dismiss_button'));

  Finder get appearanceSection =>
      find.byKey(const Key('settings_appearance_section'));

  Finder get themeSelector => find.byKey(const Key('settings_theme_selector'));

  Finder get audioSection => find.byKey(const Key('settings_audio_section'));

  Finder get sfxSwitch => find.byKey(const Key('settings_sfx_switch'));

  Finder get sfxSlider => find.byKey(const Key('settings_sfx_slider'));

  Finder get languageSection =>
      find.byKey(const Key('settings_language_section'));

  Finder get languageSelector =>
      find.byKey(const Key('settings_language_selector'));

  Future<void> openFromHome() async {
    await home.tapSettings();
  }

  Future<void> tapBack() async {
    await tester.tap(backButton);
    await tester.pumpAndSettle();
  }

  Future<void> tapSignIn() async {
    await _scrollIntoViewIfNeeded(signInButton);
    await tester.tap(signInButton);
    await tester.pumpAndSettle();
  }

  Future<void> tapCreateAccount() async {
    await _scrollIntoViewIfNeeded(createAccountButton);
    await tester.tap(createAccountButton);
    await tester.pumpAndSettle();
  }

  Future<void> tapSyncNow({bool settle = true}) async {
    await _scrollIntoViewIfNeeded(syncNowButton);
    await tester.tap(syncNowButton);
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
    }
  }

  Future<void> tapSignOut({bool settle = true}) async {
    await _scrollIntoViewIfNeeded(signOutButton);
    await tester.tap(signOutButton);
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
    }
  }

  Future<void> tapUnsyncedSignOutCancel() async {
    await tester.tap(unsyncedSignOutCancelButton);
    await tester.pumpAndSettle();
  }

  Future<void> tapUnsyncedSignOutConfirm() async {
    await tester.tap(unsyncedSignOutConfirmButton);
    await tester.pumpAndSettle();
  }

  Future<void> tapSessionExpiredSignIn() async {
    await tester.tap(sessionExpiredSignInButton);
    await tester.pumpAndSettle();
  }

  Future<void> _scrollIntoViewIfNeeded(Finder target) async {
    await Scrollable.ensureVisible(
      tester.element(target),
      alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
    );
    await tester.pumpAndSettle();
  }

  Future<void> selectThemeLabel(String label) async {
    final target = find.descendant(
      of: themeSelector,
      matching: find.text(label),
    );
    await _scrollIntoViewIfNeeded(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> toggleSfxSwitch() async {
    await tester.tap(sfxSwitch);
    await tester.pumpAndSettle();
  }

  Switch readSfxSwitch() => tester.widget<Switch>(sfxSwitch);

  Slider readSfxSlider() => tester.widget<Slider>(sfxSlider);

  Future<void> selectLanguageLabel(String label) async {
    final target = find.descendant(
      of: languageSelector,
      matching: find.text(label),
    );
    await _scrollIntoViewIfNeeded(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  LocalePreference selectedLanguage() {
    final button = tester.widget<SegmentedButton<LocalePreference>>(
      languageSelector,
    );
    return button.selected.single;
  }

  Locale currentLocale(Finder target) {
    return Localizations.localeOf(tester.element(target));
  }

  Brightness currentBrightness(Finder target) {
    return Theme.of(tester.element(target)).brightness;
  }

  ThemeMode? currentAppThemeMode() {
    return tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode;
  }
}
