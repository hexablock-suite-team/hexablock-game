import 'dart:async';

import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:test/test.dart';

import '../../_support/fakes/fake_audio_service.dart';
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

    test(
      'should_sync_audio_service_on_startup_load_when_preferences_hydrate',
      () async {
        // Given
        const stored = AppPreferences(sfxEnabled: false, sfxVolume: 0.35);
        final repo = FakePreferencesRepository(initial: stored);
        final audio = FakeAudioService();
        final viewModel = SettingsViewModel(
          loadPreferencesUseCase: LoadPreferencesUseCase(
            preferencesRepository: repo,
          ),
          updatePreferencesUseCase: UpdatePreferencesUseCase(
            preferencesRepository: repo,
          ),
          audioService: audio,
        );

        // When
        await viewModel.load();

        // Then
        expect(audio.sfxEnabled, isFalse);
        expect(audio.sfxVolume, equals(0.35));
      },
    );

    test(
      'should_preserve_volume_and_sync_audio_service_when_sfx_is_muted_and_unmuted',
      () async {
        // Given
        final repo = FakePreferencesRepository(
          initial: const AppPreferences(sfxEnabled: true, sfxVolume: 0.65),
        );
        final audio = FakeAudioService();
        final viewModel = SettingsViewModel(
          loadPreferencesUseCase: LoadPreferencesUseCase(
            preferencesRepository: repo,
          ),
          updatePreferencesUseCase: UpdatePreferencesUseCase(
            preferencesRepository: repo,
          ),
          audioService: audio,
        );
        await viewModel.load();

        // When — Mute SFX
        final mutedState = await viewModel.setSfxEnabled(false);

        // Then — Stored volume is preserved while audio is muted
        expect(mutedState.preferences.sfxEnabled, isFalse);
        expect(mutedState.preferences.sfxVolume, equals(0.65));
        expect(audio.sfxEnabled, isFalse);
        expect(audio.sfxVolume, equals(0.65));
        expect(repo.current.sfxEnabled, isFalse);
        expect(repo.current.sfxVolume, equals(0.65));

        // When — Unmute SFX
        final unmutedState = await viewModel.setSfxEnabled(true);

        // Then — Preserved volume is restored
        expect(unmutedState.preferences.sfxEnabled, isTrue);
        expect(unmutedState.preferences.sfxVolume, equals(0.65));
        expect(audio.sfxEnabled, isTrue);
        expect(audio.sfxVolume, equals(0.65));
        expect(repo.current.sfxEnabled, isTrue);
        expect(repo.current.sfxVolume, equals(0.65));
      },
    );

    test(
      'should_restore_half_volume_when_sfx_is_unmuted_from_zero_percent',
      () async {
        // Given
        final repo = FakePreferencesRepository(
          initial: const AppPreferences(sfxEnabled: false, sfxVolume: 0.0),
        );
        final audio = FakeAudioService();
        final viewModel = SettingsViewModel(
          loadPreferencesUseCase: LoadPreferencesUseCase(
            preferencesRepository: repo,
          ),
          updatePreferencesUseCase: UpdatePreferencesUseCase(
            preferencesRepository: repo,
          ),
          audioService: audio,
        );
        await viewModel.load();

        // When
        final state = await viewModel.setSfxEnabled(true);

        // Then
        expect(state.preferences.sfxEnabled, isTrue);
        expect(state.preferences.sfxVolume, equals(0.5));
        expect(audio.sfxEnabled, isTrue);
        expect(audio.sfxVolume, equals(0.5));
        expect(repo.current.sfxEnabled, isTrue);
        expect(repo.current.sfxVolume, equals(0.5));
      },
    );

    test(
      'should_clamp_volume_and_auto_mute_at_zero_when_set_sfx_volume_is_called',
      () async {
        // Given
        final repo = FakePreferencesRepository();
        final audio = FakeAudioService();
        final viewModel = SettingsViewModel(
          loadPreferencesUseCase: LoadPreferencesUseCase(
            preferencesRepository: repo,
          ),
          updatePreferencesUseCase: UpdatePreferencesUseCase(
            preferencesRepository: repo,
          ),
          audioService: audio,
        );
        await viewModel.load();

        // When — Exceed upper bound
        final clampedHigh = await viewModel.setSfxVolume(1.5);

        // Then
        expect(clampedHigh.preferences.sfxEnabled, isTrue);
        expect(clampedHigh.preferences.sfxVolume, equals(1.0));
        expect(audio.sfxVolume, equals(1.0));

        // When — Drag below or to 0.0
        final mutedAtZero = await viewModel.setSfxVolume(-0.2);

        // Then — Auto-mutes at 0.0
        expect(mutedAtZero.preferences.sfxEnabled, isFalse);
        expect(mutedAtZero.preferences.sfxVolume, equals(0.0));
        expect(audio.sfxEnabled, isFalse);
        expect(audio.sfxVolume, equals(0.0));
        expect(repo.current.sfxEnabled, isFalse);
        expect(repo.current.sfxVolume, equals(0.0));
      },
    );

    test(
      'should_ignore_non_finite_volume_when_set_sfx_volume_receives_nan_or_infinity',
      () async {
        // Given
        final repo = FakePreferencesRepository(
          initial: const AppPreferences(sfxEnabled: true, sfxVolume: 0.7),
        );
        final audio = FakeAudioService();
        final viewModel = SettingsViewModel(
          loadPreferencesUseCase: LoadPreferencesUseCase(
            preferencesRepository: repo,
          ),
          updatePreferencesUseCase: UpdatePreferencesUseCase(
            preferencesRepository: repo,
          ),
          audioService: audio,
        );
        await viewModel.load();

        // When
        await viewModel.setSfxVolume(double.nan);
        await viewModel.setSfxVolume(double.infinity);

        // Then
        expect(viewModel.state.preferences.sfxEnabled, isTrue);
        expect(viewModel.state.preferences.sfxVolume, equals(0.7));
        expect(audio.sfxVolume, equals(0.7));
      },
    );

    test(
      'should_play_ui_tap_preview_only_when_sfx_enabled_and_volume_positive',
      () async {
        // Given
        final repo = FakePreferencesRepository(
          initial: const AppPreferences(sfxEnabled: true, sfxVolume: 0.45),
        );
        final audio = FakeAudioService();
        final viewModel = SettingsViewModel(
          loadPreferencesUseCase: LoadPreferencesUseCase(
            preferencesRepository: repo,
          ),
          updatePreferencesUseCase: UpdatePreferencesUseCase(
            preferencesRepository: repo,
          ),
          audioService: audio,
        );
        await viewModel.load();

        // When — Enabled with positive volume
        await viewModel.previewSfxVolume();

        // Then
        expect(audio.playedCues, equals(const <SoundCue>[SoundCue.uiTap]));

        // When — Muted
        audio.clear();
        await viewModel.setSfxEnabled(false);
        await viewModel.previewSfxVolume();

        // Then — Neither attempted nor played
        expect(audio.attemptedCues, isEmpty);
        expect(audio.playedCues, isEmpty);

        // When — Enabled at zero volume (forced via repo)
        final zeroRepo = FakePreferencesRepository(
          initial: const AppPreferences(sfxEnabled: true, sfxVolume: 0.0),
        );
        final zeroAudio = FakeAudioService();
        final zeroViewModel = SettingsViewModel(
          loadPreferencesUseCase: LoadPreferencesUseCase(
            preferencesRepository: zeroRepo,
          ),
          updatePreferencesUseCase: UpdatePreferencesUseCase(
            preferencesRepository: zeroRepo,
          ),
          audioService: zeroAudio,
        );
        await zeroViewModel.load();
        await zeroViewModel.previewSfxVolume();

        // Then
        expect(zeroAudio.attemptedCues, isEmpty);
        expect(zeroAudio.playedCues, isEmpty);
      },
    );

    test(
      'should_keep_audio_changes_in_session_and_expose_save_failed_when_persistence_throws',
      () async {
        // Given
        final repo = FakePreferencesRepository(throwOnSave: true);
        final audio = FakeAudioService();
        final viewModel = SettingsViewModel(
          loadPreferencesUseCase: LoadPreferencesUseCase(
            preferencesRepository: repo,
          ),
          updatePreferencesUseCase: UpdatePreferencesUseCase(
            preferencesRepository: repo,
          ),
          audioService: audio,
        );
        await viewModel.load();

        // When
        final state = await viewModel.setSfxVolume(0.4);

        // Then
        expect(state.preferences.sfxVolume, equals(0.4));
        expect(state.saveFailed, isTrue);
        expect(audio.sfxVolume, equals(0.4));
      },
    );
  });
}
