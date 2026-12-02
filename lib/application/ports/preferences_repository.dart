import '../preferences/app_preferences.dart';

/// Persistence port for device-global [AppPreferences] (`UC-015`, `UC-018`,
/// `ADR-0010`).
abstract interface class IPreferencesRepository {
  /// Loads the persisted [AppPreferences], falling back to defaults for any
  /// missing or unreadable entries.
  Future<AppPreferences> load();

  /// Persists [preferences] to device-global storage.
  Future<void> save(AppPreferences preferences);
}
