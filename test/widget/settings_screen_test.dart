import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/application/application.dart';
import 'package:material_ui/material_ui.dart';

import '../_support/fakes/fake_audio_service.dart';
import '../_support/fakes/fake_preferences_repository.dart';
import '../_support/robots/settings_robot.dart';

void main() {
  group('SettingsScreen', () {
    testWidgets(
      'should_open_settings_from_home_and_return_cleanly_when_back_is_tapped',
      (tester) async {
        // Given
        final robot = SettingsRobot(tester);
        await robot.pumpApp(locale: const Locale('en'));
        expect(robot.home.settingsButton, findsOneWidget);

        // When
        await robot.openFromHome();

        // Then
        expect(robot.settingsScreen, findsOneWidget);
        expect(robot.appearanceSection, findsOneWidget);
        expect(robot.themeSelector, findsOneWidget);
        expect(robot.saveWarningBanner, findsNothing);

        // When
        await robot.tapBack();

        // Then
        expect(robot.settingsScreen, findsNothing);
        expect(robot.home.variantCard('hexa_lines'), findsOneWidget);
      },
    );

    testWidgets(
      'should_render_home_immediately_and_hydrate_saved_theme_when_startup_load_completes',
      (tester) async {
        // Given — Delayed preferences load simulating async SQLite read (`UC-015`)
        final loadGate = Completer<void>();
        final prefsRepo = FakePreferencesRepository(
          initial: const AppPreferences(theme: ThemePreference.dark),
          loadGate: loadGate,
        );
        final robot = SettingsRobot(tester);

        // When — Pump initial frame before loadGate resolves
        await robot.pumpApp(
          preferencesRepository: prefsRepo,
          locale: const Locale('en'),
          settle: false,
        );

        // Then — Home is not blocked and starts with default System theme mode
        expect(robot.home.settingsButton, findsOneWidget);
        expect(robot.currentAppThemeMode(), equals(ThemeMode.system));

        // When — Async startup hydration finishes
        loadGate.complete();
        await tester.pumpAndSettle();

        // Then — Hydrated dark theme applies live without restart
        expect(robot.currentAppThemeMode(), equals(ThemeMode.dark));
        expect(
          robot.currentBrightness(robot.home.settingsButton),
          equals(Brightness.dark),
        );
      },
    );

    testWidgets(
      'should_update_theme_immediately_across_settings_and_home_and_persist_when_theme_is_selected',
      (tester) async {
        // Given
        final prefsRepo = FakePreferencesRepository();
        final robot = SettingsRobot(tester);
        await robot.pumpApp(
          preferencesRepository: prefsRepo,
          locale: const Locale('en'),
        );
        await robot.openFromHome();

        // When — Switch to Light
        await robot.selectThemeLabel('Light');

        // Then
        expect(robot.currentAppThemeMode(), equals(ThemeMode.light));
        expect(
          robot.currentBrightness(robot.settingsScreen),
          equals(Brightness.light),
        );
        expect(prefsRepo.current.theme, equals(ThemePreference.light));

        // When — Switch to Dark
        await robot.selectThemeLabel('Dark');

        // Then
        expect(robot.currentAppThemeMode(), equals(ThemeMode.dark));
        expect(
          robot.currentBrightness(robot.settingsScreen),
          equals(Brightness.dark),
        );
        expect(prefsRepo.current.theme, equals(ThemePreference.dark));

        // When — Navigate back to Home without restarting
        await robot.tapBack();

        // Then — Home reflects the live Dark theme
        expect(
          robot.currentBrightness(robot.home.settingsButton),
          equals(Brightness.dark),
        );

        // When — Re-open Settings and switch back to System
        await robot.openFromHome();
        await robot.selectThemeLabel('System');

        // Then
        expect(robot.currentAppThemeMode(), equals(ThemeMode.system));
        expect(prefsRepo.current.theme, equals(ThemePreference.system));
      },
    );

    testWidgets(
      'should_apply_theme_for_session_and_show_warning_banner_when_saving_preferences_fails',
      (tester) async {
        // Given (`UC-018 E1`)
        final prefsRepo = FakePreferencesRepository(throwOnSave: true);
        final robot = SettingsRobot(tester);
        await robot.pumpApp(
          preferencesRepository: prefsRepo,
          locale: const Locale('en'),
        );
        await robot.openFromHome();

        // When
        await robot.selectThemeLabel('Dark');

        // Then — Theme changes in-session and non-blocking warning appears
        expect(robot.currentAppThemeMode(), equals(ThemeMode.dark));
        expect(
          robot.currentBrightness(robot.settingsScreen),
          equals(Brightness.dark),
        );
        expect(robot.saveWarningBanner, findsOneWidget);
        expect(
          find.text(
            'Could not save your preferences. Changes still apply for this session.',
          ),
          findsOneWidget,
        );

        // When — Return to Home
        await robot.tapBack();

        // Then — In-session theme still holds on Home
        expect(
          robot.currentBrightness(robot.home.settingsButton),
          equals(Brightness.dark),
        );
      },
    );

    testWidgets(
      'should_render_localized_spanish_copy_when_locale_is_es',
      (tester) async {
        // Given
        final prefsRepo = FakePreferencesRepository(throwOnSave: true);
        final robot = SettingsRobot(tester);
        await robot.pumpApp(
          preferencesRepository: prefsRepo,
          locale: const Locale('es'),
        );

        // When
        await robot.openFromHome();
        await robot.selectThemeLabel('Oscuro');

        // Then
        expect(find.text('Ajustes'), findsOneWidget);
        expect(find.text('Apariencia'), findsOneWidget);
        expect(find.text('Tema'), findsOneWidget);
        expect(find.text('Sistema'), findsOneWidget);
        expect(find.text('Claro'), findsOneWidget);
        expect(find.text('Oscuro'), findsOneWidget);
        expect(
          find.text(
            'No se pudieron guardar tus preferencias. Los cambios seguirán aplicándose en esta sesión.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'should_render_without_overflow_on_narrow_phone_when_locale_is_spanish',
      (tester) async {
        // Given
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final robot = SettingsRobot(tester);

        // When
        await robot.pumpApp(locale: const Locale('es'));
        await robot.openFromHome();

        // Then
        expect(robot.settingsScreen, findsOneWidget);
        expect(robot.audioSection, findsOneWidget);
        expect(robot.themeSelector, findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'should_render_localized_audio_section_without_bgm_toggle_when_opened',
      (tester) async {
        // Given
        final robot = SettingsRobot(tester);
        await robot.pumpApp(locale: const Locale('en'));

        // When
        await robot.openFromHome();

        // Then
        expect(robot.audioSection, findsOneWidget);
        expect(robot.sfxSwitch, findsOneWidget);
        expect(robot.sfxSlider, findsOneWidget);
        expect(find.byType(Switch), findsOneWidget);
        expect(find.text('Audio'), findsOneWidget);
        expect(find.text('Sound effects'), findsOneWidget);
        expect(find.text('Volume'), findsOneWidget);
        expect(find.text('80%'), findsOneWidget);
        expect(robot.readSfxSwitch().value, isTrue);
        expect(robot.readSfxSlider().value, closeTo(0.8, 0.001));
        expect(robot.readSfxSlider().onChanged, isNotNull);

        // When — Return to Home and re-open in Spanish
        await robot.tapBack();
        await robot.pumpApp(locale: const Locale('es'));
        await robot.openFromHome();

        // Then
        expect(find.text('Audio'), findsOneWidget);
        expect(find.text('Efectos de sonido'), findsOneWidget);
        expect(find.text('Volumen'), findsOneWidget);
      },
    );

    testWidgets(
      'should_hydrate_and_sync_audio_preferences_on_startup_when_load_completes',
      (tester) async {
        // Given
        final loadGate = Completer<void>();
        final prefsRepo = FakePreferencesRepository(
          initial: const AppPreferences(sfxEnabled: false, sfxVolume: 0.35),
          loadGate: loadGate,
        );
        final audio = FakeAudioService();
        final robot = SettingsRobot(tester);

        // When
        await robot.pumpApp(
          preferencesRepository: prefsRepo,
          audioService: audio,
          locale: const Locale('en'),
          settle: false,
        );

        // Then — Home is unblocked
        expect(robot.home.settingsButton, findsOneWidget);

        // When — Startup hydration completes
        loadGate.complete();
        await tester.pumpAndSettle();

        // Then — Audio service is synced and Settings reflects hydrated state
        expect(audio.sfxEnabled, isFalse);
        expect(audio.sfxVolume, closeTo(0.35, 0.001));

        await robot.openFromHome();
        expect(robot.readSfxSwitch().value, isFalse);
        expect(robot.readSfxSlider().value, closeTo(0.35, 0.001));
        expect(robot.readSfxSlider().onChanged, isNull);
      },
    );

    testWidgets(
      'should_mute_preserve_volume_disable_slider_and_restore_when_switch_toggled',
      (tester) async {
        // Given
        final prefsRepo = FakePreferencesRepository(
          initial: const AppPreferences(sfxEnabled: true, sfxVolume: 0.65),
        );
        final audio = FakeAudioService();
        final robot = SettingsRobot(tester);
        await robot.pumpApp(
          preferencesRepository: prefsRepo,
          audioService: audio,
          locale: const Locale('en'),
        );
        await robot.openFromHome();
        audio.clear();

        // When — Mute SFX
        await robot.toggleSfxSwitch();

        // Then — Volume preserved, slider disabled, audio muted
        expect(robot.readSfxSwitch().value, isFalse);
        expect(robot.readSfxSlider().value, closeTo(0.65, 0.001));
        expect(robot.readSfxSlider().onChanged, isNull);
        expect(audio.sfxEnabled, isFalse);
        expect(audio.sfxVolume, closeTo(0.65, 0.001));
        expect(prefsRepo.current.sfxEnabled, isFalse);
        expect(prefsRepo.current.sfxVolume, closeTo(0.65, 0.001));
        expect(audio.playedCues, isEmpty);

        // When — Unmute SFX
        await robot.toggleSfxSwitch();

        // Then — Preserved volume restored and slider re-enabled
        expect(robot.readSfxSwitch().value, isTrue);
        expect(robot.readSfxSlider().value, closeTo(0.65, 0.001));
        expect(robot.readSfxSlider().onChanged, isNotNull);
        expect(audio.sfxEnabled, isTrue);
        expect(audio.sfxVolume, closeTo(0.65, 0.001));
        expect(prefsRepo.current.sfxEnabled, isTrue);
        expect(prefsRepo.current.sfxVolume, closeTo(0.65, 0.001));
      },
    );

    testWidgets(
      'should_auto_mute_at_zero_and_restore_half_volume_on_unmute_when_slider_dragged_to_zero',
      (tester) async {
        // Given
        final prefsRepo = FakePreferencesRepository(
          initial: const AppPreferences(sfxEnabled: true, sfxVolume: 0.8),
        );
        final audio = FakeAudioService();
        final robot = SettingsRobot(tester);
        await robot.pumpApp(
          preferencesRepository: prefsRepo,
          audioService: audio,
          locale: const Locale('en'),
        );
        await robot.openFromHome();
        audio.clear();

        // When — Drag slider all the way to the left edge (0%)
        final sliderBox = tester.getRect(robot.sfxSlider);
        await tester.dragFrom(
          sliderBox.center,
          Offset(-(sliderBox.width + 20.0), 0.0),
        );
        await tester.pumpAndSettle();

        // Then — Auto-muted at 0% without playing preview sound
        expect(robot.readSfxSwitch().value, isFalse);
        expect(robot.readSfxSlider().value, closeTo(0.0, 0.001));
        expect(robot.readSfxSlider().onChanged, isNull);
        expect(audio.sfxEnabled, isFalse);
        expect(audio.sfxVolume, closeTo(0.0, 0.001));
        expect(audio.playedCues, isEmpty);

        // When — Toggle SFX back on
        await robot.toggleSfxSwitch();

        // Then — Restores 50% volume and re-enables slider
        expect(robot.readSfxSwitch().value, isTrue);
        expect(robot.readSfxSlider().value, closeTo(0.5, 0.001));
        expect(robot.readSfxSlider().onChanged, isNotNull);
        expect(audio.sfxEnabled, isTrue);
        expect(audio.sfxVolume, closeTo(0.5, 0.001));
        expect(prefsRepo.current.sfxVolume, closeTo(0.5, 0.001));
      },
    );

    testWidgets(
      'should_play_preview_sound_at_updated_volume_when_slider_adjustment_ends',
      (tester) async {
        // Given
        final prefsRepo = FakePreferencesRepository(
          initial: const AppPreferences(sfxEnabled: true, sfxVolume: 0.8),
        );
        final audio = FakeAudioService();
        final robot = SettingsRobot(tester);
        await robot.pumpApp(
          preferencesRepository: prefsRepo,
          audioService: audio,
          locale: const Locale('en'),
        );
        await robot.openFromHome();
        audio.clear();

        // When — Drag slider slightly left and release (onChangeEnd)
        final sliderBox = tester.getRect(robot.sfxSlider);
        await tester.dragFrom(sliderBox.center, const Offset(-60.0, 0.0));
        await tester.pumpAndSettle();

        // Then — Volume changed and preview cue played at the updated volume
        expect(audio.sfxEnabled, isTrue);
        expect(audio.sfxVolume, lessThan(0.8));
        expect(audio.sfxVolume, greaterThan(0.0));
        expect(audio.playedCues, equals(const <SoundCue>[SoundCue.uiTap]));
      },
    );
  });
}
