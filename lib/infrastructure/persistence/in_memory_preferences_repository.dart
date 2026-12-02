import 'package:hexa/application/application.dart';

/// Volatile in-memory [IPreferencesRepository] used as the Flutter Web fallback
/// (`ADR-0001`, `ADR-0010`).
final class InMemoryPreferencesRepository implements IPreferencesRepository {
  AppPreferences _preferences;

  InMemoryPreferencesRepository({AppPreferences initial = const AppPreferences()})
    : _preferences = initial;

  @override
  Future<AppPreferences> load() async => _preferences;

  @override
  Future<void> save(AppPreferences preferences) async {
    _preferences = preferences;
  }
}
