import 'package:hexa/application/application.dart';
import 'package:test/test.dart';

import '../_support/fakes/fake_preferences_repository.dart';

void main() {
  group('LoadPreferencesUseCase', () {
    test(
      'should_return_stored_preferences_when_repository_loads_successfully',
      () async {
        // Given
        const stored = AppPreferences(
          theme: ThemePreference.dark,
          locale: LocalePreference.es,
          sfxEnabled: false,
          sfxVolume: 0.45,
        );
        final repo = FakePreferencesRepository(initial: stored);
        final IUseCase<NoParams, LoadPreferencesOutput> useCase =
            LoadPreferencesUseCase(preferencesRepository: repo);

        // When
        final output = await useCase(const NoParams());

        // Then
        expect(output.loadFailed, isFalse);
        expect(output.preferences, equals(stored));
        expect(repo.loadCount, equals(1));
      },
    );

    test(
      'should_fallback_to_default_preferences_and_flag_failure_when_repository_load_throws',
      () async {
        // Given
        final repo = FakePreferencesRepository(
          initial: const AppPreferences(theme: ThemePreference.dark),
          throwOnLoad: true,
        );
        final useCase = LoadPreferencesUseCase(preferencesRepository: repo);

        // When
        final output = await useCase();

        // Then
        expect(output.loadFailed, isTrue);
        expect(output.preferences, equals(const AppPreferences()));
        expect(output.preferences.theme, equals(ThemePreference.system));
        expect(output.preferences.locale, equals(LocalePreference.system));
        expect(output.preferences.sfxEnabled, isTrue);
        expect(output.preferences.sfxVolume, equals(0.8));
      },
    );
  });

  group('UpdatePreferencesUseCase', () {
    test(
      'should_persist_preferences_and_clear_failure_flag_when_save_succeeds',
      () async {
        // Given
        final repo = FakePreferencesRepository();
        final IUseCase<AppPreferences, UpdatePreferencesOutput> useCase =
            UpdatePreferencesUseCase(preferencesRepository: repo);
        const updated = AppPreferences(
          theme: ThemePreference.light,
          locale: LocalePreference.en,
          sfxEnabled: true,
          sfxVolume: 0.65,
        );

        // When
        final output = await useCase(updated);

        // Then
        expect(output.saveFailed, isFalse);
        expect(output.preferences, equals(updated));
        expect(repo.saveCount, equals(1));
        expect(repo.current, equals(updated));
      },
    );

    test(
      'should_keep_requested_preferences_and_flag_failure_when_save_throws',
      () async {
        // Given
        const initial = AppPreferences(theme: ThemePreference.system);
        final repo = FakePreferencesRepository(
          initial: initial,
          throwOnSave: true,
        );
        final useCase = UpdatePreferencesUseCase(preferencesRepository: repo);
        const updated = AppPreferences(theme: ThemePreference.dark);

        // When
        final output = await useCase(updated);

        // Then
        expect(output.saveFailed, isTrue);
        expect(output.preferences, equals(updated));
        expect(repo.saveCount, equals(1));
        expect(repo.current, equals(initial));
      },
    );
  });
}
