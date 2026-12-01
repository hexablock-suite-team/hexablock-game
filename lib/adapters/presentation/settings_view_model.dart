import 'package:hexa/application/application.dart';

import 'settings_view_state.dart';

/// Listener callback invoked whenever [SettingsViewModel.state] changes.
typedef SettingsStateListener = void Function(SettingsViewState state);

/// Flutter-free ViewModel managing device-global [AppPreferences] (`ADR-0003`,
/// `ADR-0010`, `UC-015`, `UC-018`).
final class SettingsViewModel {
  static const double restoredSfxVolume = 0.5;

  final LoadPreferencesUseCase _loadPreferencesUseCase;
  final UpdatePreferencesUseCase _updatePreferencesUseCase;
  final IAudioService? _audioService;
  final List<SettingsStateListener> _listeners = <SettingsStateListener>[];
  SettingsViewState _state = SettingsViewState.initial();
  int _mutationEpoch = 0;

  SettingsViewModel({
    required this._loadPreferencesUseCase,
    required this._updatePreferencesUseCase,
    IAudioService? audioService,
  }) : _audioService = audioService;

  SettingsViewState get state => _state;

  void addListener(SettingsStateListener listener) {
    _listeners.add(listener);
  }

  void removeListener(SettingsStateListener listener) {
    _listeners.remove(listener);
  }

  void dispose() {
    _listeners.clear();
  }

  /// Loads persisted preferences into [state] without overwriting changes made
  /// while the load is in flight.
  Future<SettingsViewState> load() async {
    final epochAtStart = _mutationEpoch;
    _setState(_state.copyWith(isLoading: true));
    final output = await _loadPreferencesUseCase(const NoParams());
    if (_mutationEpoch != epochAtStart) {
      _setState(_state.copyWith(isLoading: false));
      return _state;
    }
    _syncAudio(output.preferences);
    _setState(
      SettingsViewState(
        preferences: output.preferences,
        isLoading: false,
        loadFailed: output.loadFailed,
        saveFailed: false,
      ),
    );
    return _state;
  }

  /// Updates the active theme preference immediately in-session and persists it
  /// asynchronously, surfacing [SettingsViewState.saveFailed] on error
  /// (`UC-018 E1`).
  Future<SettingsViewState> setTheme(ThemePreference theme) async {
    return _applyUpdate(_state.preferences.copyWith(theme: theme));
  }

  /// Updates the active locale preference immediately in-session and persists
  /// it asynchronously, surfacing [SettingsViewState.saveFailed] on error
  /// (`UC-018 E1`).
  Future<SettingsViewState> setLocale(LocalePreference locale) async {
    return _applyUpdate(_state.preferences.copyWith(locale: locale));
  }

  /// Toggles SFX enabled state, preserving stored volume when muted and
  /// restoring `50%` volume when unmuting from `0%`.
  Future<SettingsViewState> setSfxEnabled(bool enabled) async {
    final current = _state.preferences;
    final nextVolume = enabled && current.sfxVolume <= 0.0
        ? restoredSfxVolume
        : current.sfxVolume;
    return _applyUpdate(
      current.copyWith(sfxEnabled: enabled, sfxVolume: nextVolume),
    );
  }

  /// Updates SFX volume clamped to `0.0..1.0`, automatically muting at `0.0`.
  Future<SettingsViewState> setSfxVolume(double volume) async {
    if (!volume.isFinite) {
      return _state;
    }
    final clamped = volume.clamp(0.0, 1.0).toDouble();
    final nextEnabled = clamped <= 0.0
        ? false
        : _state.preferences.sfxEnabled;
    return _applyUpdate(
      _state.preferences.copyWith(sfxEnabled: nextEnabled, sfxVolume: clamped),
    );
  }

  /// Plays a short preview cue when SFX is enabled and volume is above `0%`.
  Future<void> previewSfxVolume() async {
    final current = _state.preferences;
    if (!current.sfxEnabled || current.sfxVolume <= 0.0) {
      return;
    }
    await _audioService?.play(SoundCue.uiTap);
  }

  Future<SettingsViewState> _applyUpdate(AppPreferences nextPreferences) async {
    final epoch = ++_mutationEpoch;
    _syncAudio(nextPreferences);
    _setState(_state.copyWith(preferences: nextPreferences, saveFailed: false));
    final output = await _updatePreferencesUseCase(nextPreferences);
    if (epoch == _mutationEpoch) {
      _setState(_state.copyWith(saveFailed: output.saveFailed));
    }
    return _state;
  }

  void _syncAudio(AppPreferences preferences) {
    final audio = _audioService;
    if (audio == null) return;
    audio.setSfxEnabled(preferences.sfxEnabled);
    audio.setSfxVolume(preferences.sfxVolume);
  }

  void _setState(SettingsViewState next) {
    if (_state == next) return;
    _state = next;
    for (final listener in List<SettingsStateListener>.of(_listeners)) {
      listener(_state);
    }
  }
}
