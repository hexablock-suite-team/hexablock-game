import 'package:hexa/application/application.dart';

import 'persistence_schema.dart';

/// Maps between device-global [AppPreferences] and key-value rows for the
/// `app_preferences` SQLite table (`ADR-0010`).
///
/// Decoding self-heals each key independently to its default on corrupt or
/// unrecognized values and ignores unknown keys for forward extensibility.
final class PreferencesRowMapper {
  const PreferencesRowMapper();

  /// Encodes all supported fields of [preferences] into deterministic
  /// key-value row maps.
  List<Map<String, Object?>> toRows(AppPreferences preferences) {
    final normalizedVolume = preferences.sfxVolume.isFinite
        ? preferences.sfxVolume.clamp(0.0, 1.0).toDouble()
        : AppPreferences.defaultSfxVolume;

    return <Map<String, Object?>>[
      <String, Object?>{
        AppPreferencesTable.colKey: AppPreferencesTable.keyThemeMode,
        AppPreferencesTable.colValue: preferences.theme.name,
      },
      <String, Object?>{
        AppPreferencesTable.colKey: AppPreferencesTable.keyLocale,
        AppPreferencesTable.colValue: preferences.locale.name,
      },
      <String, Object?>{
        AppPreferencesTable.colKey: AppPreferencesTable.keySfxEnabled,
        AppPreferencesTable.colValue: preferences.sfxEnabled ? 'true' : 'false',
      },
      <String, Object?>{
        AppPreferencesTable.colKey: AppPreferencesTable.keySfxVolume,
        AppPreferencesTable.colValue: normalizedVolume.toString(),
      },
    ];
  }

  /// Reconstructs [AppPreferences] from key-value rows, self-healing each key
  /// independently to its default if missing, malformed, or unrecognized.
  AppPreferences fromRows(List<Map<String, Object?>> rows) {
    final values = <String, String>{};
    for (final row in rows) {
      final key = row[AppPreferencesTable.colKey];
      final value = row[AppPreferencesTable.colValue];
      if (key is String && value is String) {
        values[key] = value;
      }
    }

    const defaults = AppPreferences();
    return AppPreferences(
      theme: _parseTheme(
        values[AppPreferencesTable.keyThemeMode],
        fallback: defaults.theme,
      ),
      locale: _parseLocale(
        values[AppPreferencesTable.keyLocale],
        fallback: defaults.locale,
      ),
      sfxEnabled: _parseBool(
        values[AppPreferencesTable.keySfxEnabled],
        fallback: defaults.sfxEnabled,
      ),
      sfxVolume: _parseVolume(
        values[AppPreferencesTable.keySfxVolume],
        fallback: defaults.sfxVolume,
      ),
    );
  }

  ThemePreference _parseTheme(
    String? raw, {
    required ThemePreference fallback,
  }) {
    if (raw == null) return fallback;
    for (final value in ThemePreference.values) {
      if (value.name == raw) return value;
    }
    return fallback;
  }

  LocalePreference _parseLocale(
    String? raw, {
    required LocalePreference fallback,
  }) {
    if (raw == null) return fallback;
    for (final value in LocalePreference.values) {
      if (value.name == raw) return value;
    }
    return fallback;
  }

  bool _parseBool(String? raw, {required bool fallback}) {
    return switch (raw) {
      'true' => true,
      'false' => false,
      _ => fallback,
    };
  }

  double _parseVolume(String? raw, {required double fallback}) {
    if (raw == null) return fallback;
    final parsed = double.tryParse(raw);
    if (parsed == null || !parsed.isFinite || parsed < 0.0 || parsed > 1.0) {
      return fallback;
    }
    return parsed;
  }
}
