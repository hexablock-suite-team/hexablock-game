import 'package:hexa/application/application.dart';

import 'settings_view_state.dart';

/// Listener callback invoked whenever [SettingsViewModel.state] changes.
typedef SettingsStateListener = void Function(SettingsViewState state);

/// Flutter-free ViewModel managing device-global [AppPreferences] (`ADR-0003`,
/// `ADR-0010`, `UC-015`, `UC-018`).
final class SettingsViewModel {
  final LoadPreferencesUseCase _loadPreferencesUseCase;
  final UpdatePreferencesUseCase _updatePreferencesUseCase;
  final List<SettingsStateListener> _listeners = <SettingsStateListener>[];
  SettingsViewState _state = SettingsViewState.initial();
  int _mutationEpoch = 0;

  SettingsViewModel({
    required this._loadPreferencesUseCase,
    required this._updatePreferencesUseCase,
  });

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

  Future<SettingsViewState> _applyUpdate(AppPreferences nextPreferences) async {
    final epoch = ++_mutationEpoch;
    _setState(_state.copyWith(preferences: nextPreferences, saveFailed: false));
    final output = await _updatePreferencesUseCase(nextPreferences);
    if (epoch == _mutationEpoch) {
      _setState(_state.copyWith(saveFailed: output.saveFailed));
    }
    return _state;
  }

  void _setState(SettingsViewState next) {
    if (_state == next) return;
    _state = next;
    for (final listener in List<SettingsStateListener>.of(_listeners)) {
      listener(_state);
    }
  }
}
