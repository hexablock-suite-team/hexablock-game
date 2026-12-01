import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/application/application.dart';
import 'package:material_ui/material_ui.dart';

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
        expect(robot.languageSection, findsOneWidget);
        expect(robot.languageSelector, findsOneWidget);
        expect(robot.selectedLanguage(), equals(LocalePreference.system));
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
        expect(
          find.descendant(of: robot.themeSelector, matching: find.text('Sistema')),
          findsOneWidget,
        );
        expect(find.text('Claro'), findsOneWidget);
        expect(find.text('Oscuro'), findsOneWidget);
        expect(find.text('Idioma'), findsOneWidget);
        expect(find.text('Idioma de la aplicación'), findsOneWidget);
        expect(
          find.descendant(
            of: robot.languageSelector,
            matching: find.text('Sistema'),
          ),
          findsOneWidget,
        );
        expect(find.text('English'), findsOneWidget);
        expect(find.text('Español'), findsOneWidget);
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
        expect(robot.themeSelector, findsOneWidget);
        expect(robot.languageSelector, findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'should_render_home_immediately_and_hydrate_saved_locale_when_startup_load_completes',
      (tester) async {
        // Given — Delayed preferences load simulating async SQLite read (`UC-015`)
        final loadGate = Completer<void>();
        final prefsRepo = FakePreferencesRepository(
          initial: const AppPreferences(locale: LocalePreference.es),
          loadGate: loadGate,
        );
        final robot = SettingsRobot(tester);

        // When — Pump initial frame before loadGate resolves
        await robot.pumpApp(
          preferencesRepository: prefsRepo,
          settle: false,
        );

        // Then — Home is not blocked and starts in English default locale
        expect(
          find.text('Choose a hexagonal puzzle to play'),
          findsOneWidget,
        );
        expect(
          robot.currentLocale(robot.home.settingsButton),
          equals(const Locale('en')),
        );

        // When — Async startup hydration finishes
        loadGate.complete();
        await tester.pumpAndSettle();

        // Then — Hydrated Spanish locale applies live across Home without restart
        expect(
          robot.currentLocale(robot.home.settingsButton),
          equals(const Locale('es')),
        );
        expect(
          find.text('Elige un rompecabezas hexagonal para jugar'),
          findsOneWidget,
        );
        expect(find.text('Invitado · Sin conexión'), findsOneWidget);
      },
    );

    testWidgets(
      'should_switch_language_live_across_settings_and_home_and_persist_when_locale_is_selected',
      (tester) async {
        // Given
        final prefsRepo = FakePreferencesRepository();
        final robot = SettingsRobot(tester);
        await robot.pumpApp(preferencesRepository: prefsRepo);
        await robot.openFromHome();
        expect(robot.selectedLanguage(), equals(LocalePreference.system));
        expect(
          robot.currentLocale(robot.settingsScreen),
          equals(const Locale('en')),
        );

        // When — Switch to Español
        await robot.selectLanguageLabel('Español');

        // Then — Settings re-localizes immediately without restart
        expect(robot.selectedLanguage(), equals(LocalePreference.es));
        expect(
          robot.currentLocale(robot.settingsScreen),
          equals(const Locale('es')),
        );
        expect(find.text('Ajustes'), findsOneWidget);
        expect(find.text('Apariencia'), findsOneWidget);
        expect(find.text('Idioma'), findsOneWidget);
        expect(prefsRepo.current.locale, equals(LocalePreference.es));

        // When — Navigate back to Home without restarting
        await robot.tapBack();

        // Then — Home reflects live Spanish localization
        expect(
          robot.currentLocale(robot.home.settingsButton),
          equals(const Locale('es')),
        );
        expect(
          find.text('Elige un rompecabezas hexagonal para jugar'),
          findsOneWidget,
        );
        expect(find.text('Invitado · Sin conexión'), findsOneWidget);

        // When — Re-open Settings and switch back to English
        await robot.openFromHome();
        await robot.selectLanguageLabel('English');

        // Then — Settings re-localizes immediately to English
        expect(robot.selectedLanguage(), equals(LocalePreference.en));
        expect(
          robot.currentLocale(robot.settingsScreen),
          equals(const Locale('en')),
        );
        expect(find.text('Settings'), findsOneWidget);
        expect(find.text('Appearance'), findsOneWidget);
        expect(find.text('Language'), findsOneWidget);
        expect(prefsRepo.current.locale, equals(LocalePreference.en));

        // When — Navigate back to Home
        await robot.tapBack();

        // Then — Home reflects live English localization
        expect(
          find.text('Choose a hexagonal puzzle to play'),
          findsOneWidget,
        );
        expect(find.text('Guest · Offline'), findsOneWidget);

        // When — Re-open Settings and switch back to System
        await robot.openFromHome();
        await robot.selectLanguageLabel('System');

        // Then
        expect(robot.selectedLanguage(), equals(LocalePreference.system));
        expect(prefsRepo.current.locale, equals(LocalePreference.system));
      },
    );

    testWidgets(
      'should_apply_locale_for_session_and_show_warning_banner_when_saving_locale_fails',
      (tester) async {
        // Given (`UC-018 E1`)
        final prefsRepo = FakePreferencesRepository(throwOnSave: true);
        final robot = SettingsRobot(tester);
        await robot.pumpApp(preferencesRepository: prefsRepo);
        await robot.openFromHome();

        // When
        await robot.selectLanguageLabel('Español');

        // Then — Language changes in-session and non-blocking warning appears in Spanish
        expect(robot.selectedLanguage(), equals(LocalePreference.es));
        expect(
          robot.currentLocale(robot.settingsScreen),
          equals(const Locale('es')),
        );
        expect(robot.saveWarningBanner, findsOneWidget);
        expect(
          find.text(
            'No se pudieron guardar tus preferencias. Los cambios seguirán aplicándose en esta sesión.',
          ),
          findsOneWidget,
        );
        expect(prefsRepo.current.locale, equals(LocalePreference.system));

        // When — Return to Home
        await robot.tapBack();

        // Then — In-session Spanish locale holds on Home
        expect(
          find.text('Elige un rompecabezas hexagonal para jugar'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'should_fallback_to_english_when_language_is_system_and_device_locale_is_unsupported',
      (tester) async {
        // Given (`UC-018 A1`) — Unsupported French and German device locales
        addTearDown(tester.platformDispatcher.clearLocalesTestValue);
        for (final unsupported in const <List<Locale>>[
          <Locale>[Locale('fr', 'FR')],
          <Locale>[Locale('de', 'DE')],
        ]) {
          await tester.pumpWidget(const SizedBox.shrink());
          tester.platformDispatcher.localesTestValue = unsupported;
          final robot = SettingsRobot(tester);

          // When
          await robot.pumpApp(
            preferencesRepository: FakePreferencesRepository(),
          );

          // Then — Home falls back cleanly to English
          expect(
            robot.currentLocale(robot.home.settingsButton),
            equals(const Locale('en')),
          );
          expect(
            find.text('Choose a hexagonal puzzle to play'),
            findsOneWidget,
          );
          expect(find.text('Guest · Offline'), findsOneWidget);

          // When — Open Settings
          await robot.openFromHome();

          // Then — Settings also displays complete English copy with System selected
          expect(robot.selectedLanguage(), equals(LocalePreference.system));
          expect(find.text('Settings'), findsOneWidget);
          expect(find.text('Language'), findsOneWidget);
        }
      },
    );

    testWidgets(
      'should_resolve_supported_secondary_locale_and_fallback_null_to_english_when_callbacks_invoked',
      (tester) async {
        // Given
        final robot = SettingsRobot(tester);
        await robot.pumpApp(preferencesRepository: FakePreferencesRepository());
        final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
        const supported = <Locale>[Locale('en'), Locale('es')];

        // When / Then — Mixed preferred list picks first supported match ('es')
        expect(
          app.localeListResolutionCallback!(
            const <Locale>[Locale('fr', 'FR'), Locale('es', 'MX')],
            supported,
          ),
          equals(const Locale('es')),
        );

        // When / Then — Null or empty list falls back to English
        expect(
          app.localeListResolutionCallback!(null, supported),
          equals(const Locale('en')),
        );
        expect(
          app.localeListResolutionCallback!(const <Locale>[], supported),
          equals(const Locale('en')),
        );

        // When / Then — Single-locale callback matches supported and falls back on null/unsupported
        expect(
          app.localeResolutionCallback!(const Locale('es', 'ES'), supported),
          equals(const Locale('es')),
        );
        expect(
          app.localeResolutionCallback!(const Locale('fr'), supported),
          equals(const Locale('en')),
        );
        expect(
          app.localeResolutionCallback!(null, supported),
          equals(const Locale('en')),
        );
      },
    );
  });
}
