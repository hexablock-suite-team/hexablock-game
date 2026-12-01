import 'dart:async';

import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:test/test.dart';

import '../../_support/fakes/fake_preferences_repository.dart';

void main() {
  group('SettingsViewModel', () {
    test(
      'should_start_loading_with_default_preferences_when_initialized',
      () {
        // Given
        final repo = FakePreferencesRepository();
        final viewModel = SettingsViewModel(
          loadPreferencesUseCase: LoadPreferencesUseCase(
            preferencesRepository: repo,
          ),
          updatePreferencesUseCase: UpdatePreferencesUseCase(
            preferencesRepository: repo,
          ),
        );

        // When / Then
        expect(viewModel.state.isLoading, isTrue);
        expect(viewModel.state.loadFailed, isFalse);
        expect(viewModel.state.saveFailed, isFalse);
        expect(viewModel.state.preferences, equals(const AppPreferences()));
      },
    );

    test(
      'should_hydrate_preferences_and_notify_listeners_when_load_succeeds',
      () async {
        // Given
        const stored = AppPreferences(
          theme: ThemePreference.dark,
          locale: LocalePreference.es,
          sfxEnabled: false,
          sfxVolume: 0.5,
        );
        final repo = FakePreferencesRepository(initial: stored);
        final viewModel = SettingsViewModel(
          loadPreferencesUseCase: LoadPreferencesUseCase(
            preferencesRepository: repo,
          ),
          updatePreferencesUseCase: UpdatePreferencesUseCase(
            preferencesRepository: repo,
          ),
        );
        final observed = <SettingsViewState>[];
        viewModel.addListener(observed.add);

        // When
        final state = await viewModel.load();
        viewModel.dispose();

        // Then
        expect(state.isLoading, isFalse);
        expect(state.loadFailed, isFalse);
        expect(state.saveFailed, isFalse);
        expect(state.preferences, equals(stored));
        expect(observed, isNotEmpty);
        expect(observed.last, equals(state));
      },
    );

    test(
      'should_fallback_to_defaults_and_flag_load_failed_when_repository_load_throws',
      () async {
        // Given
        final repo = FakePreferencesRepository(throwOnLoad: true);
        final viewModel = SettingsViewModel(
          loadPreferencesUseCase: LoadPreferencesUseCase(
            preferencesRepository: repo,
          ),
          updatePreferencesUseCase: UpdatePreferencesUseCase(
            preferencesRepository: repo,
          ),
        );

        // When
        final state = await viewModel.load();

        // Then
        expect(state.isLoading, isFalse);
        expect(state.loadFailed, isTrue);
        expect(state.saveFailed, isFalse);
        expect(state.preferences, equals(const AppPreferences()));
      },
    );

    test(
      'should_apply_theme_immediately_and_persist_when_set_theme_is_called',
      () async {
        // Given
        final saveGate = Completer<void>();
        final repo = FakePreferencesRepository(saveGate: saveGate);
        final viewModel = SettingsViewModel(
          loadPreferencesUseCase: LoadPreferencesUseCase(
            preferencesRepository: repo,
          ),
          updatePreferencesUseCase: UpdatePreferencesUseCase(
            preferencesRepository: repo,
          ),
        );
        await viewModel.load();

        // When — Trigger theme update while persistence is still in flight
        final pendingUpdate = viewModel.setTheme(ThemePreference.dark);

        // Then — Theme updates immediately in state without waiting for disk I/O
        expect(viewModel.state.preferences.theme, equals(ThemePreference.dark));
        expect(viewModel.state.saveFailed, isFalse);

        // When — Persistence completes
        saveGate.complete();
        final completedState = await pendingUpdate;

        // Then
        expect(completedState.preferences.theme, equals(ThemePreference.dark));
        expect(completedState.saveFailed, isFalse);
        expect(repo.current.theme, equals(ThemePreference.dark));
      },
    );

    test(
      'should_keep_selected_theme_and_expose_save_failed_when_persistence_throws',
      () async {
        // Given (`UC-018 E1`)
        final repo = FakePreferencesRepository(throwOnSave: true);
        final viewModel = SettingsViewModel(
          loadPreferencesUseCase: LoadPreferencesUseCase(
            preferencesRepository: repo,
          ),
          updatePreferencesUseCase: UpdatePreferencesUseCase(
            preferencesRepository: repo,
          ),
        );
        await viewModel.load();

        // When
        final failedState = await viewModel.setTheme(ThemePreference.light);

        // Then — Theme stays applied for the session, saveFailed is flagged
        expect(failedState.preferences.theme, equals(ThemePreference.light));
        expect(failedState.saveFailed, isTrue);
        expect(repo.current.theme, equals(ThemePreference.system));

        // When — Subsequent save succeeds
        repo.throwOnSave = false;
        final recoveredState = await viewModel.setTheme(ThemePreference.dark);

        // Then — Warning clears and new theme persists
        expect(recoveredState.preferences.theme, equals(ThemePreference.dark));
        expect(recoveredState.saveFailed, isFalse);
        expect(repo.current.theme, equals(ThemePreference.dark));
      },
    );

    test(
      'should_apply_locale_immediately_and_persist_when_set_locale_is_called',
      () async {
        // Given
        final saveGate = Completer<void>();
        final repo = FakePreferencesRepository(saveGate: saveGate);
        final viewModel = SettingsViewModel(
          loadPreferencesUseCase: LoadPreferencesUseCase(
            preferencesRepository: repo,
          ),
          updatePreferencesUseCase: UpdatePreferencesUseCase(
            preferencesRepository: repo,
          ),
        );
        await viewModel.load();

        // When — Trigger locale update while persistence is still in flight
        final pendingUpdate = viewModel.setLocale(LocalePreference.es);

        // Then — Locale updates immediately in state without waiting for disk I/O
        expect(viewModel.state.preferences.locale, equals(LocalePreference.es));
        expect(viewModel.state.saveFailed, isFalse);

        // When — Persistence completes
        saveGate.complete();
        final completedState = await pendingUpdate;

        // Then
        expect(
          completedState.preferences.locale,
          equals(LocalePreference.es),
        );
        expect(completedState.saveFailed, isFalse);
        expect(repo.current.locale, equals(LocalePreference.es));
      },
    );

    test(
      'should_keep_selected_locale_and_expose_save_failed_when_locale_persistence_throws',
      () async {
        // Given (`UC-018 E1`)
        final repo = FakePreferencesRepository(throwOnSave: true);
        final viewModel = SettingsViewModel(
          loadPreferencesUseCase: LoadPreferencesUseCase(
            preferencesRepository: repo,
          ),
          updatePreferencesUseCase: UpdatePreferencesUseCase(
            preferencesRepository: repo,
          ),
        );
        await viewModel.load();

        // When
        final failedState = await viewModel.setLocale(LocalePreference.es);

        // Then — Locale stays applied for the session, saveFailed is flagged
        expect(failedState.preferences.locale, equals(LocalePreference.es));
        expect(failedState.saveFailed, isTrue);
        expect(repo.current.locale, equals(LocalePreference.system));

        // When — Subsequent save succeeds
        repo.throwOnSave = false;
        final recoveredState = await viewModel.setLocale(LocalePreference.en);

        // Then — Warning clears and new locale persists
        expect(
          recoveredState.preferences.locale,
          equals(LocalePreference.en),
        );
        expect(recoveredState.saveFailed, isFalse);
        expect(repo.current.locale, equals(LocalePreference.en));
      },
    );
  });
}
