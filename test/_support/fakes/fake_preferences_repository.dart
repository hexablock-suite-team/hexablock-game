import 'dart:async';

import 'package:hexa/application/ports/preferences_repository.dart';
import 'package:hexa/application/preferences/app_preferences.dart';

/// Deterministic in-memory [IPreferencesRepository] fake with optional read/write
/// fault injection and async gating for unit and widget tests.
final class FakePreferencesRepository implements IPreferencesRepository {
  AppPreferences _preferences;
  bool throwOnLoad;
  bool throwOnSave;
  Object? loadError;
  Object? saveError;
  Completer<void>? loadGate;
  Completer<void>? saveGate;
  int loadCount = 0;
  int saveCount = 0;

  FakePreferencesRepository({
    AppPreferences initial = const AppPreferences(),
    this.throwOnLoad = false,
    this.throwOnSave = false,
    this.loadError,
    this.saveError,
    this.loadGate,
    this.saveGate,
  }) : _preferences = initial;

  AppPreferences get current => _preferences;

  @override
  Future<AppPreferences> load() async {
    loadCount += 1;
    final gate = loadGate;
    if (gate != null) {
      await gate.future;
    }
    if (loadError != null) {
      throw loadError!;
    }
    if (throwOnLoad) {
      throw StateError('preferences load failed');
    }
    return _preferences;
  }

  @override
  Future<void> save(AppPreferences preferences) async {
    saveCount += 1;
    final gate = saveGate;
    if (gate != null) {
      await gate.future;
    }
    if (saveError != null) {
      throw saveError!;
    }
    if (throwOnSave) {
      throw StateError('preferences save failed');
    }
    _preferences = preferences;
  }
}
